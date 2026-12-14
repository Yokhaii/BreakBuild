--[=[
	BlueprintService
	Server-side service for managing blueprint placement and filling
]=]

local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)
local Signal = require(game:GetService("ReplicatedStorage").Packages.Signal)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local BlueprintDefinitions = require(ReplicatedStorage.Shared.Data.Blueprints)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BlueprintFootprint = require(ReplicatedStorage.Shared.Utils.BlueprintFootprint)
local BlueprintRotation = require(ReplicatedStorage.Shared.Utils.BlueprintRotation)
local ServerBaseBlueprint = require(game:GetService("ServerScriptService").Server.Classes.Blueprints.BaseBlueprint)

-- Services (to be initialized)
local DataService
local InventoryService
local BuildingService
local BreakingService
local ZoneService
local DroppedItemService
local CanvasService

local BlueprintService = Knit.CreateService({
	Name = "BlueprintService",
	Client = {
		BlueprintPlaced = Knit.CreateSignal(), -- (blueprintData)
		BlueprintRemoved = Knit.CreateSignal(), -- (blueprintId)
		BlueprintBlockFilled = Knit.CreateSignal(), -- (blueprintId, offset, blockType, isCorrect)
		BlueprintBlockRemoved = Knit.CreateSignal(), -- (blueprintId, offset)
		BlueprintItemDeposited = Knit.CreateSignal(), -- (blueprintId, itemName, depositedTotal)
		BlueprintCompleted = Knit.CreateSignal(), -- (blueprintId)
		StructurePlaced = Knit.CreateSignal(), -- (structureData) - when completed structure is placed from inventory
		StationUpgraded = Knit.CreateSignal(), -- (stationDisplayName, tier) - an upgrade now applies to a station
	},

	-- Server-side signal fired after a blueprint is placed, filled, completed or removed, or shown
	-- again by a canvas switch: (player, blueprintId)
	BlueprintChanged = Signal.new(),
})

-- Constants
local GRID_SIZE = 2 -- Same as BuildingService (2-stud grid)
local BUILDING_AREA_SIZE = Vector3.new(64, 64, 64)

-- Active blueprint instances (by player)
local playerBlueprints = {} -- { [Player]: { [blueprintId]: ServerBaseBlueprint } }

--|| Private Functions ||--

-- Get building zone references for a specific player
local function getPlayerBuildingZone(player)
	local zoneData = ZoneService:GetPlayerZone(player)
	if not zoneData then return nil, nil end
	return zoneData.zone, zoneData.area
end

-- Get building area origin (floor level) for a specific player
local function getBuildingAreaOrigin(player)
	local origin = ZoneService:GetPlayerBuildingAreaOrigin(player)
	if not origin then return Vector3.new(0, 0, 0) end
	return origin
end

-- Get player's blueprint data
local function getBlueprintData(player)
	local playerData = DataService:GetData(player)
	if not playerData then return nil end
	return playerData.Blueprints
end

-- Generate unique blueprint ID
local function generateBlueprintId(player)
	local blueprintData = getBlueprintData(player)
	if not blueprintData then return tostring(tick()) end

	local id = string.format("%s_bp_%d", player.UserId, blueprintData.NextBlueprintId)
	blueprintData.NextBlueprintId = blueprintData.NextBlueprintId + 1

	return id
end

-- Create blueprint class instance based on type
local function createBlueprintInstance(data)
	local definition = BlueprintDefinitions.GetDefinition(data.blueprintType)
	if not definition then
		return ServerBaseBlueprint.new(data)
	end

	-- Try to load specific class
	local serverClassName = definition.serverClass
	if serverClassName then
		local success, classModule = pcall(function()
			return require(game:GetService("ServerScriptService").Server.Classes.Blueprints[serverClassName])
		end)

		if success and classModule then
			return classModule.new(data)
		end
	end

	-- Fallback to base class
	return ServerBaseBlueprint.new(data)
end

-- Snap position to grid based on block size (same as BuildingService)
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

-- Get anchor block size from definition
local function getAnchorBlockSize(definition)
	local DEFAULT_BLOCK_SIZE = Vector3.new(4, 4, 4)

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

-- Check if a single block position is within building area bounds
local function isBlockWithinBounds(blockCenter: Vector3, blockSize: Vector3): boolean
	local halfBlockSize = blockSize / 2

	local blockMin = blockCenter - halfBlockSize
	local blockMax = blockCenter + halfBlockSize

	-- Small tolerance for floating point precision errors
	local TOLERANCE = 0.1

	-- Building area bounds: X/Z from -32 to +32, Y from 0 to 64
	return blockMin.X >= -32 - TOLERANCE and blockMax.X <= 32 + TOLERANCE and
	       blockMin.Y >= 0 - TOLERANCE and blockMax.Y <= 64 + TOLERANCE and
	       blockMin.Z >= -32 - TOLERANCE and blockMax.Z <= 32 + TOLERANCE
end

