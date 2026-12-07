local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local Images = require(ReplicatedStorage.Shared.Data.Images)
local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)

local ClientBaseBlueprint = require(script.Parent.BaseBlueprint)

-- Passive structure that burns fuel (PassiveBlueprintService). Holding the fuel item (Coal),
-- a click puts one in; any other click collects the finds.
-- The main billboard shows the finds waiting (stored/maxStored) and the next find timer.
-- The fuel billboard next to the fire pit shows the fuel inside and how long it keeps drilling.
-- While it runs: the fire pit burns (same FX as the Furnace) and the drill rod turns.
local Driller = {}
Driller.__index = Driller
setmetatable(Driller, { __index = ClientBaseBlueprint })

local REFRESH_INTERVAL = 0.25
local ERROR_COLOR = Color3.fromRGB(255, 80, 80)
local ROD_PREFIX = "Driller_Rod" -- parts of the completed model that turn while drilling
local SPIN_SPEED = math.rad(240) -- degrees per second
-- The server's placement wave (BaseBlueprint:_PlayPlacementAnimation) moves every part for
-- 0.05s per part + 0.4s: the rod is captured once it is back in place
local WAVE_TIME_PER_PART = 0.05
local WAVE_SETTLE_TIME = 0.5

-- Fuel billboard, adorned to the "FuelBillboardAttach" attachment next to the fire pit
local FUEL_BILLBOARD_SIZE = UDim2.fromScale(4, 2)
local FUEL_BILLBOARD_OFFSET = Vector3.new(0, 1, 0)
local FUEL_BILLBOARD_MAX_DIST = 40
local FUEL_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local FUEL_TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local FUEL_EMPTY_COLOR = Color3.fromRGB(255, 170, 60)
local FUEL_STROKE_COLOR = Color3.fromRGB(30, 30, 30)
local FUEL_STROKE_THICKNESS = 1.5

local function formatTime(secs: number): string
	secs = math.ceil(secs)
	local hours = math.floor(secs / 3600)
	local mins = math.floor(secs / 60) % 60
	local displaySecs = secs % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, mins, displaySecs)
	end
	return mins > 0 and string.format("%d:%02d", mins, displaySecs) or string.format("%ds", displaySecs)
end

local function addStroke(label: TextLabel)
	local stroke = Instance.new("UIStroke")
	stroke.Color = FUEL_STROKE_COLOR
	stroke.Thickness = FUEL_STROKE_THICKNESS
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
end

-- Top row: fuel icon + "3/32". Bottom row: drilling time left, or "Add Coal!" when empty
local function buildFuelBillboard(adornee: Instance, fuelItemName: string)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DrillerFuelBillboard"
	billboard.Size = FUEL_BILLBOARD_SIZE
	billboard.StudsOffsetWorldSpace = FUEL_BILLBOARD_OFFSET
	billboard.LightInfluence = 0
	billboard.MaxDistance = FUEL_BILLBOARD_MAX_DIST
	billboard.Adornee = adornee
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.fromScale(0.3, 0.5)
	icon.Position = UDim2.fromScale(0.08, 0)
	icon.BackgroundTransparency = 1
	icon.Image = Images[fuelItemName] or ""
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = billboard

	local count = Instance.new("TextLabel")
	count.Name = "Count"
	count.Size = UDim2.fromScale(0.58, 0.5)
	count.Position = UDim2.fromScale(0.4, 0)
	count.BackgroundTransparency = 1
	count.FontFace = FUEL_FONT
	count.TextScaled = true
	count.TextColor3 = FUEL_TEXT_COLOR
	count.TextXAlignment = Enum.TextXAlignment.Left
	count.Parent = billboard
	addStroke(count)

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Size = UDim2.fromScale(1, 0.45)
	status.Position = UDim2.fromScale(0, 0.55)
	status.BackgroundTransparency = 1
	status.FontFace = FUEL_FONT
	status.TextScaled = true
	status.TextColor3 = FUEL_TEXT_COLOR
	status.Parent = billboard
	addStroke(status)

	return billboard, count, status
end

local function setFireEnabled(model: Model?, enabled: boolean)
	if not model then return end
	local fire = model:FindFirstChild("Fire", true)
	if fire then
		for _, v in ipairs(fire:GetDescendants()) do
			if v:IsA("ParticleEmitter") or v:IsA("Light") then v.Enabled = enabled end
		end
	end
end

local function getEquippedItemName(): string?
	local inventory = Store:getState().InventoryReducer
	local slot = inventory.EquippedSlot
	local item = slot and slot > 0 and inventory.Hotbar[slot]
	return item and item.itemName or nil
end

