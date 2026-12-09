--[=[
	BlueprintPlacementController
	Handles blueprint placement preview and placement when Blueprint item is equipped

	ROTATION: R (desktop) or the HUD RotateButton (touch) turns the preview 90 degrees around
	its anchor (BlueprintRotation), always the same way. Every placement starts at 0.
]=]

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local StarterPlayer = game:GetService("StarterPlayer")

-- Knit packages
local Packages = ReplicatedStorage.Packages
local Knit = require(Packages.Knit)

-- Data
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BlueprintDefinitions = require(ReplicatedStorage.Shared.Data.Blueprints)
local BlueprintFootprint = require(ReplicatedStorage.Shared.Utils.BlueprintFootprint)
local BlueprintRotation = require(ReplicatedStorage.Shared.Utils.BlueprintRotation)
local ClientBaseBlueprint = require(StarterPlayer.StarterPlayerScripts.Client.Classes.Blueprints.BaseBlueprint)

-- Rodux
local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)
local UIActions = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions.UIActions)

-- Player
local player = Players.LocalPlayer
local mouse = player:GetMouse()

-- BlueprintPlacementController
local BlueprintPlacementController = Knit.CreateController({
	Name = "BlueprintPlacementController",
})

-- Constants
local PREVIEW_TRANSPARENCY = 0.55
local GRID_SIZE = 2 -- Same as BuildingController (2-stud grid)
local HIGHLIGHT_VALID_COLOR = Color3.fromRGB(100, 200, 255) -- Blue for valid
local HIGHLIGHT_INVALID_COLOR = Color3.fromRGB(255, 80, 80) -- Red for invalid
local HIGHLIGHT_UPGRADE_COLOR = Color3.fromRGB(90, 230, 110) -- Green: upgrade blueprint touching its station
local DEFAULT_BLOCK_SIZE = Vector3.new(4, 4, 4) -- Default anchor block size
local ROTATE_KEY = Enum.KeyCode.R
local CanvasConfig = require(ReplicatedStorage.Shared.Config.CanvasConfig)

-- Services (to be initialized)
local BlueprintService
local InventoryService
local ZoneService
local TextNotificationController

-- Placement state
local placementMode = false
local currentBlueprintType = nil
local currentDefinition = nil
local anchorBlockSize = DEFAULT_BLOCK_SIZE -- Size of the anchor block
local previewModel = nil
local previewGlassModel = nil -- Glass copy for highlights
local previewHighlight = nil -- Single highlight on the glass model
local currentPosition = nil -- Position of the anchor (PrimaryPart)
local currentRotation = 0 -- 0/90/180/270 around the anchor (BlueprintRotation), back to 0 for every placement
local isValidPlacement = false
local placementError = nil -- Why the current position is refused, shown on click (upgrades only)

-- Structure placement state (for completed blueprints)
local isStructurePlacement = false -- true when placing a completed structure, false for blueprint
local currentStructureItemName = nil -- Item name when placing a structure

-- References (populated from ZoneService assignment)
local buildingZone = nil
local buildingArea = nil

-- Active blueprints on client: only the ones on the canvas shown in the zone (CanvasService)
local activeBlueprints = {} -- { [blueprintId]: ClientBaseBlueprint }
local activeCanvas = 1 -- canvas shown in the zone, set by CanvasService.CanvasChanged
local showAllBlocks = true -- ghosts show their whole structure (false while a block is equipped)

-- Mobile state
local isMobile = false
local mobilePreviewActive = false
local isDragging = false
local touchStartedOnPreview = false
local touchStartPosition = nil
local MOBILE_TAP_THRESHOLD = 10

--|| Private Functions ||--

-- Get building zone references (populated from ZoneService assignment)
local function getBuildingZone()
	return buildingZone, buildingArea
end

local zoneChildAddedConnection = nil

-- A blueprint model streamed in after its BlueprintPlaced signal (join, streaming):
-- attach it to the client blueprint so visuals, billboards and interactions work
local function onZoneChildAdded(child)
	if not (child.Name:find("^Blueprint_") or child.Name:find("^CompletedBlueprint_")) then return end

	local bpId = child:WaitForChild("BlueprintId", 5)
	local blueprint = bpId and activeBlueprints[bpId.Value]
	if not blueprint or blueprint.Model == child then return end

	-- Never swap a live completed model back to its ghost
	local current = blueprint.Model
	if current and current.Parent and current:FindFirstChild("IsCompletedStructure")
		and not child:FindFirstChild("IsCompletedStructure") then
		return
	end

	blueprint:SetModel(child)
	blueprint:UpdateVisuals()
end

