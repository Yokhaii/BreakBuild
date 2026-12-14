--[=[
	Client BaseBlueprint - Client-side Blueprint Class
	Extends shared BaseBlueprint with client-specific visual functionality
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage.Packages.Knit)
local SharedBaseBlueprint = require(ReplicatedStorage.Shared.Classes.Blueprints.BaseBlueprint)
local StationCraft = require(script.Parent.Parent.Parent.Modules.CraftingUtils.StationCraft)
local Images = require(ReplicatedStorage.Shared.Data.Images)
local BlueprintDefinitions = require(ReplicatedStorage.Shared.Data.Blueprints)

local ClientBaseBlueprint = {}
ClientBaseBlueprint.__index = ClientBaseBlueprint
setmetatable(ClientBaseBlueprint, { __index = SharedBaseBlueprint })

-- Constants
local BILLBOARD_OFFSET = Vector3.new(0, 3, 0)
local CRAFT_REFRESH_INTERVAL = 0.25
local WRONG_BLOCK_HIGHLIGHT_COLOR = Color3.fromRGB(255, 50, 50)
local CORRECT_BLOCK_HIGHLIGHT_COLOR = Color3.fromRGB(50, 255, 50)

-- Crafting progress billboard — matches the TopPanelFrame stud style
local STUD_IMAGE = "rbxassetid://6927295847"
local STUD_TILE_SIZE = UDim2.fromOffset(64, 64) -- fixed pixel tile for world-space billboard

-- Outer shell (grey, like the TopPanelFrame outer background)
local SHELL_COLOR = Color3.fromRGB(145, 145, 145)
local SHELL_IMG_TRANSP = 0.7
local SHELL_CORNER = UDim.new(0.35, 0)
local SHELL_STROKE_COL = Color3.fromRGB(255, 255, 255)
local SHELL_STROKE_T = 0.87
local SHELL_STROKE_W = 1.5

-- Inner track (dark, like the TopPanelFrame content area)
local TRACK_COLOR = Color3.fromRGB(40, 40, 40)
local TRACK_IMG_TRANSP = 0.75
local TRACK_CORNER = UDim.new(0.28, 0)

-- Fill color (matches the craft button color per-station — grey neutral default)
local FILL_COLOR = Color3.fromRGB(114, 114, 114)
local FILL_IMG_TRANSP = 0.55

-- Billboard world dimensions — tweak these to move / resize the widget
local CRAFT_BILLBOARD_SIZE = UDim2.fromScale(5.4, 1.2)
local CRAFT_BILLBOARD_OFFSET = Vector3.new(0, 3, 0)
local CRAFT_BILLBOARD_MAX_DIST = 60

-- Layout proportions inside the billboard (all Scale values)
-- Time label occupies the top portion; shell occupies the bottom portion
local SHELL_HEIGHT = 0.45 -- fraction of billboard height used by the bar shell (the rest is the time label)
local TIME_LABEL_SIZE = UDim2.fromScale(1, 1 - SHELL_HEIGHT)

local TRACK_W = 0.99 -- track width relative to shell
local TRACK_H = 0.86 -- track height relative to shell

-- Time label appearance
local TIME_LABEL_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local TIME_LABEL_COLOR = Color3.fromRGB(255, 255, 255)
local TIME_LABEL_STROKE_COL = Color3.fromRGB(0, 0, 0)
local TIME_LABEL_STROKE_W = 1.5

-- Requirements billboard constants
local REQ_BILLBOARD_OFFSET_BASE = 3
local REQ_BILLBOARD_MAX_DIST = 40
local REQ_BILLBOARD_WIDTH = 5
local REQ_ROW_HEIGHT = 1.2
local REQ_COLS = 2
local REQ_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local REQ_TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local REQ_STROKE_COLOR = Color3.fromRGB(30, 30, 30)
local REQ_STROKE_THICKNESS = 1.5

-- Name billboard on completed structures, shown while the player is in the BuildingArea.
-- Stacked right above the crafting progress billboard (same adornee)
local NAME_BILLBOARD_SIZE = UDim2.fromScale(6, 0.9)
local NAME_BILLBOARD_GAP = 0.1
local NAME_BILLBOARD_OFFSET = CRAFT_BILLBOARD_OFFSET
	+ Vector3.new(0, (CRAFT_BILLBOARD_SIZE.Y.Scale + NAME_BILLBOARD_SIZE.Y.Scale) / 2 + NAME_BILLBOARD_GAP, 0)
local COMPLETED_MODEL_TIMEOUT = 5 -- BlueprintCompleted arrives before the server builds the completed model

function ClientBaseBlueprint.new(data)
	local self = SharedBaseBlueprint.new(data)
	setmetatable(self, ClientBaseBlueprint)

	-- Client-specific properties
	self.Model = nil -- Reference to the model in workspace
	self.HoverBillboard = nil -- BillboardGui for hover label
	self.WrongBlockHighlights = {} -- { [blockId]: Highlight }
	self._PreviouslyVisibleKeys = {} -- Track which ghost blocks were visible last update
	self.ShowAllBlocks = true -- Show full structure when no block equipped
	self._CraftingBillboard = nil -- BillboardGui (single, contains bar + time label)
	self._CraftingBarFill = nil -- Fill ImageLabel inside the bar
	self._CraftingTimeLabel = nil -- TextLabel inside the billboard
	self._RequirementsBillboard = nil
	self._RequirementLabels = {}
	self._NameBillboard = nil
	self._WaitingForCompletedModel = false
	self._Destroyed = false

	return self
end

-- Set the model reference (called when syncing from server)
function ClientBaseBlueprint:SetModel(model: Model)
	self.Model = model
	self._Zone = model.Parent
	if self.CompletedAt == 0 then
		self:_CreateRequirementsBillboard()
	end
end

-- The ghost model is destroyed when the blueprint completes: find the completed one by BlueprintId
function ClientBaseBlueprint:_GetLiveModel(): Model?
	if self.Model and self.Model.Parent then
		return self.Model
	end
	if not self._Zone then
		-- Model not streamed in yet when the blueprint was synced: use the player's zone
		local controller = Knit.GetController("BlueprintPlacementController")
		self._Zone = controller and controller:GetBuildingZone()
		if not self._Zone then
			return nil
		end
	end
	for _, child in ipairs(self._Zone:GetChildren()) do
		local bpId = child:FindFirstChild("BlueprintId")
		if bpId and bpId.Value == self.Id then
			self.Model = child
			return child
		end
	end
	return nil
end

-- The completed structure model (the ghost is still there for a moment after BlueprintCompleted)
function ClientBaseBlueprint:_GetCompletedModel(): Model?
	local model = self:_GetLiveModel()
	if model and model:FindFirstChild("IsCompletedStructure") then
		return model
	end
	if not self._Zone then
		return nil
	end
	for _, child in ipairs(self._Zone:GetChildren()) do
		local bpId = child:FindFirstChild("BlueprintId")
		if bpId and bpId.Value == self.Id and child:FindFirstChild("IsCompletedStructure") then
			self.Model = child
			return child
		end
	end
	return nil
end

local function getBillboardAdornee(model: Model): Instance?
	return model:FindFirstChild("BillboardAttach", true)
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart")
end

-- Show hover label at a specific offset showing required block type
function ClientBaseBlueprint:ShowHoverLabel(offset: Vector3, buildingAreaOrigin: Vector3)
	-- Remove existing hover billboard
	self:HideHoverLabel()

	local requiredType = self:GetRequiredBlockAt(offset)
	if not requiredType then
		return
	end

	-- Create billboard
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BlueprintHoverLabel"
	billboard.Size = UDim2.new(0, 150, 0, 40)
	billboard.StudsOffset = BILLBOARD_OFFSET
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 50

	-- Create background
	local background = Instance.new("Frame")
	background.Name = "Background"
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	background.BackgroundTransparency = 0.2
	background.BorderSizePixel = 0
	background.Parent = billboard

	-- Add corner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = background

	-- Create text label
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = "RequiredText"
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = "Need: " .. requiredType
	textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	textLabel.TextSize = 16
	textLabel.Font = Enum.Font.GothamBold
	textLabel.Parent = background

	-- Position at the offset
	local worldPosition = self:OffsetToWorld(offset, buildingAreaOrigin)

	-- Create an attachment point part (invisible)
	local attachPart = Instance.new("Part")
	attachPart.Name = "HoverAttachment"
	attachPart.Size = Vector3.new(0.1, 0.1, 0.1)
	attachPart.Position = worldPosition
	attachPart.Anchored = true
	attachPart.CanCollide = false
	attachPart.Transparency = 1
	attachPart.Parent = workspace

	billboard.Adornee = attachPart
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	self.HoverBillboard = billboard
	self._HoverAttachment = attachPart
end

-- Hide hover label
function ClientBaseBlueprint:HideHoverLabel()
	if self.HoverBillboard then
		self.HoverBillboard:Destroy()
		self.HoverBillboard = nil
	end

	if self._HoverAttachment then
		self._HoverAttachment:Destroy()
		self._HoverAttachment = nil
	end
end

-- Create wrong block highlight (red outline)
function ClientBaseBlueprint:CreateWrongBlockHighlight(blockModel: Instance, blockId: string)
	-- Remove existing highlight for this block if any
	self:RemoveWrongBlockHighlight(blockId)

	-- Create highlight
	local highlight = Instance.new("Highlight")
	highlight.Name = "WrongBlockHighlight_" .. blockId
	highlight.FillColor = WRONG_BLOCK_HIGHLIGHT_COLOR
	highlight.FillTransparency = 0.8
	highlight.OutlineColor = WRONG_BLOCK_HIGHLIGHT_COLOR
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = blockModel
	highlight.Parent = blockModel

	self.WrongBlockHighlights[blockId] = highlight
end

-- Remove wrong block highlight
function ClientBaseBlueprint:RemoveWrongBlockHighlight(blockId: string)
	local highlight = self.WrongBlockHighlights[blockId]
	if highlight then
		highlight:Destroy()
		self.WrongBlockHighlights[blockId] = nil
	end
end

-- Remove all wrong block highlights
function ClientBaseBlueprint:ClearWrongBlockHighlights()
	for blockId, highlight in pairs(self.WrongBlockHighlights) do
		highlight:Destroy()
	end
	self.WrongBlockHighlights = {}
end

-- Create a Glass proxy part with its own Highlight as a sibling of the ghost part
function ClientBaseBlueprint:_CreateGlassProxy(ghostPart: BasePart)
	local proxy = Instance.new("Part")
	proxy.Name = ghostPart.Name .. "_Glass"
	proxy.Size = ghostPart.Size
	proxy.CFrame = ghostPart.CFrame
	proxy.Anchored = true
	proxy.CanCollide = false
	proxy.CanQuery = false
	proxy.CanTouch = false
	proxy.CastShadow = false
	proxy.Material = Enum.Material.Glass
	proxy.Transparency = 1
	proxy.Parent = ghostPart.Parent

	local highlight = Instance.new("Highlight")
	highlight.Name = "GlassHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0.65
	highlight.OutlineColor = Color3.fromRGB(100, 170, 255)
	highlight.Adornee = proxy
	highlight.Parent = proxy

	return proxy
end

-- Ghost slot parts can carry detail parts parented under them (e.g. the plank's dark lines):
-- the details follow the slot's transparency
local function setGhostTransparency(part: BasePart, transparency: number)
	part.Transparency = transparency
	for _, detail in ipairs(part:GetDescendants()) do
		if detail:IsA("BasePart") then
			detail.Transparency = transparency
		end
	end
end

-- Blink a newly revealed ghost block and its highlight
local function blinkGhostBlock(part, glass, ghostTransparency)
	task.spawn(function()
		local hl = glass and glass:FindFirstChild("GlassHighlight")
		for i = 1, 2 do
			if not part or not part.Parent then return end
			setGhostTransparency(part, 1)
			if hl then hl.OutlineTransparency = 1 end
			task.wait(0.07)
			if not part or not part.Parent then return end
			setGhostTransparency(part, ghostTransparency)
			if hl then hl.OutlineTransparency = 0.65 end
			task.wait(0.07)
		end
	end)
end

-- Compute filled/total counts per unique block type, then per required item (definition.items)
function ClientBaseBlueprint:_ComputeBlockRequirements()
	if not self.Definition then return {}, {} end

	local requirements = {}
	local order = {}

	for _, blockReq in ipairs(self.Definition.blocks) do
		local bt = blockReq.blockType
		if not requirements[bt] then
			requirements[bt] = { total = 0, filled = 0 }
			table.insert(order, bt)
		end
		requirements[bt].total += 1

		local offsetKey = self:_OffsetToKey(blockReq.offset)
		local filled = self.FilledBlocks[offsetKey]
		if filled and filled.blockType == bt then
			requirements[bt].filled += 1
		end
	end

	for _, itemReq in ipairs(self.Definition.items or {}) do
		requirements[itemReq.itemName] = {
			total = itemReq.quantity,
			filled = math.min(self.DepositedItems[itemReq.itemName] or 0, itemReq.quantity),
		}
		table.insert(order, itemReq.itemName)
	end

	return requirements, order
end

-- Create the requirements billboard above the ghost model
function ClientBaseBlueprint:_CreateRequirementsBillboard()
	self:_DestroyRequirementsBillboard()

	if not self.Model or not self.Definition then return end
	if not self.Definition.blocks or #self.Definition.blocks == 0 then return end

	local requirements, order = self:_ComputeBlockRequirements()
	local numTypes = #order
	if numTypes == 0 then return end

	local numRows = math.ceil(numTypes / REQ_COLS)

	local _, maxOffset = BlueprintDefinitions.GetBounds(self.Definition)
	local offsetY = maxOffset.Y + REQ_BILLBOARD_OFFSET_BASE + 1

	local billboardHeight = numRows * REQ_ROW_HEIGHT

	local adornee = self.Model.PrimaryPart or self.Model:FindFirstChildWhichIsA("BasePart")
	if not adornee then return end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "RequirementsBillboard"
	billboard.Size = UDim2.fromScale(REQ_BILLBOARD_WIDTH, billboardHeight)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = REQ_BILLBOARD_MAX_DIST
	billboard.Adornee = adornee
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.Parent = billboard

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromScale(1 / REQ_COLS, 1 / numRows)
	grid.CellPadding = UDim2.fromScale(0, 0)
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.VerticalAlignment = Enum.VerticalAlignment.Center
	grid.Parent = container

	self._RequirementLabels = {}

	for i, blockType in ipairs(order) do
		local req = requirements[blockType]
		local image = Images[blockType]

		local entry = Instance.new("Frame")
		entry.Name = "Entry_" .. blockType
		entry.BackgroundTransparency = 1
		entry.LayoutOrder = i
		entry.Parent = container

		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.Size = UDim2.fromScale(0.35, 0.85)
		icon.Position = UDim2.fromScale(0.05, 0.075)
		icon.BackgroundTransparency = 1
		icon.Image = image or ""
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Parent = entry

		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.Parent = icon

		local label = Instance.new("TextLabel")
		label.Name = "Count"
		label.Size = UDim2.fromScale(0.55, 0.85)
		label.Position = UDim2.fromScale(0.42, 0.075)
		label.BackgroundTransparency = 1
		label.Text = req.filled .. "/" .. req.total
		label.TextColor3 = REQ_TEXT_COLOR
		label.FontFace = REQ_FONT
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = entry

		local stroke = Instance.new("UIStroke")
		stroke.Color = REQ_STROKE_COLOR
		stroke.Thickness = REQ_STROKE_THICKNESS
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.Parent = label

		self._RequirementLabels[blockType] = label
	end

	self._RequirementsBillboard = billboard
end

-- Update the filled/total text on the requirements billboard
function ClientBaseBlueprint:_UpdateRequirementsBillboard()
	if not self._RequirementsBillboard or not self.Definition then return end

	local requirements, _ = self:_ComputeBlockRequirements()

	for blockType, label in pairs(self._RequirementLabels) do
		local req = requirements[blockType]
		if req then
			label.Text = req.filled .. "/" .. req.total
		end
	end
end

-- Destroy the requirements billboard
function ClientBaseBlueprint:_DestroyRequirementsBillboard()
	if self._RequirementsBillboard then
		self._RequirementsBillboard:Destroy()
		self._RequirementsBillboard = nil
		self._RequirementLabels = {}
	end
end

-- Update visuals for all blocks with progressive reveal
function ClientBaseBlueprint:UpdateVisuals()
	if not self.Model or not self.Definition then
		return
	end

	local ghostTransparency = self.Definition.ghostTransparency or 0.55
	local visibleKeys = self:GetVisibleOffsetKeys(self.ShowAllBlocks)

	for _, blockReq in ipairs(self.Definition.blocks) do
		local offsetKey = self:_OffsetToKey(blockReq.offset)
		local partName = "GhostBlock_" .. offsetKey
		local glassName = partName .. "_Glass"
		local isVisible = not self.FilledBlocks[offsetKey] and visibleKeys[offsetKey]
		local wasVisible = self._PreviouslyVisibleKeys[offsetKey]
		local isNewlyVisible = isVisible and not wasVisible

		local part = self.Model:FindFirstChild(partName, true)
		if part and part:IsA("BasePart") then
			setGhostTransparency(part, isVisible and ghostTransparency or 1)
		end

		-- Ensure glass proxy exists/doesn't exist (server may have already created it)
		local glass = self.Model:FindFirstChild(glassName)
		if isVisible and not glass and part then
			glass = self:_CreateGlassProxy(part)
		elseif not isVisible and glass then
			glass:Destroy()
			glass = nil
		end

		if isNewlyVisible and part then
			blinkGhostBlock(part, glass, ghostTransparency)
		end

		self._PreviouslyVisibleKeys[offsetKey] = isVisible or nil
	end

	if self.CompletedAt > 0 then
		self:_DestroyRequirementsBillboard()
		self:RefreshNameBillboard()
	else
		self:_UpdateRequirementsBillboard()
	end
end

-- Update visual for a single block slot and reveal blocks above
function ClientBaseBlueprint:UpdateBlockVisual(offset: Vector3)
	self:UpdateVisuals()
end

-- Flash effect when block is placed (correct or wrong)
function ClientBaseBlueprint:FlashBlockSlot(offset: Vector3, isCorrect: boolean)
	if not self.Model or not self.Definition then
		return
	end

	local offsetKey = self:_OffsetToKey(offset)
	local ghostPart = self.Model:FindFirstChild("GhostBlock_" .. offsetKey, true)
	if not ghostPart then return end

	local flashColor = isCorrect and CORRECT_BLOCK_HIGHLIGHT_COLOR or WRONG_BLOCK_HIGHLIGHT_COLOR

	-- Create a temporary Glass part at the block position for the flash
	local flashPart = Instance.new("Part")
	flashPart.Name = "FlashPart"
	flashPart.Size = ghostPart.Size
	flashPart.CFrame = ghostPart.CFrame
	flashPart.Anchored = true
	flashPart.CanCollide = false
	flashPart.CanQuery = false
	flashPart.CanTouch = false
	flashPart.CastShadow = false
	flashPart.Material = Enum.Material.Glass
	flashPart.Transparency = 1
	flashPart.Parent = self.Model

	local flashHighlight = Instance.new("Highlight")
	flashHighlight.Name = "FlashHighlight"
	flashHighlight.FillTransparency = 1
	flashHighlight.OutlineTransparency = 0
	flashHighlight.OutlineColor = flashColor
	flashHighlight.Adornee = flashPart
	flashHighlight.Parent = flashPart

	task.spawn(function()
		for i = 1, 3 do
			flashHighlight.OutlineTransparency = 0
			task.wait(0.1)
			flashHighlight.OutlineTransparency = 1
			task.wait(0.1)
		end
		if flashPart and flashPart.Parent then
			flashPart:Destroy()
		end
	end)
end

-- Build the stud-style progress billboard (lazy, called once).
local function buildCraftingBillboard(adornee)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CraftingProgressBillboard"
	billboard.Size = CRAFT_BILLBOARD_SIZE
	billboard.StudsOffsetWorldSpace = CRAFT_BILLBOARD_OFFSET
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.MaxDistance = CRAFT_BILLBOARD_MAX_DIST
	billboard.Adornee = adornee
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Time label — floats above the bar, using the top portion of the billboard space
	local timeLabel = Instance.new("TextLabel")
	timeLabel.Name = "TimeLabel"
	timeLabel.Size = TIME_LABEL_SIZE
	timeLabel.Position = UDim2.fromScale(0, 0)
	timeLabel.BackgroundTransparency = 1
	timeLabel.Text = ""
	timeLabel.TextColor3 = TIME_LABEL_COLOR
	timeLabel.TextScaled = true
	timeLabel.FontFace = TIME_LABEL_FONT
	timeLabel.ZIndex = 4
	timeLabel.Parent = billboard

	local timeLabelStroke = Instance.new("UIStroke")
	timeLabelStroke.Color = TIME_LABEL_STROKE_COL
	timeLabelStroke.Thickness = TIME_LABEL_STROKE_W
	timeLabelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	timeLabelStroke.Parent = timeLabel

	-- Outer shell — grey stud panel, anchored to the bottom of the billboard
	local shell = Instance.new("ImageLabel")
	shell.Name = "Shell"
	shell.Size = UDim2.fromScale(1, SHELL_HEIGHT)
	shell.Position = UDim2.fromScale(0, 1)
	shell.AnchorPoint = Vector2.new(0, 1)
	shell.BackgroundColor3 = SHELL_COLOR
	shell.BorderSizePixel = 0
	shell.Image = STUD_IMAGE
	shell.ImageColor3 = Color3.fromRGB(255, 255, 255)
	shell.ImageTransparency = SHELL_IMG_TRANSP
	shell.ScaleType = Enum.ScaleType.Tile
	shell.TileSize = STUD_TILE_SIZE
	shell.ZIndex = 1
	shell.Parent = billboard

	local shellCorner = Instance.new("UICorner")
	shellCorner.CornerRadius = SHELL_CORNER
	shellCorner.Parent = shell

	local shellStroke = Instance.new("UIStroke")
	shellStroke.Color = SHELL_STROKE_COL
	shellStroke.Thickness = SHELL_STROKE_W
	shellStroke.Transparency = SHELL_STROKE_T
	shellStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	shellStroke.Parent = shell

	-- Inner track — dark stud, inset inside the shell, clips the fill
	local track = Instance.new("ImageLabel")
	track.Name = "Track"
	track.Size = UDim2.fromScale(TRACK_W, TRACK_H)
	track.Position = UDim2.fromScale(0.5, 0.5)
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.BackgroundColor3 = TRACK_COLOR
	track.BorderSizePixel = 0
	track.Image = STUD_IMAGE
	track.ImageColor3 = Color3.fromRGB(255, 255, 255)
	track.ImageTransparency = TRACK_IMG_TRANSP
	track.ScaleType = Enum.ScaleType.Tile
	track.TileSize = STUD_TILE_SIZE
	track.ClipsDescendants = true
	track.ZIndex = 2
	track.Parent = shell

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = TRACK_CORNER
	trackCorner.Parent = track

	-- Fill — colored stud, grows left-to-right, clipped by track's rounded corners
	local fill = Instance.new("ImageLabel")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.Position = UDim2.fromScale(0, 0)
	fill.AnchorPoint = Vector2.new(0, 0)
	fill.BackgroundColor3 = FILL_COLOR
	fill.BorderSizePixel = 0
	fill.Image = STUD_IMAGE
	fill.ImageColor3 = Color3.fromRGB(255, 255, 255)
	fill.ImageTransparency = FILL_IMG_TRANSP
	fill.ScaleType = Enum.ScaleType.Tile
	fill.TileSize = STUD_TILE_SIZE
	fill.ZIndex = 3
	fill.Parent = track

	return billboard, fill, timeLabel
end

-- Show (or create) the stud-style crafting progress billboard.
-- progress: 0..1   secsRemaining: seconds left (nil = don't update label)
-- isIdle: the station isn't crafting (only results waiting): no OnCrafting call
-- Where the progress billboard is attached. Subclasses can override it (Driller: above its fuel billboard)
function ClientBaseBlueprint:_GetProgressBillboardAdornee(model: Model): Instance?
	return getBillboardAdornee(model)
end

function ClientBaseBlueprint:ShowCraftingProgress(progress: number, secsRemaining: number?, isIdle: boolean?)
	local model = self:_GetLiveModel()
	if not model then
		return
	end

	local adornee = self:_GetProgressBillboardAdornee(model)
	if not adornee then
		return
	end

	-- Billboard built on the old ghost model: rebuild it on the live one
	if self._CraftingBillboard and self._CraftingBillboard.Adornee ~= adornee then
		self:HideCraftingProgress()
	end

	if not self._CraftingBillboard then
		local billboard, fill, timeLabel = buildCraftingBillboard(adornee)
		self._CraftingBillboard = billboard
		self._CraftingBarFill = fill
		self._CraftingTimeLabel = timeLabel
	end

	self._CraftingBarFill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)

	if secsRemaining ~= nil then
		if secsRemaining <= 0 and progress >= 1 then
			self._CraftingTimeLabel.Text = "Ready!"
		else
			local secs = math.ceil(secsRemaining)
			local mins = math.floor(secs / 60)
			local displaySecs = secs % 60
			self._CraftingTimeLabel.Text = mins > 0 and string.format("%d:%02d", mins, displaySecs)
				or string.format("%ds", displaySecs)
		end
	end

	if not isIdle then
		self:OnCrafting(progress)
	end
end

-- Destroy the crafting progress billboard.
function ClientBaseBlueprint:HideCraftingProgress()
	if self._CraftingBillboard then
		self._CraftingBillboard:Destroy()
		self._CraftingBillboard = nil
		self._CraftingBarFill = nil
		self._CraftingTimeLabel = nil
	end
end

local function buildNameBillboard(adornee: Instance, text: string)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameBillboard"
	billboard.Size = NAME_BILLBOARD_SIZE
	billboard.StudsOffsetWorldSpace = NAME_BILLBOARD_OFFSET
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.MaxDistance = CRAFT_BILLBOARD_MAX_DIST
	billboard.Adornee = adornee
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.Name = "NameLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = REQ_TEXT_COLOR
	label.FontFace = REQ_FONT
	label.TextScaled = true
	label.Parent = billboard

	local stroke = Instance.new("UIStroke")
	stroke.Color = REQ_STROKE_COLOR
	stroke.Thickness = REQ_STROKE_THICKNESS
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label

	return billboard
end

-- Show the structure name above a completed blueprint, only while the player is in the BuildingArea.
-- Station upgrades (definition.upgrade: Tanning Rack, Anvil & Lava Pool...) have none: only the
-- station they upgrade is named.
-- Called on completion/load and by BlueprintPlacementController when the player enters/leaves the area
function ClientBaseBlueprint:RefreshNameBillboard()
	if self.CompletedAt == 0 or not self.Definition or self.Definition.upgrade then
		self:_DestroyNameBillboard()
		return
	end

	local model = self:_GetCompletedModel()
	if not model then
		self:_DestroyNameBillboard()
		self:_WaitForCompletedModel()
		return
	end

	local adornee = getBillboardAdornee(model)
	if not adornee then
		return
	end

	if self._NameBillboard and self._NameBillboard.Adornee ~= adornee then
		self:_DestroyNameBillboard()
	end

	if not self._NameBillboard then
		self._NameBillboard = buildNameBillboard(adornee, self.Definition.displayName or self.Definition.name)
	end

	self._NameBillboard.Enabled = Knit.GetController("BuildingController"):IsPlayerInBuildingArea()
end

function ClientBaseBlueprint:_WaitForCompletedModel()
	if self._WaitingForCompletedModel then
		return
	end
	self._WaitingForCompletedModel = true

	task.spawn(function()
		local deadline = os.clock() + COMPLETED_MODEL_TIMEOUT
		repeat
			task.wait(0.1)
		until self._Destroyed or self:_GetCompletedModel() or os.clock() > deadline

		self._WaitingForCompletedModel = false
		if not self._Destroyed and self:_GetCompletedModel() then
			self:RefreshNameBillboard()
		end
	end)
end

function ClientBaseBlueprint:_DestroyNameBillboard()
	if self._NameBillboard then
		self._NameBillboard:Destroy()
		self._NameBillboard = nil
	end
end

-- Override in subclasses to react to crafting progress updates (sounds, particles, etc.).
-- progress: 0..1
function ClientBaseBlueprint:OnCrafting(progress: number)
	-- stub — override per station class
end

-- Override in subclasses to react when the station stops crafting
-- (every unit done, cancelled, or paused on a full output slot).
function ClientBaseBlueprint:OnCraftReceived()
	-- stub — override per station class
end

-- Station craft state (CraftingService.StationStateUpdated, see StationCraft): drives the
-- billboard ("4:12", "2 ready · 4:12", "3 ready · Full", "5 ready") and the craft visuals.
-- The bar shows the unit being crafted, not the whole batch.
function ClientBaseBlueprint:SetCraftState(state)
	self._CraftState = state
	self:_RefreshCraftBillboard()

	-- Refresh loop only while a unit runs. It yields before anything else, so it can't end
	-- before task.spawn returns (that left a dead thread stored and froze later crafts)
	local craft = state and state.craft
	if craft and not craft.paused and not self._CraftRefreshThread then
		self._CraftRefreshThread = task.spawn(function()
			local current
			repeat
				task.wait(CRAFT_REFRESH_INTERVAL)
				self:_RefreshCraftBillboard()
				current = self._CraftState and self._CraftState.craft
			until self._Destroyed or not current or current.paused
			self._CraftRefreshThread = nil
		end)
	end
end

function ClientBaseBlueprint:_RefreshCraftBillboard()
	local state = self._CraftState
	local craft = state and state.craft
	local output = state and state.output

	if not craft and not output then
		self:HideCraftingProgress()
		self:OnCraftReceived()
		return
	end

	local isRunning = craft ~= nil and not craft.paused
	local progress, secsRemaining = StationCraft.GetUnitProgress(state)
	self:ShowCraftingProgress(isRunning and progress or 1, nil, not isRunning)
	if not isRunning then
		self:OnCraftReceived()
	end

	local label = self._CraftingTimeLabel
	if not label then return end

	local ready = output and output.quantity or 0
	if craft and craft.paused then
		label.Text = string.format("%d ready · Full", ready)
	elseif craft then
		local timeText = StationCraft.FormatTime(secsRemaining or 0)
		label.Text = ready > 0 and string.format("%d ready · %s", ready, timeText) or timeText
	else
		label.Text = string.format("%d ready", ready)
	end
end

-- Cleanup
function ClientBaseBlueprint:Destroy()
	self._Destroyed = true
	self._CraftState = nil
	self:HideHoverLabel()
	self:ClearWrongBlockHighlights()
	self:HideCraftingProgress()
	self:_DestroyRequirementsBillboard()
	self:_DestroyNameBillboard()
	self.Model = nil
end

return ClientBaseBlueprint
