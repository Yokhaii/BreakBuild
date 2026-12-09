--[=[
	CanvasService
	A player's BuildingZone has several canvases (building layouts), switched with the buttons
	of the canvas stand on the zone's Platform (ClickDetectors).

	Every canvas stays loaded on the server: its blocks and blueprints keep running (crafts,
	passives, crops). Only the ACTIVE canvas is in the zone; the others wait in
	ServerStorage.HiddenCanvases.<UserId>_<canvas>. A switch moves the models between the two.

	Placed blocks and blueprints are saved with their canvas (PlacedBlocks[i].canvas,
	PlacedBlueprints[i].canvas, nil = 1). Blueprint limits (maxQuantity) count every canvas.
]=]

local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CanvasConfig = require(ReplicatedStorage.Shared.Config.CanvasConfig)

-- Services (to be initialized)
local DataService
local ZoneService
local BlueprintService

local CanvasService = Knit.CreateService({
	Name = "CanvasService",
	Client = {
		-- (canvas, blueprints, isSwitch): the canvas shown in the zone and its blueprints (Serialize).
		-- Fired once the player's build is loaded, then on every switch
		CanvasChanged = Knit.CreateSignal(),
		SwitchRefused = Knit.CreateSignal(), -- (reason)
	},
})

local HIDDEN_FOLDER_NAME = "HiddenCanvases"

-- { [Model]: { [canvas]: { part: BasePart, restCFrame: CFrame } } } stand buttons, by zone
local zoneButtons = {}
-- { [Player]: number } os.clock() of the last switch
local lastSwitchAt = {}
-- { [Player]: Model } zone whose stand shows this player's canvases
local playerStandZones = {}

--|| Private Functions ||--

-- PlayerData.Canvas, with Active kept within the unlocked canvases
local function getCanvasData(player: Player)
	local playerData = DataService:GetData(player)
	if not playerData then return nil end

	local canvasData = playerData.Canvas
	canvasData.Active = math.clamp(canvasData.Active or 1, 1, CanvasService:GetUnlockedCount(player))
	return canvasData
end

local function getHiddenRoot(): Folder
	local root = ServerStorage:FindFirstChild(HIDDEN_FOLDER_NAME)
	if not root then
		root = Instance.new("Folder")
		root.Name = HIDDEN_FOLDER_NAME
		root.Parent = ServerStorage
	end
	return root
end

-- Where a hidden canvas's models wait
local function getHiddenFolder(player: Player, canvas: number): Folder
	local root = getHiddenRoot()
	local name = string.format("%d_%d", player.UserId, canvas)
	local folder = root:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = root
	end
	return folder
end

-- Moves the player's block models from one parent to another
local function moveBlocks(player: Player, from: Instance, to: Instance)
	for _, child in ipairs(from:GetChildren()) do
		local playerId = child:FindFirstChild("PlayerId")
		if child:FindFirstChild("BlockId") and playerId and playerId.Value == player.UserId then
			child.Parent = to
		end
	end
end

local function serializeCanvasBlueprints(player: Player, canvas: number)
	local serialized = {}
	for _, blueprint in pairs(BlueprintService:GetCanvasBlueprints(player, canvas)) do
		table.insert(serialized, blueprint:Serialize())
	end
	return serialized
end

--|| Stand ||--

local function getStandTemplate(): Model?
	local current = ReplicatedStorage
	for _, name in ipairs(string.split(CanvasConfig.StandModelPath, ".")) do
		current = current and current:FindFirstChild(name)
	end
	return current
end