-- Initialize zone references from assigned zone name
local function initializeZone(zoneName)
	buildingZone = Workspace:WaitForChild(zoneName)
	buildingArea = buildingZone:WaitForChild("BuildingArea")

	if zoneChildAddedConnection then
		zoneChildAddedConnection:Disconnect()
	end
	zoneChildAddedConnection = buildingZone.ChildAdded:Connect(onZoneChildAdded)
end

-- Get building area origin (floor level)
local function getBuildingAreaOrigin()
	local _, area = getBuildingZone()
	if not area then return Vector3.new(0, 0, 0) end

	local areaPosition = area.Position
	return Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)
end

-- Snap position to grid based on block size (same as BuildingController)
-- 4x4x4 blocks (half=2) snap to even positions: 2, 4, 6...
-- 2x2x2 blocks (half=1) snap to odd positions: 1, 3, 5...
local function snapToGridForBlockSize(position: Vector3, blockSize: Vector3): Vector3
	local halfSize = blockSize / 2

	local function snapAxis(value, halfBlockSize)
		if halfBlockSize % GRID_SIZE == 0 then
			-- Block half-size is multiple of grid (4x4x4), snap to grid multiples
			return math.round(value / GRID_SIZE) * GRID_SIZE
		else
			-- Block half-size is not multiple of grid (2x2x2), snap to offset grid
			local gridHalf = GRID_SIZE / 2
			return math.round((value - gridHalf) / GRID_SIZE) * GRID_SIZE + gridHalf
		end
	end

	return Vector3.new(
		snapAxis(position.X, halfSize.X),
		snapAxis(position.Y, halfSize.Y),
		snapAxis(position.Z, halfSize.Z)
	)
end

-- Check if a single block position is within building area bounds
local function isBlockWithinBounds(blockCenter: Vector3, blockSize: Vector3, areaOrigin: Vector3): boolean
	local relativePos = blockCenter - areaOrigin
	local halfBlockSize = blockSize / 2

	local blockMin = relativePos - halfBlockSize
	local blockMax = relativePos + halfBlockSize

	return blockMin.X >= -32 and blockMax.X <= 32 and
	       blockMin.Y >= 0 and blockMax.Y <= 64 and
	       blockMin.Z >= -32 and blockMax.Z <= 32
end

-- Check if all blocks of the blueprint are within building area bounds
-- anchorPosition: world position of anchor block center
-- definition: blueprint definition with blocks table
-- rotation: 0/90/180/270 around the anchor
local function areAllBlocksWithinBounds(anchorPosition: Vector3, definition, rotation: number, areaOrigin: Vector3): boolean
	if not definition or not definition.blocks then
		return false
	end

	for _, blockReq in ipairs(definition.blocks) do
		-- Get block type config to determine block size
		local blockConfig = ItemData.GetItem(blockReq.blockType)
		local blockSize = blockConfig and blockConfig.blockSize or DEFAULT_BLOCK_SIZE

		-- Calculate this block's world position (anchor + offset)
		-- Offset is in world units, block center = anchor center + offset + half block size adjustment
		local blockCenter = anchorPosition + BlueprintRotation.RotateOffset(blockReq.offset, rotation)

		if not isBlockWithinBounds(blockCenter, blockSize, areaOrigin) then
			return false
		end
	end

	return true
end

-- Get a model from ReplicatedStorage by path
local function getModelByPath(modelPath)
	if not modelPath then
		return nil
	end

	-- Parse model path (e.g., "ReplicatedStorage.Assets.Blueprints.Workbench")
	local pathParts = string.split(modelPath, ".")
	local current = ReplicatedStorage

	-- Skip first part if it's "ReplicatedStorage"
	local startIndex = 1
	if pathParts[1] == "ReplicatedStorage" then
		startIndex = 2
	end

	for i = startIndex, #pathParts do
		current = current:FindFirstChild(pathParts[i])
		if not current then
			warn("[BlueprintPlacementController] Model not found at path:", modelPath)
			return nil
		end
	end

	return current
end

-- Get the blueprint model from ReplicatedStorage
local function getBlueprintModel(definition)
	if not definition or not definition.modelPath then
		return nil
	end
	return getModelByPath(definition.modelPath)
end

-- Get the completed structure model from ReplicatedStorage
local function getCompletedModel(definition)
	if not definition or not definition.completedModelPath then
		return nil
	end
	return getModelByPath(definition.completedModelPath)
end