-- Check if ALL blocks of the blueprint are within building area bounds
-- anchorPosition: position of anchor block center relative to area origin
-- definition: blueprint definition with blocks table
-- rotation: 0/90/180/270 around the anchor (BlueprintRotation)
local function areAllBlocksWithinBounds(anchorRelativePosition: Vector3, definition, rotation: number): boolean
	if not definition or not definition.blocks then
		return false
	end

	local DEFAULT_BLOCK_SIZE = Vector3.new(4, 4, 4)

	for _, blockReq in ipairs(definition.blocks) do
		-- Get block type config to determine block size
		local blockConfig = ItemData.GetItem(blockReq.blockType)
		local blockSize = blockConfig and blockConfig.blockSize or DEFAULT_BLOCK_SIZE

		-- Calculate this block's relative position (anchor + offset)
		local blockCenter = anchorRelativePosition + BlueprintRotation.RotateOffset(blockReq.offset, rotation)

		if not isBlockWithinBounds(blockCenter, blockSize) then
			print("[BlueprintService] Block out of bounds:", blockReq.blockType, "at", blockCenter)
			return false
		end
	end

	return true
end

-- Handle blueprint completion - replace blocks with completed model
-- "Workbench upgraded to Tier 2!": after an upgrade (or a station next to one) is completed or placed
local function notifyStationTier(player, blueprint)
	if not blueprint.Definition then return end
	local blueprints = BlueprintService:GetCanvasBlueprints(player, blueprint.Canvas)

	local station = blueprint
	if blueprint.Definition.upgrade then
		station = BlueprintFootprint.FindUpgradeTarget(blueprint.Definition, blueprint.RelativePosition, blueprint.Rotation, blueprints)
	end
	if not station then return end

	local tier = BlueprintFootprint.GetStationTier(station, blueprints)
	if tier > 1 then
		BlueprintService.Client.StationUpgraded:Fire(player, station.Definition.displayName, tier)
	end
end