function Driller.new(data)
	local self = ClientBaseBlueprint.new(data)
	setmetatable(self, Driller)
	self._PassiveState = nil -- { stored, maxStored, interval, secsRemaining?, isRunning, fuel }
	self._NextFindAt = nil -- os.clock() of the next find (nil = full)
	self._FuelEndsAt = nil -- os.clock() when the fuel runs out (only while running)
	self._RefreshThread = nil
	self._FuelBillboard = nil
	self._FuelCountLabel = nil
	self._FuelStatusLabel = nil
	-- Streaming can unload the fire / rod parts and bring back new instances: re-checked each tick
	self._FirePart = nil
	self._SpinConnection = nil
	self._RodParts = nil -- { [BasePart] = CFrame relative to the rod axis }
	self._RodAxis = nil
	self._RodModel = nil
	self._RodModelSeenAt = 0
	self._SpinAngle = 0
	return self
end

function Driller:SetModel(model: Model)
	ClientBaseBlueprint.SetModel(self, model)

	Knit.GetService("PassiveBlueprintService"):GetState(self.Id):andThen(function(state)
		if state then
			self:SetPassiveState(state)
		end
	end)
end

function Driller:_GetFuelConfig()
	local passive = self.Definition and self.Definition.passive
	return passive and passive.fuel
end

function Driller:SetPassiveState(state)
	self._PassiveState = state
	local now = os.clock()
	self._NextFindAt = state.secsRemaining and now + state.secsRemaining or nil
	self._FuelEndsAt = state.isRunning and now + state.fuel.secondsLeft or nil
	self:_Refresh()

	if not self._RefreshThread then
		self._RefreshThread = task.spawn(function()
			while self._PassiveState do
				task.wait(REFRESH_INTERVAL)
				self:_Refresh()
			end
		end)
	end
end

-- Running = fuel left and room for finds. Counted down locally between server updates
function Driller:_IsRunning(): boolean
	local state = self._PassiveState
	return state ~= nil and state.isRunning and self._FuelEndsAt ~= nil and os.clock() < self._FuelEndsAt
end

function Driller:_Refresh()
	local state = self._PassiveState
	if not state or not self:_GetCompletedModel() then return end

	local isRunning = self:_IsRunning()
	self:_RefreshMainBillboard(state, isRunning)
	self:_RefreshFuelBillboard(state, isRunning)
	self:_SetDrilling(isRunning)
end

function Driller:_RefreshMainBillboard(state, isRunning: boolean)
	-- The find timer only moves while drilling
	local secsRemaining = state.secsRemaining
	if secsRemaining and isRunning then
		secsRemaining = math.max(0, self._NextFindAt - os.clock())
	end
	local progress = secsRemaining and 1 - secsRemaining / state.interval or 1
	self:ShowCraftingProgress(progress, nil, true)

	local label = self._CraftingTimeLabel
	if not label then return end

	local statusText
	if not secsRemaining then
		statusText = "Full"
	elseif isRunning then
		statusText = formatTime(secsRemaining)
	else
		statusText = "No fuel"
	end
	label.Text = string.format("%d/%d · %s", state.stored, state.maxStored, statusText)
end

local function getFuelBillboardAdornee(model: Model): Instance?
	return model:FindFirstChild("FuelBillboardAttach", true) or model.PrimaryPart
end

-- The stored items bar sits on top of the fuel billboard (its 3 stud offset clears the fuel billboard)
function Driller:_GetProgressBillboardAdornee(model: Model): Instance?
	return getFuelBillboardAdornee(model)
end

function Driller:_RefreshFuelBillboard(state, isRunning: boolean)
	local model = self:_GetCompletedModel()
	local adornee = model and getFuelBillboardAdornee(model)
	if not adornee then return end

	if self._FuelBillboard and self._FuelBillboard.Adornee ~= adornee then
		self:_DestroyFuelBillboard()
	end
	if not self._FuelBillboard then
		self._FuelBillboard, self._FuelCountLabel, self._FuelStatusLabel =
			buildFuelBillboard(adornee, state.fuel.itemName)
	end

	local fuel = state.fuel
	local secondsLeft = if isRunning then math.max(0, self._FuelEndsAt - os.clock()) else fuel.secondsLeft
	local fuelConfig = self:_GetFuelConfig()
	local quantity = fuelConfig and math.ceil(secondsLeft / fuelConfig.secondsPerItem) or fuel.quantity
	self._FuelCountLabel.Text = string.format("%d/%d", quantity, fuel.maxQuantity)

	if secondsLeft <= 0 then
		local itemConfig = ItemData.GetItem(fuel.itemName)
		self._FuelStatusLabel.Text = "Add " .. (itemConfig and itemConfig.displayName or fuel.itemName) .. "!"
		self._FuelStatusLabel.TextColor3 = FUEL_EMPTY_COLOR
	else
		self._FuelStatusLabel.Text = formatTime(secondsLeft)
		self._FuelStatusLabel.TextColor3 = FUEL_TEXT_COLOR
	end