-- Create preview model for blueprint or structure placement
-- Clones the actual model and makes it transparent for preview
-- forStructure: if true, uses completedModelPath instead of modelPath
local function createPreviewModel(blueprintType, forStructure)
	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then
		warn("[BlueprintPlacementController] Unknown blueprint type:", blueprintType)
		return nil
	end

	-- Get the source model from ReplicatedStorage
	local sourceModel
	if forStructure then
		sourceModel = getCompletedModel(definition)
		if not sourceModel then
			warn("[BlueprintPlacementController] Could not find completed model for:", blueprintType)
			return nil
		end
	else
		sourceModel = getBlueprintModel(definition)
		if not sourceModel then
			warn("[BlueprintPlacementController] Could not find blueprint model for:", blueprintType)
			return nil
		end
	end

	if not sourceModel:IsA("Model") then
		local modelPath = forStructure and definition.completedModelPath or definition.modelPath
		warn("[BlueprintPlacementController] Model path does not point to a Model:", modelPath)
		return nil
	end

	if not sourceModel.PrimaryPart then
		warn("[BlueprintPlacementController] Model has no PrimaryPart (anchor):", blueprintType)
		return nil
	end

	-- Clone the model for preview
	local preview = sourceModel:Clone()
	preview.Name = (forStructure and "StructurePreview_" or "BlueprintPreview_") .. blueprintType

	-- Make all parts transparent and non-collidable
	for _, descendant in ipairs(preview:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Transparency = PREVIEW_TRANSPARENCY
			descendant.CanCollide = false
			descendant.Anchored = true
			descendant.CastShadow = false
		end
	end

	-- Also apply to PrimaryPart
	if preview.PrimaryPart then
		preview.PrimaryPart.Transparency = PREVIEW_TRANSPARENCY
		preview.PrimaryPart.CanCollide = false
		preview.PrimaryPart.Anchored = true
		preview.PrimaryPart.CastShadow = false
	end

	return preview
end

-- Create a glass copy of the model with a single highlight on the whole glass model
local function createGlassHighlight(model)
	local glassCopy = model:Clone()
	glassCopy.Name = model.Name .. "_Glass"

	for _, descendant in ipairs(glassCopy:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.Material = Enum.Material.Glass
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Anchored = true
		end
	end

	if glassCopy:IsA("Model") and glassCopy.PrimaryPart then
		glassCopy.PrimaryPart.Transparency = 1
		glassCopy.PrimaryPart.Material = Enum.Material.Glass
		glassCopy.PrimaryPart.CanCollide = false
		glassCopy.PrimaryPart.CanQuery = false
		glassCopy.PrimaryPart.CanTouch = false
		glassCopy.PrimaryPart.Anchored = true
	end

	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.8
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = HIGHLIGHT_VALID_COLOR
	highlight.FillColor = HIGHLIGHT_VALID_COLOR
	highlight.Adornee = glassCopy
	highlight.Parent = glassCopy

	return glassCopy, highlight
end

-- Hide mobile preview and reset state
local function hideMobilePreview()
	mobilePreviewActive = false
	isDragging = false
	touchStartedOnPreview = false
	touchStartPosition = nil
	if previewModel then previewModel.Parent = nil end
	if previewGlassModel then previewGlassModel.Parent = nil end
end

-- Same checks as the server for the anchor at anchorPosition (world), turned by currentRotation:
-- inside the BuildingArea, no overlap, and upgrades must touch their station (sets placementError)
local function isPlacementValid(anchorPosition: Vector3): boolean
	local areaOrigin = getBuildingAreaOrigin()
	local isValid = areAllBlocksWithinBounds(anchorPosition, currentDefinition, currentRotation, areaOrigin)
	placementError = nil

	local anchorRelative = anchorPosition - areaOrigin
	if isValid then
		for _, blueprint in pairs(activeBlueprints) do
			if blueprint.Definition and BlueprintFootprint.Overlaps(currentDefinition, anchorRelative, currentRotation, blueprint.Definition, blueprint.RelativePosition, blueprint.Rotation) then
				isValid = false
				break
			end
		end
	end
	if isValid and currentDefinition.upgrade
		and not BlueprintFootprint.FindUpgradeTarget(currentDefinition, anchorRelative, currentRotation, activeBlueprints)
	then
		isValid = false
		placementError = "Place it touching your " .. currentDefinition.upgrade.stationType
	end

	return isValid
end

-- Compute blueprint position from screen coordinates (shared by desktop and mobile)
local function computeBlueprintPosition(screenX: number, screenY: number): (Vector3?, boolean)
	local _, area = getBuildingZone()
	if not area then return nil, false end

	local character = player.Character
	if not character or not character.PrimaryPart then return nil, false end

	local camera = Workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(screenX, screenY)
	local rayOrigin = ray.Origin
	local rayDirection = ray.Direction * 1000

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Blacklist

	local filterList = {player.Character, previewModel}
	if previewGlassModel then
		table.insert(filterList, previewGlassModel)
	end
	raycastParams.FilterDescendantsInstances = filterList

	local raycastResult = Workspace:Raycast(rayOrigin, rayDirection, raycastParams)
	if not raycastResult then return nil, false end

	local hitPosition = raycastResult.Position
	local hitNormal = raycastResult.Normal

	local areaOrigin = getBuildingAreaOrigin()

	local targetPosition = hitPosition + (hitNormal * (anchorBlockSize.Y / 2))
	local snappedPosition = snapToGridForBlockSize(targetPosition, anchorBlockSize)

	local relativePos = snappedPosition - areaOrigin
	local halfBlockSize = anchorBlockSize / 2
	local clampedRelativeX = math.clamp(relativePos.X, -32 + halfBlockSize.X, 32 - halfBlockSize.X)
	local clampedRelativeZ = math.clamp(relativePos.Z, -32 + halfBlockSize.Z, 32 - halfBlockSize.Z)
	local clampedPosition = Vector3.new(
		areaOrigin.X + clampedRelativeX,
		snappedPosition.Y,
		areaOrigin.Z + clampedRelativeZ
	)
	clampedPosition = snapToGridForBlockSize(clampedPosition, anchorBlockSize)

	return clampedPosition, isPlacementValid(clampedPosition)
end

-- Apply computed position to preview models and highlight
local function applyBlueprintPreviewPosition(position: Vector3, isValid: boolean)
	currentPosition = position
	isValidPlacement = isValid

	local anchorCFrame = CFrame.new(position) * BlueprintRotation.ToCFrame(currentRotation)

	if previewModel.PrimaryPart then
		previewModel:SetPrimaryPartCFrame(anchorCFrame)
	end

	if previewGlassModel then
		if previewGlassModel:IsA("Model") and previewGlassModel.PrimaryPart then
			previewGlassModel:SetPrimaryPartCFrame(anchorCFrame)
		end
	end

	if previewHighlight then
		local validColor = currentDefinition and currentDefinition.upgrade and HIGHLIGHT_UPGRADE_COLOR or HIGHLIGHT_VALID_COLOR
		local targetColor = isValid and validColor or HIGHLIGHT_INVALID_COLOR
		previewHighlight.OutlineColor = targetColor
		previewHighlight.FillColor = targetColor
	end

	if not previewModel.Parent then
		previewModel.Parent = Workspace
	end
	if previewGlassModel and not previewGlassModel.Parent then
		previewGlassModel.Parent = Workspace
	end
end

-- Check if a screen tap hits the preview model (for mobile placement confirmation)
local function isTapOnPreview(screenX: number, screenY: number): boolean
	if not previewModel or not previewModel.Parent then return false end

	local camera = Workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(screenX, screenY)

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
	local filterList = {player.Character}
	if previewGlassModel then
		table.insert(filterList, previewGlassModel)
	end
	raycastParams.FilterDescendantsInstances = filterList

	local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, raycastParams)
	if not result then return false end

	return result.Instance == previewModel or result.Instance:IsDescendantOf(previewModel)
end

-- Update preview position (desktop only — mobile uses touch events)
local function updatePreview()
	if not placementMode or not previewModel or not currentBlueprintType or not currentDefinition then
		return
	end

	local _, area = getBuildingZone()
	if not area then
		if previewModel.Parent then previewModel.Parent = nil end
		if previewGlassModel and previewGlassModel.Parent then previewGlassModel.Parent = nil end
		return
	end

	local character = player.Character
	if not character or not character.PrimaryPart then
		if previewModel.Parent then previewModel.Parent = nil end
		if previewGlassModel and previewGlassModel.Parent then previewGlassModel.Parent = nil end
		return
	end

	local position, isValid = computeBlueprintPosition(mouse.X, mouse.Y)
	if not position then
		if previewModel.Parent then previewModel.Parent = nil end
		if previewGlassModel and previewGlassModel.Parent then previewGlassModel.Parent = nil end
		return
	end

	applyBlueprintPreviewPosition(position, isValid)
end

-- Get anchor block size from definition (first block or block at offset 0,0,0)
local function getAnchorBlockSize(definition)
	if not definition or not definition.blocks or #definition.blocks == 0 then
		return DEFAULT_BLOCK_SIZE
	end

	-- Find the anchor block (offset 0,0,0) or use first block
	local anchorBlockType = nil
	for _, blockReq in ipairs(definition.blocks) do
		if blockReq.offset == Vector3.new(0, 0, 0) then
			anchorBlockType = blockReq.blockType
			break
		end
	end

	-- Fallback to first block if no 0,0,0 offset found
	if not anchorBlockType then
		anchorBlockType = definition.blocks[1].blockType
	end

	-- Get block size from ItemData
	local blockConfig = ItemData.GetItem(anchorBlockType)
	if blockConfig and blockConfig.blockSize then
		return blockConfig.blockSize
	end

	return DEFAULT_BLOCK_SIZE
end

-- Start placement mode for blueprint or structure
-- forStructure: if true, placing a completed structure; structureItemName is the item name
local function startPlacementMode(blueprintType, forStructure, structureItemName)
	if placementMode then
		stopPlacementMode()
	end

	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then
		warn("[BlueprintPlacementController] Unknown blueprint type:", blueprintType)
		return
	end

	placementMode = true
	currentBlueprintType = blueprintType
	currentDefinition = definition
	currentRotation = 0
	isStructurePlacement = forStructure or false
	currentStructureItemName = structureItemName
	Store:dispatch(UIActions.setPlacingBlueprint(true))

	-- Get anchor block size for proper grid snapping
	anchorBlockSize = getAnchorBlockSize(definition)
	print("[BlueprintPlacementController] Anchor block size:", anchorBlockSize)

	-- Create preview model (clones from ReplicatedStorage)
	previewModel = createPreviewModel(blueprintType, isStructurePlacement)
	if not previewModel then
		warn("[BlueprintPlacementController] Failed to create preview model")
		stopPlacementMode()
		return
	end

	-- Create glass copy with highlight
	previewGlassModel, previewHighlight = createGlassHighlight(previewModel)
	previewGlassModel.Parent = Workspace

	local modeType = isStructurePlacement and "structure" or "blueprint"
	print("[BlueprintPlacementController] Started", modeType, "placement mode for:", blueprintType)
end

-- Stop placement mode
local function stopPlacementMode()
	if not placementMode then
		return
	end

	placementMode = false
	currentBlueprintType = nil
	currentDefinition = nil
	currentPosition = nil
	currentRotation = 0
	Store:dispatch(UIActions.setPlacingBlueprint(false))
	isValidPlacement = false
	placementError = nil
	anchorBlockSize = DEFAULT_BLOCK_SIZE
	isStructurePlacement = false
	currentStructureItemName = nil
	mobilePreviewActive = false
	isDragging = false
	touchStartedOnPreview = false
	touchStartPosition = nil

	-- Destroy preview
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end

	-- Destroy glass copy (highlights are children, destroyed with it)
	if previewGlassModel then
		previewGlassModel:Destroy()
		previewGlassModel = nil
	end
	previewHighlight = nil

	print("[BlueprintPlacementController] Stopped placement mode")
end

-- Update all active blueprints show/hide full structure
local function setAllBlueprintsShowAll(showAll)
	showAllBlocks = showAll
	for _, blueprint in pairs(activeBlueprints) do
		blueprint.ShowAllBlocks = showAll
		blueprint:UpdateVisuals()
	end
end

-- Handle item equipped
local function onItemEquipped(slot, itemName)
	local itemConfig = ItemData.GetItem(itemName)

	if itemConfig and itemConfig.isBlueprintTool then
		-- Blueprint tool - place a new blueprint ghost
		setAllBlueprintsShowAll(true)
		if itemConfig.blueprintType then
			startPlacementMode(itemConfig.blueprintType, false, nil)
		else
			warn("[BlueprintPlacementController] Blueprint item missing blueprintType in config:", itemName)
		end
	elseif itemConfig and itemConfig.isStructure then
		-- Structure item - place a completed structure
		setAllBlueprintsShowAll(true)
		if itemConfig.blueprintType then
			startPlacementMode(itemConfig.blueprintType, true, itemName)
		else
			warn("[BlueprintPlacementController] Structure item missing blueprintType in config:", itemName)
		end
	elseif itemConfig and itemConfig.type == "Block" and itemConfig.blockSize then
		-- Building block equipped - progressive reveal
		if placementMode then
			stopPlacementMode()
		end
		setAllBlueprintsShowAll(false)
	else
		-- Not a block, blueprint, or structure - show full structure
		if placementMode then
			stopPlacementMode()
		end
		setAllBlueprintsShowAll(true)
	end
end

-- Handle item unequipped
local function onItemUnequipped()
	if placementMode then
		stopPlacementMode()
	end
	setAllBlueprintsShowAll(true)
end

-- Handle mouse click for placement
local function onMouseClick()
	if not placementMode or not currentPosition or not currentBlueprintType then
		return
	end

	if not isValidPlacement then
		if placementError then
			TextNotificationController:Show(placementError, HIGHLIGHT_INVALID_COLOR)
		end
		warn("[BlueprintPlacementController] Invalid placement position")
		return
	end

	-- Debug: print position being sent
	local areaOrigin = getBuildingAreaOrigin()
	print("[BlueprintPlacementController] Sending position:", currentPosition)
	print("[BlueprintPlacementController] Area origin:", areaOrigin)
	print("[BlueprintPlacementController] Relative position:", currentPosition - areaOrigin)

	if isStructurePlacement then
		-- Place completed structure via server
		BlueprintService:PlaceStructure(currentPosition, currentStructureItemName, currentRotation)
			:andThen(function(success, structureIdOrError)
				if success then
					print("[BlueprintPlacementController] Structure placed:", structureIdOrError)

					-- Stop placement mode after successful placement
					stopPlacementMode()

					-- Unequip the item (item is consumed by server)
					InventoryService:UnequipItem()
				else
					warn("[BlueprintPlacementController] Failed to place structure:", structureIdOrError)
				end
			end)
			:catch(function(err)
				warn("[BlueprintPlacementController] Error placing structure:", err)
			end)
	else
		-- Place blueprint via server
		BlueprintService:PlaceBlueprint(currentPosition, currentBlueprintType, currentRotation)
			:andThen(function(success, blueprintIdOrError)
				if success then
					print("[BlueprintPlacementController] Blueprint placed:", blueprintIdOrError)

					-- Stop placement mode after successful placement
					stopPlacementMode()

					-- Unequip the item (consume it)
					InventoryService:UnequipItem()
				else
					warn("[BlueprintPlacementController] Failed to place blueprint:", blueprintIdOrError)
				end
			end)
			:catch(function(err)
				warn("[BlueprintPlacementController] Error placing blueprint:", err)
			end)
	end
end

-- Turn the preview 90 degrees around its anchor (R / HUD RotateButton)
local function rotatePlacement()
	if not placementMode or not currentDefinition then
		return
	end

	currentRotation = BlueprintRotation.Next(currentRotation)

	-- Desktop follows the mouse every frame; a touch preview stays where it is, so turn it now
	if isMobile and mobilePreviewActive and currentPosition and previewModel then
		applyBlueprintPreviewPosition(currentPosition, isPlacementValid(currentPosition))
	end
end

-- Handle input
local function onInputBegan(input, gameProcessed)
	if gameProcessed then return end

	if input.UserInputType == Enum.UserInputType.Touch and isMobile then
		if not placementMode or not previewModel then return end

		local screenX = input.Position.X
		local screenY = input.Position.Y

		-- Check if tapping on preview — start drag, place on release if no movement
		if mobilePreviewActive and isTapOnPreview(screenX, screenY) then
			touchStartedOnPreview = true
			touchStartPosition = Vector2.new(screenX, screenY)
			isDragging = true
			return
		end

		-- Position or reposition preview
		touchStartedOnPreview = false
		local position, isValid = computeBlueprintPosition(screenX, screenY)
		if position then
			applyBlueprintPreviewPosition(position, isValid)
			mobilePreviewActive = true
			isDragging = true
		end

	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isMobile then
		if placementMode then
			onMouseClick()
		end
	end
end

-- Handle input changed (mobile drag)
local function onInputChanged(input, gameProcessed)
	if not isMobile then return end
	if input.UserInputType == Enum.UserInputType.Touch and isDragging and placementMode and previewModel then
		local screenX = input.Position.X
		local screenY = input.Position.Y
		local position, isValid = computeBlueprintPosition(screenX, screenY)
		if position then
			applyBlueprintPreviewPosition(position, isValid)
		end
	end
end

-- Handle input ended (mobile: place on release if tapped preview without dragging)
local function onInputEnded(input, gameProcessed)
	if not isMobile then return end
	if input.UserInputType == Enum.UserInputType.Touch then
		if touchStartedOnPreview and placementMode and mobilePreviewActive then
			local screenX = input.Position.X
			local screenY = input.Position.Y
			local moved = touchStartPosition and (Vector2.new(screenX, screenY) - touchStartPosition).Magnitude or 0
			if moved < MOBILE_TAP_THRESHOLD then
				local wasValid = isValidPlacement
				onMouseClick() -- an invalid tap only shows why
				if wasValid then
					hideMobilePreview()
				end
			end
		end
		isDragging = false
		touchStartedOnPreview = false
		touchStartPosition = nil
	end
end

-- Create client blueprint instance based on type (loads specific class if available)
local function createClientBlueprintInstance(data)
	local definition = BlueprintDefinitions.GetDefinition(data.blueprintType)
	if not definition then
		return ClientBaseBlueprint.new(data)
	end

	-- Try to load specific client class
	local clientClassName = definition.clientClass
	if clientClassName then
		local success, classModule = pcall(function()
			return require(StarterPlayer.StarterPlayerScripts.Client.Classes.Blueprints[clientClassName])
		end)

		if success and classModule then
			return classModule.new(data)
		end
	end

	-- Fallback to base class
	return ClientBaseBlueprint.new(data)
end

-- Handle blueprint placed signal from server
local function onBlueprintPlaced(blueprintData)
	-- Validate blueprintData is a table with required fields
	if type(blueprintData) ~= "table" then
		warn("[BlueprintPlacementController] Invalid blueprintData received (expected table, got " .. type(blueprintData) .. ")")
		return
	end

	if not blueprintData.id then
		warn("[BlueprintPlacementController] blueprintData missing 'id' field:", blueprintData)
		return
	end

	print("[BlueprintPlacementController] Blueprint placed by server:", blueprintData.id)

	-- Skip if already tracked (prevent duplicates)
	if activeBlueprints[blueprintData.id] then
		print("[BlueprintPlacementController] Blueprint already tracked, skipping:", blueprintData.id)
		return
	end

	-- Blueprints of hidden canvases have no model in the zone (the Rodux store still lists them)
	if (blueprintData.canvas or 1) ~= activeCanvas then
		return
	end

	-- Create client-side blueprint instance (uses specific class if available)
	local blueprint = createClientBlueprintInstance(blueprintData)
	blueprint.ShowAllBlocks = showAllBlocks
	activeBlueprints[blueprintData.id] = blueprint

	-- Find and store reference to the model
	local zone = getBuildingZone()
	if zone then
		-- Small delay to ensure model is created
		task.wait(0.1)

		for _, child in ipairs(zone:GetChildren()) do
			local bpId = child:FindFirstChild("BlueprintId")
			if bpId and bpId.Value == blueprintData.id then
				blueprint:SetModel(child)
				blueprint:UpdateVisuals()
				break
			end
		end
	end

	-- A station shown again by a canvas switch: its craft kept running, its last state is in the store
	local craftState = Store:getState().CraftingReducer.StationStates[blueprintData.id]
	if craftState and activeBlueprints[blueprintData.id] == blueprint then
		blueprint:SetCraftState(craftState)
	end
end

-- The canvas shown in the zone changed (switch, or the player's build loaded): keep only its
-- blueprints. blueprints = its blueprints (BaseBlueprint:Serialize), the current truth
local function onCanvasChanged(canvas, blueprints, isSwitch)
	activeCanvas = canvas

	local shown = {}
	for _, blueprintData in ipairs(blueprints) do
		shown[blueprintData.id] = true
	end
	for blueprintId, blueprint in pairs(activeBlueprints) do
		if not shown[blueprintId] then
			blueprint:Destroy()
			activeBlueprints[blueprintId] = nil
		end
	end

	-- onBlueprintPlaced yields while it looks for the model: one thread each
	for _, blueprintData in ipairs(blueprints) do
		task.spawn(onBlueprintPlaced, blueprintData)
	end

	if isSwitch then
		TextNotificationController:Show(string.format(CanvasConfig.SwitchedText, canvas), CanvasConfig.SwitchedColor)
	end
end

-- Handle blueprint removed signal from server
local function onBlueprintRemoved(blueprintId)
	print("[BlueprintPlacementController] Blueprint removed:", blueprintId)

	local blueprint = activeBlueprints[blueprintId]
	if blueprint then
		blueprint:Destroy()
		activeBlueprints[blueprintId] = nil
	end
end

-- Handle block filled in blueprint
local function onBlueprintBlockFilled(blueprintId, offset, blockType, isCorrect)
	local blueprint = activeBlueprints[blueprintId]
	if not blueprint then return end

	-- Update filled blocks
	local offsetKey = string.format("%d,%d,%d", offset.x, offset.y, offset.z)
	blueprint.FilledBlocks[offsetKey] = {
		blockType = blockType,
		blockId = "unknown", -- We don't have the blockId on client for this event
	}

	-- Update visuals
	local offsetVector = Vector3.new(offset.x, offset.y, offset.z)
	blueprint:UpdateBlockVisual(offsetVector)

	-- If wrong block, find the block model and add highlight
	if not isCorrect then
		local zone = getBuildingZone()
		if zone then
			-- Find the most recently placed block at this position
			local areaOrigin = getBuildingAreaOrigin()
			local worldPos = blueprint:OffsetToWorld(offsetVector, areaOrigin)

			for _, child in ipairs(zone:GetChildren()) do
				local blockId = child:FindFirstChild("BlockId")
				if blockId and (child:IsA("Model") or child:IsA("BasePart")) then
					local blockPos
					if child:IsA("Model") and child.PrimaryPart then
						blockPos = child.PrimaryPart.Position
					elseif child:IsA("BasePart") then
						blockPos = child.Position
					end

					if blockPos and (blockPos - worldPos).Magnitude < 2 then
						blueprint:CreateWrongBlockHighlight(child, blockId.Value)
						break
					end
				end
			end
		end
	end
end

-- Handle block removed from blueprint
local function onBlueprintBlockRemoved(blueprintId, offset)
	local blueprint = activeBlueprints[blueprintId]
	if not blueprint then return end

	-- Update filled blocks
	local offsetKey = string.format("%d,%d,%d", offset.x, offset.y, offset.z)
	blueprint.FilledBlocks[offsetKey] = nil

	-- Update visuals
	blueprint:UpdateBlockVisual(Vector3.new(offset.x, offset.y, offset.z))
end

-- Handle items put in a blueprint (definition.items)
local function onBlueprintItemDeposited(blueprintId, itemName, depositedTotal)
	local blueprint = activeBlueprints[blueprintId]
	if not blueprint then return end

	blueprint.DepositedItems[itemName] = depositedTotal
	blueprint:UpdateVisuals()
end

-- Handle blueprint completed
local function onBlueprintCompleted(blueprintId)
	local blueprint = activeBlueprints[blueprintId]
	if not blueprint then return end

	blueprint.CompletedAt = os.time()

	-- Update visuals
	blueprint:UpdateVisuals()

	-- Clear any wrong block highlights
	blueprint:ClearWrongBlockHighlights()
end

--|| Public Functions ||--

-- Check if placement mode is active
function BlueprintPlacementController:IsPlacementMode()
	return placementMode
end

-- Get current blueprint type being placed
function BlueprintPlacementController:GetCurrentBlueprintType()
	return currentBlueprintType
end

-- Whether the blueprint/structure preview is shown under the cursor
function BlueprintPlacementController:IsPreviewVisible()
	return placementMode and previewModel ~= nil and previewModel.Parent ~= nil
end

-- Turn the placement preview 90 degrees (HUD RotateButton on touch, R on desktop)
function BlueprintPlacementController:RotatePlacement()
	rotatePlacement()
end

-- Start placement mode externally (e.g., from UI)
function BlueprintPlacementController:StartPlacementMode(blueprintType)
	startPlacementMode(blueprintType)
end

-- Stop placement mode externally
function BlueprintPlacementController:StopPlacementMode()
	stopPlacementMode()
end

-- Get active blueprint by ID
function BlueprintPlacementController:GetActiveBlueprint(blueprintId)
	return activeBlueprints[blueprintId]
end

-- Get all active blueprints
function BlueprintPlacementController:GetActiveBlueprints()
	return activeBlueprints
end

-- The player's building zone (nil until assigned)
function BlueprintPlacementController:GetBuildingZone()
	return buildingZone
end

--|| Initialization ||--

function BlueprintPlacementController:KnitStart()
	BlueprintService = Knit.GetService("BlueprintService")
	InventoryService = Knit.GetService("InventoryService")
	ZoneService = Knit.GetService("ZoneService")
	TextNotificationController = Knit.GetController("TextNotificationController")

	-- Listen for zone assignment
	ZoneService.ZoneAssigned:Connect(function(name)
		initializeZone(name)
	end)

	-- Get assigned zone from server (returns a Promise)
	ZoneService:GetAssignedZone():andThen(function(zoneName)
		if zoneName then
			initializeZone(zoneName)
		end
	end)

	-- Connect to inventory signals
	InventoryService.ItemEquipped:Connect(onItemEquipped)
	InventoryService.ItemUnequipped:Connect(onItemUnequipped)

	-- Connect to blueprint service signals
	BlueprintService.BlueprintPlaced:Connect(onBlueprintPlaced)
	BlueprintService.BlueprintRemoved:Connect(onBlueprintRemoved)
	BlueprintService.BlueprintBlockFilled:Connect(onBlueprintBlockFilled)
	BlueprintService.BlueprintBlockRemoved:Connect(onBlueprintBlockRemoved)
	BlueprintService.BlueprintItemDeposited:Connect(onBlueprintItemDeposited)
	BlueprintService.BlueprintCompleted:Connect(onBlueprintCompleted)
	BlueprintService.StructurePlaced:Connect(onBlueprintPlaced) -- Structure uses same handler

	-- Canvases (CanvasService): only the shown one has blueprints here
	local CanvasService = Knit.GetService("CanvasService")
	CanvasService.CanvasChanged:Connect(onCanvasChanged)
	CanvasService.SwitchRefused:Connect(function(reason)
		TextNotificationController:Show(reason, CanvasConfig.ErrorColor)
	end)
	BlueprintService.StationUpgraded:Connect(function(stationName, tier)
		TextNotificationController:Show(string.format("%s upgraded to Tier %d!", stationName, tier), HIGHLIGHT_UPGRADE_COLOR)
	end)

	-- Structure names only show while the player is in the BuildingArea
	Knit.GetController("BuildingController").BuildingAreaChanged:Connect(function()
		for _, blueprint in pairs(activeBlueprints) do
			blueprint:RefreshNameBillboard()
		end
	end)

	-- Platform detection
	isMobile = UserInputService.TouchEnabled

	-- Update preview every frame (desktop only)
	RunService.RenderStepped:Connect(function()
		if placementMode and not isMobile then
			updatePreview()
		end
	end)

	-- R turns the preview while placing
	Knit.GetController("KeybindController"):Register("RotateBlueprint", ROTATE_KEY, rotatePlacement, {
		condition = function()
			return placementMode
		end,
	})

	-- Handle input
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	UserInputService.InputEnded:Connect(onInputEnded)

	print("[BlueprintPlacementController] Initialized")
end

return BlueprintPlacementController