local function onBlueprintCompleted(player, blueprint)
	print("[BlueprintService] Blueprint completed:", blueprint.Id)

	local areaOrigin = getBuildingAreaOrigin(player)

	-- Remove all the individual blocks that were placed for this blueprint
	if BuildingService and blueprint.FilledBlocks then
		for offsetKey, blockData in pairs(blueprint.FilledBlocks) do
			if blockData.blockId then
				-- Remove block without giving item back (it's part of the structure now)
				BuildingService:RemoveBlockSilent(player, blockData.blockId)
			end
		end
	end

	-- Create the completed structure model
	local zoneData = ZoneService:GetPlayerZone(player)
	local parentZone = zoneData and zoneData.zone or nil
	local completedModel = blueprint:CreateCompletedModel(areaOrigin, parentZone)
	if not completedModel then
		warn("[BlueprintService] Failed to create completed model for:", blueprint.Id)
		return
	end

	-- Register as breakable with BreakingService
	if BreakingService then
		local breakableId = blueprint:GetBreakableId()
		local dropItem = blueprint:GetDropItemName()

		BreakingService:RegisterBreakable(player, breakableId, {
			materialType = "Structure",
			dropItem = dropItem or "",
			dropAmount = 1,
			position = completedModel.PrimaryPart and completedModel.PrimaryPart.Position or areaOrigin + blueprint.RelativePosition,
			part = completedModel,
			customBreakTime = 2.0,
			onBroken = function(breakingPlayer, brokenBreakableId)
				-- Handle structure destruction
				BlueprintService:OnStructureBroken(breakingPlayer, blueprint.Id)
			end,
		})
	end

	notifyStationTier(player, blueprint)
end

-- Compute the AABB (relative to the area origin) of a blueprint given its anchor center position
local function getBlueprintAABB(anchorRelative, definition, rotation)
	return BlueprintFootprint.GetAABB(definition, anchorRelative, rotation)
end

-- Check if blueprint overlaps with the player's blueprints on the canvas shown in the zone
local function hasCollision(player, anchorRelative, definition, rotation)
	for _, blueprint in pairs(BlueprintService:GetCanvasBlueprints(player)) do
		if not blueprint.Definition then continue end
		if BlueprintFootprint.Overlaps(definition, anchorRelative, rotation, blueprint.Definition, blueprint.RelativePosition, blueprint.Rotation) then
			return true
		end
	end

	return false
end

-- Upgrade blueprints (definition.upgrade) must touch a completed station of their type
local function getUpgradePlacementError(player, anchorRelative, definition, rotation)
	if not definition.upgrade then return nil end

	local target = BlueprintFootprint.FindUpgradeTarget(definition, anchorRelative, rotation, BlueprintService:GetCanvasBlueprints(player))
	if not target then
		return "Must touch your " .. definition.upgrade.stationType
	end
	return nil
end

-- How many blueprints of this type the player has placed (ghosts and completed structures)
local function countPlacedBlueprints(blueprintData, blueprintType)
	local count = 0
	for _, bp in ipairs(blueprintData.PlacedBlueprints) do
		if bp.blueprintType == blueprintType then
			count += 1
		end
	end
	return count
end

local function hasInventoryItem(inventory, itemName)
	for _, item in pairs(inventory.Hotbar) do
		if item.itemName == itemName then return true end
	end
	for _, item in pairs(inventory.Backpack) do
		if item.itemName == itemName then return true end
	end
	return false
end

-- Rotation sent by a client: 0/90/180/270, nil = 0 (BlueprintRotation). Anything else -> nil
local function readRotation(rotation): number?
	if rotation == nil then
		return 0
	end
	return BlueprintRotation.IsValid(rotation) and rotation or nil
end

-- Whether the blueprint is on the canvas shown in the player's zone (the only one they can touch)
local function isOnActiveCanvas(player, blueprint)
	return blueprint.Canvas == CanvasService:GetActiveCanvas(player)
end

--|| Public Functions ||--

-- Place a new blueprint
-- rotation: 0/90/180/270 around the anchor (nil = 0)
function BlueprintService:PlaceBlueprint(player, position, blueprintType, rotation)
	print("[BlueprintService] PlaceBlueprint called:", player.Name, blueprintType, rotation)

	rotation = readRotation(rotation)
	if not rotation then
		return false, "Invalid rotation"
	end

	-- Get blueprint definition
	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then
		warn("[BlueprintService] Unknown blueprint type:", blueprintType)
		return false, "Unknown blueprint type"
	end

	-- Get building area origin for this player
	local areaOrigin = getBuildingAreaOrigin(player)

	-- Get anchor block size for proper snapping
	local anchorBlockSize = getAnchorBlockSize(definition)

	-- Calculate relative position from anchor (client sends anchor center position)
	local worldPosition = Vector3.new(position.X or position.x, position.Y or position.y, position.Z or position.z)
	local snappedPosition = snapToGridForBlockSize(worldPosition, anchorBlockSize)

	-- Anchor relative position (center of anchor block relative to area origin)
	local anchorRelative = snappedPosition - areaOrigin

	print("[BlueprintService] World position received:", worldPosition)
	print("[BlueprintService] Area origin:", areaOrigin)
	print("[BlueprintService] Snapped position:", snappedPosition)
	print("[BlueprintService] Anchor relative position:", anchorRelative)
	print("[BlueprintService] Anchor block size:", anchorBlockSize)

	-- Validate placement - check each block individually
	if not areAllBlocksWithinBounds(anchorRelative, definition, rotation) then
		print("[BlueprintService] Bounds check FAILED")
		return false, "Outside building area"
	end
	print("[BlueprintService] Bounds check PASSED")

	if hasCollision(player, anchorRelative, definition, rotation) then
		return false, "Overlapping with existing structure"
	end

	local upgradeError = getUpgradePlacementError(player, anchorRelative, definition, rotation)
	if upgradeError then
		return false, upgradeError
	end

	-- Get player data
	local blueprintData = getBlueprintData(player)
	if not blueprintData then
		return false, "Player data not found"
	end

	-- Check max quantity
	if countPlacedBlueprints(blueprintData, blueprintType) >= definition.maxQuantity then
		return false, "Maximum quantity reached"
	end

	-- Check if player has the blueprint item equipped and consume it
	local inventory = InventoryService:GetInventory(player)
	if not inventory or not inventory.EquippedSlot then
		warn("[BlueprintService] No item equipped")
		return false, "No item equipped"
	end

	local equippedItem = inventory.Hotbar[inventory.EquippedSlot]
	local expectedItemName = blueprintType .. "Blueprint"
	if not equippedItem or equippedItem.itemName ~= expectedItemName then
		warn("[BlueprintService] Wrong item equipped:", equippedItem and equippedItem.itemName or "nil", "expected:", expectedItemName)
		return false, "Wrong item equipped"
	end

	-- Consume the blueprint item from inventory
	local consumed = InventoryService:RemoveItem(player, equippedItem.id, 1)
	if not consumed then
		warn("[BlueprintService] Failed to consume blueprint item")
		return false, "Failed to consume item"
	end

	-- Create blueprint data
	-- Store anchor center position (used by CreateModel to position PrimaryPart)
	local blueprintId = generateBlueprintId(player)
	local newBlueprintData = {
		id = blueprintId,
		blueprintType = blueprintType,
		relativePosition = {
			x = anchorRelative.X,
			y = anchorRelative.Y,
			z = anchorRelative.Z,
		},
		rotation = rotation,
		ownerId = player.UserId,
		canvas = CanvasService:GetActiveCanvas(player),
		completedAt = 0,
		filledBlocks = {},
		depositedItems = {},
	}

	-- Save to player data
	table.insert(blueprintData.PlacedBlueprints, newBlueprintData)

	-- Create blueprint instance
	local blueprint = createBlueprintInstance(newBlueprintData)

	-- Initialize player blueprint table if needed
	if not playerBlueprints[player] then
		playerBlueprints[player] = {}
	end
	playerBlueprints[player][blueprintId] = blueprint

	-- Create model in world
	local zoneData = ZoneService:GetPlayerZone(player)
	local parentZone = zoneData and zoneData.zone or nil
	blueprint:CreateModel(areaOrigin, parentZone)

	-- Connect events
	blueprint.OnCompleted:Connect(function()
		self.Client.BlueprintCompleted:Fire(player, blueprintId)
		-- Handle completion - replace with solid model
		onBlueprintCompleted(player, blueprint)
	end)

	-- Notify client
	self.Client.BlueprintPlaced:Fire(player, newBlueprintData)
	self.BlueprintChanged:Fire(player, blueprintId)

	print("[BlueprintService] Blueprint placed:", blueprintId)
	return true, blueprintId
end

-- Get blueprint at a specific world position
function BlueprintService:GetBlueprintAtPosition(player, worldPosition)
	local blueprints = self:GetCanvasBlueprints(player)

	local areaOrigin = getBuildingAreaOrigin(player)
	local relativePos = worldPosition - areaOrigin

	for _, blueprint in pairs(blueprints) do
		if not blueprint.Definition then continue end

		local bpMin, bpMax = getBlueprintAABB(blueprint.RelativePosition, blueprint.Definition, blueprint.Rotation)

		-- Check if position is within blueprint AABB
		if relativePos.X >= bpMin.X and relativePos.X < bpMax.X and
		   relativePos.Y >= bpMin.Y and relativePos.Y < bpMax.Y and
		   relativePos.Z >= bpMin.Z and relativePos.Z < bpMax.Z then
			-- Calculate offset relative to anchor (round to nearest integer for float safety),
			-- back in the definition's unrotated space
			local rawOffset = relativePos - blueprint.RelativePosition
			local offset = blueprint:UnrotateOffset(Vector3.new(
				math.round(rawOffset.X),
				math.round(rawOffset.Y),
				math.round(rawOffset.Z)
			))

			return blueprint, offset
		end
	end

	return nil, nil
end

-- Called when a block is placed inside a blueprint
function BlueprintService:OnBlockPlacedInBlueprint(player, blueprintId, offset, blockType, blockId)
	local blueprints = playerBlueprints[player]
	if not blueprints then return false, false end

	local blueprint = blueprints[blueprintId]
	if not blueprint then return false, false end

	-- Fill the block slot
	local success, isCorrect = blueprint:FillBlock(offset, blockType, blockId)

	if success then
		-- Update persisted data
		local blueprintData = getBlueprintData(player)
		if blueprintData then
			for _, bpData in ipairs(blueprintData.PlacedBlueprints) do
				if bpData.id == blueprintId then
					local offsetKey = string.format("%d,%d,%d", offset.X, offset.Y, offset.Z)
					bpData.filledBlocks[offsetKey] = {
						blockType = blockType,
						blockId = blockId,
					}

					if blueprint.CompletedAt > 0 then
						bpData.completedAt = blueprint.CompletedAt
					end
					break
				end
			end
		end

		-- Notify client
		self.Client.BlueprintBlockFilled:Fire(player, blueprintId, {
			x = offset.X,
			y = offset.Y,
			z = offset.Z,
		}, blockType, isCorrect)
		self.BlueprintChanged:Fire(player, blueprintId)
	end

	return success, isCorrect
end

-- Put one of the equipped item in a ghost blueprint that needs it (definition.items, e.g. Feathers):
-- one click = one item
function BlueprintService:DepositItem(player, blueprintId)
	local blueprint = self:GetBlueprint(player, blueprintId)
	if not blueprint or not isOnActiveCanvas(player, blueprint) then return false, "Blueprint not found" end

	if blueprint.CompletedAt > 0 or blueprint.IsStructureComplete then
		return false, "Blueprint already completed"
	end

	local inventory = InventoryService:GetInventory(player)
	local equippedItem = inventory and inventory.EquippedSlot and inventory.Hotbar[inventory.EquippedSlot]
	if not equippedItem then
		return false, "No item equipped"
	end

	local itemName = equippedItem.itemName
	local itemConfig = ItemData.GetItem(itemName)
	local displayName = itemConfig and itemConfig.displayName or itemName
	if blueprint:GetMissingItemCount(itemName) == 0 then
		return false, "This blueprint doesn't need more " .. displayName
	end

	-- A filled bucket (LavaBucket) only gives its liquid: the player keeps the empty bucket
	local consumed = if itemConfig and itemConfig.emptyBucket
		then InventoryService:ReplaceEquippedItem(player, itemConfig.emptyBucket)
		else InventoryService:RemoveItem(player, equippedItem.id, 1)
	if not consumed then
		return false, "Failed to consume item"
	end

	blueprint:DepositItem(itemName, 1)

	-- Update persisted data
	local blueprintData = getBlueprintData(player)
	if blueprintData then
		for _, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				bpData.depositedItems = blueprint.DepositedItems
				if blueprint.CompletedAt > 0 then
					bpData.completedAt = blueprint.CompletedAt
				end
				break
			end
		end
	end

	-- Notify client
	self.Client.BlueprintItemDeposited:Fire(player, blueprintId, itemName, blueprint.DepositedItems[itemName])
	self.BlueprintChanged:Fire(player, blueprintId)

	return true, 1
end

-- Called when a block is removed from inside a blueprint
function BlueprintService:OnBlockRemovedFromBlueprint(player, blueprintId, offset)
	local blueprints = playerBlueprints[player]
	if not blueprints then return false end

	local blueprint = blueprints[blueprintId]
	if not blueprint then return false end

	-- Remove the filled block
	local success = blueprint:RemoveFilledBlock(offset)

	if success then
		-- Update persisted data
		local blueprintData = getBlueprintData(player)
		if blueprintData then
			for _, bpData in ipairs(blueprintData.PlacedBlueprints) do
				if bpData.id == blueprintId then
					local offsetKey = string.format("%d,%d,%d", offset.X, offset.Y, offset.Z)
					bpData.filledBlocks[offsetKey] = nil
					bpData.completedAt = 0
					break
				end
			end
		end

		-- Notify client
		self.Client.BlueprintBlockRemoved:Fire(player, blueprintId, {
			x = offset.X,
			y = offset.Y,
			z = offset.Z,
		})
		self.BlueprintChanged:Fire(player, blueprintId)
	end

	return success
end

-- Remove a blueprint (used internally, doesn't return item)
function BlueprintService:RemoveBlueprint(player, blueprintId)
	local blueprints = playerBlueprints[player]
	if not blueprints then return false end

	local blueprint = blueprints[blueprintId]
	if not blueprint then return false end

	-- Destroy the model
	blueprint:DestroyModel()

	-- Remove from active blueprints
	blueprints[blueprintId] = nil

	-- Remove from persisted data
	local blueprintData = getBlueprintData(player)
	if blueprintData then
		for i, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				table.remove(blueprintData.PlacedBlueprints, i)
				break
			end
		end
	end

	-- Notify client
	self.Client.BlueprintRemoved:Fire(player, blueprintId)
	self.BlueprintChanged:Fire(player, blueprintId)

	return true
end

-- Remove an uncompleted blueprint with hammer - returns blueprint item and any placed blocks
function BlueprintService:RemoveUncompletedBlueprint(player, blueprintId)
	local blueprints = playerBlueprints[player]
	if not blueprints then return false, "No blueprints found" end

	local blueprint = blueprints[blueprintId]
	if not blueprint or not isOnActiveCanvas(player, blueprint) then return false, "Blueprint not found" end

	-- Can't remove completed blueprints this way (use hammer breaking for structures)
	if blueprint.CompletedAt > 0 or blueprint.IsStructureComplete then
		return false, "Blueprint is completed - use hammer to break the structure"
	end

	-- Return all filled blocks to inventory
	if blueprint.FilledBlocks and BuildingService then
		for offsetKey, blockData in pairs(blueprint.FilledBlocks) do
			if blockData.blockId then
				-- Remove the block and return it to inventory
				BuildingService:RemoveBlock(player, blockData.blockId)
			end
		end
	end

	-- Return the items put in the blueprint (definition.items), tossed in front of the player if full.
	-- Filled buckets are not returned: the player kept the empty bucket, the liquid is lost
	for itemName, quantity in pairs(blueprint.DepositedItems) do
		local itemConfig = ItemData.GetItem(itemName)
		if itemConfig and itemConfig.emptyBucket then
			continue
		end
		if quantity > 0 and not InventoryService:AddItem(player, itemName, quantity) then
			DroppedItemService:DropItem(player, itemName, quantity)
		end
	end

	-- Get the blueprint item name to return
	local blueprintItemName = blueprint.BlueprintType .. "Blueprint"

	-- Destroy the model
	blueprint:DestroyModel()

	-- Remove from active blueprints
	blueprints[blueprintId] = nil

	-- Remove from persisted data
	local blueprintData = getBlueprintData(player)
	if blueprintData then
		for i, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				table.remove(blueprintData.PlacedBlueprints, i)
				break
			end
		end
	end

	-- Return blueprint item to inventory
	InventoryService:AddItem(player, blueprintItemName, 1)

	-- Notify client
	self.Client.BlueprintRemoved:Fire(player, blueprintId)
	self.BlueprintChanged:Fire(player, blueprintId)

	print("[BlueprintService] Uncompleted blueprint removed, returned:", blueprintItemName)
	return true, blueprintItemName
end

-- Load all blueprints for a player (called on join)
function BlueprintService:LoadPlayerBlueprints(player)
	local blueprintData = getBlueprintData(player)
	if not blueprintData then return end

	local areaOrigin = getBuildingAreaOrigin(player)

	-- Initialize player blueprint table
	playerBlueprints[player] = {}

	for _, bpData in ipairs(blueprintData.PlacedBlueprints) do
		-- Every canvas is loaded: the hidden ones wait outside the zone (CanvasService)
		bpData.canvas = bpData.canvas or 1
		local parentZone = CanvasService:GetCanvasParent(player, bpData.canvas)

		-- Create blueprint instance
		local blueprint = createBlueprintInstance(bpData)
		playerBlueprints[player][bpData.id] = blueprint

		-- Check if already completed
		local isAlreadyCompleted = bpData.completedAt and bpData.completedAt > 0

		if isAlreadyCompleted then
			-- Create completed structure model directly
			blueprint:CreateCompletedModel(areaOrigin, parentZone)

			-- Register as breakable
			if BreakingService then
				local breakableId = blueprint:GetBreakableId()
				local dropItem = blueprint:GetDropItemName()

				BreakingService:RegisterBreakable(player, breakableId, {
					materialType = "Structure",
					dropItem = dropItem or "",
					dropAmount = 1,
					position = blueprint.CompletedModel and blueprint.CompletedModel.PrimaryPart and blueprint.CompletedModel.PrimaryPart.Position or areaOrigin + blueprint.RelativePosition,
					part = blueprint.CompletedModel,
					customBreakTime = 2.0,
					onBroken = function(breakingPlayer, brokenBreakableId)
						BlueprintService:OnStructureBroken(breakingPlayer, bpData.id)
					end,
				})
			end
		else
			-- Create ghost model
			blueprint:CreateModel(areaOrigin, parentZone)
		end

		-- Connect events for future completion
		blueprint.OnCompleted:Connect(function()
			self.Client.BlueprintCompleted:Fire(player, bpData.id)
			onBlueprintCompleted(player, blueprint)
		end)

		-- Notify client
		self.Client.BlueprintPlaced:Fire(player, bpData)
	end

	-- Resume any in-progress craft so the progress billboard appears immediately,
	-- without requiring the player to open the crafting UI first.
	local CraftingService = Knit.GetService("CraftingService")
	CraftingService:ResumePlayerCraft(player)

	-- A passive structure picked up in an older save still holding its loot gives it back
	Knit.GetService("PassiveBlueprintService"):EmptyPickedUpPassives(player)

	-- Which canvas the client shows, and the zone's canvas stand
	CanvasService:SyncPlayer(player)
end

-- Get all blueprints for a player (every canvas)
function BlueprintService:GetPlayerBlueprints(player)
	return playerBlueprints[player] or {}
end

-- The player's blueprints on one canvas (default: the one shown in their zone), by id.
-- Placement, overlaps and station tiers only look at one canvas
function BlueprintService:GetCanvasBlueprints(player, canvas)
	canvas = canvas or CanvasService:GetActiveCanvas(player)

	local blueprints = {}
	for blueprintId, blueprint in pairs(playerBlueprints[player] or {}) do
		if blueprint.Canvas == canvas then
			blueprints[blueprintId] = blueprint
		end
	end
	return blueprints
end

-- Get a specific blueprint
function BlueprintService:GetBlueprint(player, blueprintId)
	local blueprints = playerBlueprints[player]
	if not blueprints then return nil end
	return blueprints[blueprintId]
end

-- Called when a completed structure is broken (legacy - for BreakingService callback)
function BlueprintService:OnStructureBroken(player, blueprintId)
	print("[BlueprintService] Structure broken:", blueprintId)

	local blueprints = playerBlueprints[player]
	if not blueprints then return end

	local blueprint = blueprints[blueprintId]
	if not blueprint then return end

	-- The item is already given by BreakingService, just clean up

	-- Remove from active blueprints
	blueprints[blueprintId] = nil

	-- Remove from persisted data
	local blueprintData = getBlueprintData(player)
	if blueprintData then
		for i, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				table.remove(blueprintData.PlacedBlueprints, i)
				break
			end
		end
	end

	-- Notify client
	self.Client.BlueprintRemoved:Fire(player, blueprintId)
	self.BlueprintChanged:Fire(player, blueprintId)
end

-- Remove a completed structure with hammer - instant removal, returns structure item
function BlueprintService:RemoveCompletedStructure(player, blueprintId)
	print("[BlueprintService] RemoveCompletedStructure called:", blueprintId)

	local blueprints = playerBlueprints[player]
	if not blueprints then return false, "No blueprints found" end

	local blueprint = blueprints[blueprintId]
	if not blueprint or not isOnActiveCanvas(player, blueprint) then return false, "Blueprint not found" end

	-- Must be a completed structure
	if blueprint.CompletedAt == 0 and not blueprint.IsStructureComplete then
		return false, "Structure is not completed - use RemoveUncompletedBlueprint instead"
	end

	-- Get the drop item name
	local dropItemName = blueprint:GetDropItemName()
	if not dropItemName then
		dropItemName = "Completed" .. blueprint.BlueprintType
	end

	-- Unregister from BreakingService if it was registered
	if BreakingService then
		local breakableId = blueprint:GetBreakableId()
		BreakingService:UnregisterBreakable(player, breakableId)
	end

	-- Destroy the model
	blueprint:DestroyModel()

	-- Remove from active blueprints
	blueprints[blueprintId] = nil

	-- Remove from persisted data
	local blueprintData = getBlueprintData(player)
	if blueprintData then
		for i, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				table.remove(blueprintData.PlacedBlueprints, i)
				break
			end
		end
	end

	-- Give item to player
	InventoryService:AddItem(player, dropItemName, 1)

	-- Notify client
	self.Client.BlueprintRemoved:Fire(player, blueprintId)
	self.BlueprintChanged:Fire(player, blueprintId)

	print("[BlueprintService] Completed structure removed, gave item:", dropItemName)
	return true, dropItemName
end

-- Place a completed structure from inventory
-- rotation: 0/90/180/270 around the anchor (nil = 0)
function BlueprintService:PlaceStructure(player, position, structureItemName, rotation)
	print("[BlueprintService] PlaceStructure called:", player.Name, structureItemName, rotation)

	rotation = readRotation(rotation)
	if not rotation then
		return false, "Invalid rotation"
	end

	-- Get item config
	local itemConfig = ItemData.GetItem(structureItemName)
	if not itemConfig or not itemConfig.isStructure then
		warn("[BlueprintService] Not a valid structure item:", structureItemName)
		return false, "Invalid structure item"
	end

	local blueprintType = itemConfig.blueprintType
	if not blueprintType then
		warn("[BlueprintService] Structure has no blueprintType:", structureItemName)
		return false, "Invalid structure configuration"
	end

	-- Get blueprint definition for size/positioning
	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then
		warn("[BlueprintService] Unknown blueprint type:", blueprintType)
		return false, "Unknown structure type"
	end

	-- Get building area origin for this player
	local areaOrigin = getBuildingAreaOrigin(player)

	-- Get anchor block size for proper snapping
	local anchorBlockSize = getAnchorBlockSize(definition)

	-- Calculate position
	local worldPosition = Vector3.new(position.X or position.x, position.Y or position.y, position.Z or position.z)
	local snappedPosition = snapToGridForBlockSize(worldPosition, anchorBlockSize)
	local anchorRelative = snappedPosition - areaOrigin

	-- Validate placement
	if not areAllBlocksWithinBounds(anchorRelative, definition, rotation) then
		return false, "Outside building area"
	end

	if hasCollision(player, anchorRelative, definition, rotation) then
		return false, "Overlapping with existing structure"
	end

	local upgradeError = getUpgradePlacementError(player, anchorRelative, definition, rotation)
	if upgradeError then
		return false, upgradeError
	end

	local placedData = getBlueprintData(player)
	if placedData and countPlacedBlueprints(placedData, blueprintType) >= definition.maxQuantity then
		return false, "Maximum quantity reached"
	end

	-- Check if player has the item equipped
	local inventory = InventoryService:GetInventory(player)
	if not inventory or not inventory.EquippedSlot then
		warn("No item equipped")
		return false
	end

	local equippedItem = inventory.Hotbar[inventory.EquippedSlot]
	if not equippedItem or equippedItem.itemName ~= structureItemName then
		warn("Different item equipped")
		return false
	end

	-- Consume item from inventory
	local consumed = InventoryService:RemoveItem(player, equippedItem.id, 1)
	if not consumed then
		warn("Failed to consume item")
		return false
	end

	-- Get player data
	local blueprintData = getBlueprintData(player)
	if not blueprintData then
		-- Refund item
		InventoryService:AddItem(player, structureItemName, 1)
		return false, "Player data not found"
	end

	-- Create blueprint data (already completed)
	local blueprintId = generateBlueprintId(player)
	local newBlueprintData = {
		id = blueprintId,
		blueprintType = blueprintType,
		relativePosition = {
			x = anchorRelative.X,
			y = anchorRelative.Y,
			z = anchorRelative.Z,
		},
		rotation = rotation,
		ownerId = player.UserId,
		canvas = CanvasService:GetActiveCanvas(player),
		completedAt = os.time(), -- Already completed
		filledBlocks = {}, -- No individual blocks
	}

	-- Save to player data
	table.insert(blueprintData.PlacedBlueprints, newBlueprintData)

	-- Create blueprint instance
	local blueprint = createBlueprintInstance(newBlueprintData)
	blueprint.CompletedAt = os.time()

	-- Initialize player blueprint table if needed
	if not playerBlueprints[player] then
		playerBlueprints[player] = {}
	end
	playerBlueprints[player][blueprintId] = blueprint

	-- Create completed model directly
	local zoneData = ZoneService:GetPlayerZone(player)
	local parentZone = zoneData and zoneData.zone or nil
	local completedModel = blueprint:CreateCompletedModel(areaOrigin, parentZone)
	if not completedModel then
		-- Refund item
		InventoryService:AddItem(player, structureItemName, 1)
		-- Cleanup
		playerBlueprints[player][blueprintId] = nil
		for i, bpData in ipairs(blueprintData.PlacedBlueprints) do
			if bpData.id == blueprintId then
				table.remove(blueprintData.PlacedBlueprints, i)
				break
			end
		end
		return false, "Failed to create structure model"
	end

	-- Register as breakable
	if BreakingService then
		local breakableId = blueprint:GetBreakableId()
		local dropItem = blueprint:GetDropItemName()

		BreakingService:RegisterBreakable(player, breakableId, {
			materialType = "Structure",
			dropItem = dropItem or "",
			dropAmount = 1,
			position = completedModel.PrimaryPart and completedModel.PrimaryPart.Position or snappedPosition,
			part = completedModel,
			customBreakTime = 2.0,
			onBroken = function(breakingPlayer, brokenBreakableId)
				self:OnStructureBroken(breakingPlayer, blueprintId)
			end,
		})
	end

	-- Notify client
	self.Client.StructurePlaced:Fire(player, newBlueprintData)
	self.BlueprintChanged:Fire(player, blueprintId)
	notifyStationTier(player, blueprint)

	print("[BlueprintService] Structure placed:", blueprintId)
	return true, blueprintId
end

-- Tier of a crafting station: 1 + the upgrades touching it, in order (BlueprintFootprint.GetStationTier)
function BlueprintService:GetStationTier(player, blueprintId)
	local blueprints = playerBlueprints[player]
	local station = blueprints and blueprints[blueprintId]
	if not station then return 1 end
	return BlueprintFootprint.GetStationTier(station, self:GetCanvasBlueprints(player, station.Canvas))
end

-- Auto-fill the next available blueprint slot with the equipped block (mobile tap-to-fill).
-- Uses the progressive reveal order: anchor first, then adjacent supported slots.
function BlueprintService:AutoFillBlueprintSlot(player, blueprintId, itemName)
	local blueprints = playerBlueprints[player]
	if not blueprints then return false, "No blueprints" end

	local blueprint = blueprints[blueprintId]
	if not blueprint or not isOnActiveCanvas(player, blueprint) then return false, "Blueprint not found" end

	if blueprint.CompletedAt > 0 or blueprint.IsStructureComplete then
		return false, "Blueprint already completed"
	end

	local itemConfig = ItemData.GetItem(itemName)
	if not itemConfig or itemConfig.type ~= "Block" then
		return false, "Invalid block item"
	end

	local nextOffset = blueprint:GetNextAutoFillSlot(itemName)
	if not nextOffset then
		return false, "No available slot for this block type"
	end

	local areaOrigin = getBuildingAreaOrigin(player)
	local worldPosition = areaOrigin + blueprint.RelativePosition + blueprint:RotateOffset(nextOffset)

	local success, errorMsg = BuildingService:PlaceBlock(player, worldPosition, itemName)
	return success, errorMsg
end

--|| Client Functions ||--

-- Blueprint menu GET: give the blueprint item, only for a blueprint the player can build
function BlueprintService:GiveBlueprint(player, blueprintType)
	if type(blueprintType) ~= "string" then
		return false, "Invalid blueprint"
	end

	local definition = BlueprintDefinitions.Definitions[blueprintType]
	if not definition or not definition.blocks or #definition.blocks == 0 then
		return false, "Unknown blueprint"
	end

	if (definition.requiredRebirth or 0) > 0 then
		return false, "This blueprint is locked"
	end

	local itemName = blueprintType .. "Blueprint"
	local inventory = InventoryService:GetInventory(player)
	local blueprintData = getBlueprintData(player)
	if not ItemData.GetItem(itemName) or not inventory or not blueprintData then
		return false, "Unknown blueprint"
	end

	if hasInventoryItem(inventory, itemName) then
		return false, "You already have this blueprint"
	end

	if countPlacedBlueprints(blueprintData, blueprintType) >= definition.maxQuantity then
		return false, "You already have a " .. definition.displayName
	end

	if not InventoryService:AddBlueprintItem(player, blueprintType) then
		return false, "Inventory full"
	end
	return true
end

function BlueprintService.Client:GetBlueprintItem(player, blueprintType)
	return self.Server:GiveBlueprint(player, blueprintType)
end

function BlueprintService.Client:PlaceBlueprint(player, position, blueprintType, rotation)
	return self.Server:PlaceBlueprint(player, position, blueprintType, rotation)
end

function BlueprintService.Client:RemoveBlueprint(player, blueprintId)
	local blueprint = self.Server:GetBlueprint(player, blueprintId)
	if not blueprint or not isOnActiveCanvas(player, blueprint) then
		return false
	end
	return self.Server:RemoveBlueprint(player, blueprintId)
end

function BlueprintService.Client:RemoveUncompletedBlueprint(player, blueprintId)
	return self.Server:RemoveUncompletedBlueprint(player, blueprintId)
end

function BlueprintService.Client:RemoveCompletedStructure(player, blueprintId)
	return self.Server:RemoveCompletedStructure(player, blueprintId)
end

function BlueprintService.Client:PlaceStructure(player, position, structureItemName, rotation)
	return self.Server:PlaceStructure(player, position, structureItemName, rotation)
end

function BlueprintService.Client:AutoFillBlueprintSlot(player, blueprintId, itemName)
	return self.Server:AutoFillBlueprintSlot(player, blueprintId, itemName)
end

function BlueprintService.Client:DepositItem(player, blueprintId)
	return self.Server:DepositItem(player, blueprintId)
end

function BlueprintService.Client:GetPlayerBlueprints(player)
	local blueprints = self.Server:GetPlayerBlueprints(player)
	local serialized = {}

	for id, blueprint in pairs(blueprints) do
		serialized[id] = blueprint:Serialize()
	end

	return serialized
end

function BlueprintService.Client:GetBlueprintAtPosition(player, worldPosition)
	local blueprint, offset = self.Server:GetBlueprintAtPosition(player, worldPosition)
	if not blueprint then return nil, nil end

	return blueprint:Serialize(), {
		x = offset.X,
		y = offset.Y,
		z = offset.Z,
	}
end

function BlueprintService.Client:ValidateBlueprintPlacement(player, position, blueprintType, rotation)
	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then
		return false, "Unknown blueprint type"
	end

	rotation = readRotation(rotation)
	if not rotation then
		return false, "Invalid rotation"
	end

	local areaOrigin = getBuildingAreaOrigin(player)
	local anchorBlockSize = getAnchorBlockSize(definition)
	local worldPosition = Vector3.new(position.X or position.x, position.Y or position.y, position.Z or position.z)
	local snappedPosition = snapToGridForBlockSize(worldPosition, anchorBlockSize)
	local anchorRelative = snappedPosition - areaOrigin

	if not areAllBlocksWithinBounds(anchorRelative, definition, rotation) then
		return false, "Outside building area"
	end

	if hasCollision(player, anchorRelative, definition, rotation) then
		return false, "Overlapping with existing structure"
	end

	local upgradeError = getUpgradePlacementError(player, anchorRelative, definition, rotation)
	if upgradeError then
		return false, upgradeError
	end

	return true, nil
end

function BlueprintService.Client:GetSnappedPosition(player, position, blueprintType)
	local definition = BlueprintDefinitions.GetDefinition(blueprintType)
	if not definition then return nil end

	local anchorBlockSize = getAnchorBlockSize(definition)
	local worldPosition = Vector3.new(position.X or position.x, position.Y or position.y, position.Z or position.z)
	local snapped = snapToGridForBlockSize(worldPosition, anchorBlockSize)

	return {
		x = snapped.X,
		y = snapped.Y,
		z = snapped.Z,
	}
end

--|| KnitStart ||--

function BlueprintService:KnitStart()
	DataService = Knit.GetService("DataService")
	InventoryService = Knit.GetService("InventoryService")
	BuildingService = Knit.GetService("BuildingService")
	BreakingService = Knit.GetService("BreakingService")
	ZoneService = Knit.GetService("ZoneService")
	DroppedItemService = Knit.GetService("DroppedItemService")
	CanvasService = Knit.GetService("CanvasService")

	-- Load blueprints when players join
	local function onPlayerAdded(player)
		player.CharacterAdded:Connect(function()
			task.wait(1.5) -- Wait for data to load
			self:LoadPlayerBlueprints(player)
		end)

		-- Also load if character already exists
		if player.Character then
			task.wait(1.5)
			self:LoadPlayerBlueprints(player)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in pairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end

	-- Cleanup when players leave
	Players.PlayerRemoving:Connect(function(player)
		local blueprints = playerBlueprints[player]
		if blueprints then
			for _, blueprint in pairs(blueprints) do
				blueprint:DestroyModel()
			end
			playerBlueprints[player] = nil
		end
	end)
end

return BlueprintService