end

function Driller:_DestroyFuelBillboard()
	if self._FuelBillboard then
		self._FuelBillboard:Destroy()
		self._FuelBillboard = nil
		self._FuelCountLabel = nil
		self._FuelStatusLabel = nil
	end
end

--|| Drilling visuals ||--

function Driller:_SetDrilling(isDrilling: boolean)
	local model = self:_GetCompletedModel()

	if isDrilling then
		local firePart = model and model:FindFirstChild("Fire", true)
		if firePart ~= self._FirePart then
			self._FirePart = firePart
			setFireEnabled(model, true)
		end
		if not self._SpinConnection then
			self._SpinConnection = RunService.RenderStepped:Connect(function(dt)
				self:_SpinRod(dt)
			end)
		end
	else
		if self._FirePart then
			setFireEnabled(model, false)
			self._FirePart = nil
		end
		if self._SpinConnection then
			self._SpinConnection:Disconnect()
			self._SpinConnection = nil
		end
	end
end

-- Remember the rod parts and their CFrame around the rod's vertical axis
function Driller:_CaptureRod(model: Model): boolean
	local parts = {}
	local sum = Vector3.zero
	local count = 0
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #ROD_PREFIX) == ROD_PREFIX then
			table.insert(parts, part)
			sum += part.Position
			count += 1
		end
	end
	if count == 0 then return false end

	local center = sum / count
	self._RodAxis = CFrame.new(center)
	self._RodParts = {}
	for _, part in ipairs(parts) do
		self._RodParts[part] = self._RodAxis:ToObjectSpace(part.CFrame)
	end
	self._SpinAngle = 0
	return true
end

function Driller:_SpinRod(dt: number)
	local model = self:_GetCompletedModel()
	if not model then return end

	if model ~= self._RodModel then
		self._RodModel = model
		self._RodModelSeenAt = os.clock()
		self._RodParts = nil
	end
	if not self._RodParts then
		local partCount = 0
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then partCount += 1 end
		end
		if os.clock() - self._RodModelSeenAt < partCount * WAVE_TIME_PER_PART + WAVE_SETTLE_TIME then
			return
		end
	end

	local valid = self._RodParts ~= nil
	if valid then
		for part in pairs(self._RodParts) do
			if not part.Parent then
				valid = false
				break
			end
		end
	end
	if not valid and not self:_CaptureRod(model) then return end

	self._SpinAngle = (self._SpinAngle + SPIN_SPEED * dt) % (2 * math.pi)
	local rotated = self._RodAxis * CFrame.Angles(0, self._SpinAngle, 0)
	for part, offset in pairs(self._RodParts) do
		part.CFrame = rotated * offset
	end
end

--|| Interaction ||--

-- Holding the fuel item: put one in. Otherwise collect the finds
function Driller:_OnInteract(player)
	local TextNotificationController = Knit.GetController("TextNotificationController")
	local PassiveBlueprintService = Knit.GetService("PassiveBlueprintService")
	local fuelConfig = self:_GetFuelConfig()

	if fuelConfig and getEquippedItemName() == fuelConfig.itemName then
		PassiveBlueprintService:AddFuel(self.Id):andThen(function(success, errorMessage)
			if not success and errorMessage then
				TextNotificationController:Show(errorMessage, ERROR_COLOR)
			end
		end)
		return
	end

	PassiveBlueprintService:Collect(self.Id):andThen(function(collected, remaining)
		if remaining > 0 then
			TextNotificationController:Show("Inventory full!", ERROR_COLOR)
		elseif collected == 0 then
			TextNotificationController:Show("The Driller hasn't found anything yet")
		end
	end)
end

-- ControlHints left click action: "Add Coal" while holding the fuel item
function Driller:GetHoverAction(_screenPosition: Vector2): string?
	local fuelConfig = self:_GetFuelConfig()
	if fuelConfig and getEquippedItemName() == fuelConfig.itemName then
		local itemConfig = ItemData.GetItem(fuelConfig.itemName)
		return "Add " .. (itemConfig and itemConfig.displayName or fuelConfig.itemName)
	end
	return nil
end

function Driller:Destroy()
	self._PassiveState = nil
	self._RefreshThread = nil
	self:_SetDrilling(false)
	self:_DestroyFuelBillboard()
	ClientBaseBlueprint.Destroy(self)
end

return Driller