-- The stand saved on the zone's Platform (always visible, even before a server runs).
-- A zone without one gets a clone of the template, placed like the saved ones
local function getZoneStand(zone: Model): Model?
	local platform = zone:FindFirstChild("Platform")
	local existing = platform and platform:FindFirstChild(CanvasConfig.StandName)
	if existing then
		return existing
	end

	local platformGrass = platform and platform:FindFirstChild("Grass")
	local template = getStandTemplate()
	if not platformGrass or not template then
		warn("[CanvasService] No canvas stand for", zone.Name)
		return nil
	end

	local stand = template:Clone()
	stand.Name = CanvasConfig.StandName
	stand:PivotTo(platformGrass.CFrame * CanvasConfig.StandOffset)
	stand.Parent = platform
	return stand
end

local function setButtonLook(button, state: string)
	local part = button.part
	part.Color = CanvasConfig["Button" .. state .. "Color"]
	part.Material = CanvasConfig["Button" .. state .. "Material"]

	local isDown = state == "Active"
	local goal = isDown and button.restCFrame * CFrame.new(0, -CanvasConfig.ButtonPressDepth, 0) or button.restCFrame
	TweenService:Create(part, TweenInfo.new(CanvasConfig.ButtonPressTime), { CFrame = goal }):Play()
end

-- Shows a player's canvases on a zone's stand (no player: every button up and unlocked)
local function refreshStand(zone: Model, player: Player?)
	local buttons = zoneButtons[zone]
	if not buttons then return end

	local activeCanvas = player and CanvasService:GetActiveCanvas(player)
	local unlockedCount = player and CanvasService:GetUnlockedCount(player) or CanvasConfig.MaxCanvases
	for canvas, button in pairs(buttons) do
		local state = if canvas == activeCanvas then "Active"
			elseif canvas <= unlockedCount then "Unlocked"
			else "Locked"
		setButtonLook(button, state)
	end
end

-- A button that doesn't switch anything still goes down and back up
local function pressAndRelease(button)
	local part = button.part
	local info = TweenInfo.new(CanvasConfig.ButtonPressTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
	TweenService:Create(part, info, { CFrame = button.restCFrame * CFrame.new(0, -CanvasConfig.ButtonPressDepth, 0) }):Play()
end

local function onButtonClicked(zone: Model, canvas: number, player: Player)
	local zoneData = ZoneService:GetPlayerZone(player)
	local button = zoneButtons[zone][canvas]
	if not zoneData or zoneData.zone ~= zone then
		pressAndRelease(button)
		return
	end

	local success, reason = CanvasService:SwitchCanvas(player, canvas)
	if not success then
		if canvas ~= CanvasService:GetActiveCanvas(player) then
			pressAndRelease(button)
		end
		if reason then
			CanvasService.Client.SwitchRefused:Fire(player, reason)
		end
	end
end

-- Wires the buttons of a zone's stand
local function setupStand(zone: Model)
	local stand = getZoneStand(zone)
	if not stand then return end

	local buttons = {}
	for canvas = 1, CanvasConfig.MaxCanvases do
		local part = stand:FindFirstChild(string.format(CanvasConfig.ButtonNameFormat, canvas), true)
		if not part or not part:IsA("BasePart") then
			warn("[CanvasService] Canvas stand has no button", canvas)
			continue
		end

		local clickDetector = Instance.new("ClickDetector")
		clickDetector.MaxActivationDistance = CanvasConfig.ButtonClickDistance
		clickDetector.Parent = part
		clickDetector.MouseClick:Connect(function(player)
			onButtonClicked(zone, canvas, player)
		end)

		buttons[canvas] = { part = part, restCFrame = part.CFrame }
	end

	zoneButtons[zone] = buttons
	refreshStand(zone, nil)
end

--|| Public Functions ||--

-- How many canvases the player can use
function CanvasService:GetUnlockedCount(player: Player): number
	local playerData = DataService:GetData(player)
	local unlocked = playerData and playerData.Canvas.Unlocked or 1
	return math.clamp(math.max(unlocked, CanvasConfig.StartingCanvases), 1, CanvasConfig.MaxCanvases)
end

-- The canvas shown in the player's zone
function CanvasService:GetActiveCanvas(player: Player): number
	local canvasData = getCanvasData(player)
	return canvasData and canvasData.Active or 1
end

-- Where the models of a canvas go: the zone if it is the active one, else its hidden folder
function CanvasService:GetCanvasParent(player: Player, canvas: number): Instance?
	if canvas == self:GetActiveCanvas(player) then
		local zoneData = ZoneService:GetPlayerZone(player)
		return zoneData and zoneData.zone
	end
	return getHiddenFolder(player, canvas)
end

function CanvasService:SwitchCanvas(player: Player, canvas: number): (boolean, string?)
	local canvasData = getCanvasData(player)
	local zoneData = ZoneService:GetPlayerZone(player)
	if not canvasData or not zoneData then
		return false, nil
	end

	if type(canvas) ~= "number" or canvas < 1 or canvas > CanvasConfig.MaxCanvases or canvas % 1 ~= 0 then
		return false, nil
	end
	if canvas > self:GetUnlockedCount(player) then
		return false, string.format(CanvasConfig.LockedText, canvas)
	end

	local oldCanvas = canvasData.Active
	if canvas == oldCanvas then
		return false, nil
	end
	if lastSwitchAt[player] and os.clock() - lastSwitchAt[player] < CanvasConfig.SwitchCooldown then
		return false, nil
	end
	lastSwitchAt[player] = os.clock()

	local zone = zoneData.zone
	local oldFolder = getHiddenFolder(player, oldCanvas)
	local newFolder = getHiddenFolder(player, canvas)
	canvasData.Active = canvas

	-- Old canvas out of the zone, new one in
	moveBlocks(player, zone, oldFolder)
	moveBlocks(player, newFolder, zone)
	for _, blueprint in pairs(BlueprintService:GetPlayerBlueprints(player)) do
		if blueprint.Canvas == oldCanvas then
			blueprint:SetParent(oldFolder)
		elseif blueprint.Canvas == canvas then
			blueprint:SetParent(zone)
		end
	end

	refreshStand(zone, player)
	self.Client.CanvasChanged:Fire(player, canvas, serializeCanvasBlueprints(player, canvas), true)

	-- The new canvas's structures send their state again (passive timers, crops)
	for blueprintId in pairs(BlueprintService:GetCanvasBlueprints(player, canvas)) do
		BlueprintService.BlueprintChanged:Fire(player, blueprintId)
	end

	print("[CanvasService]", player.Name, "switched to canvas", canvas)
	return true, nil
end

-- The player's build is loaded (BlueprintService:LoadPlayerBlueprints): show their canvases on
-- their zone's stand and tell the client which canvas is shown
function CanvasService:SyncPlayer(player: Player)
	local zoneData = ZoneService:GetPlayerZone(player)
	if zoneData then
		playerStandZones[player] = zoneData.zone
		refreshStand(zoneData.zone, player)
	end

	local canvas = self:GetActiveCanvas(player)
	self.Client.CanvasChanged:Fire(player, canvas, serializeCanvasBlueprints(player, canvas), false)
end

--|| KnitStart ||--

function CanvasService:KnitStart()
	DataService = Knit.GetService("DataService")
	ZoneService = Knit.GetService("ZoneService")
	BlueprintService = Knit.GetService("BlueprintService")

	for _, zone in ipairs(Workspace:GetChildren()) do
		if zone:IsA("Model") and zone.Name:match("^BuildingZone_%d+$") then
			setupStand(zone)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastSwitchAt[player] = nil

		local standZone = playerStandZones[player]
		playerStandZones[player] = nil
		if standZone then
			refreshStand(standZone, nil)
		end

		-- Hidden canvases (blueprint models are destroyed by BlueprintService)
		local root = getHiddenRoot()
		for _, folder in ipairs(root:GetChildren()) do
			if folder.Name:match("^" .. player.UserId .. "_%d+$") then
				folder:Destroy()
			end
		end
	end)
end

return CanvasService
