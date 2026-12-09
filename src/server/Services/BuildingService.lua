-- Knit Packages
local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)
local Signal = require(game:GetService("ReplicatedStorage").Packages.Signal)

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- Data
local ItemData = require(ReplicatedStorage.Shared.Data.Items)

-- Services (to be initialized)
local DataService
local InventoryService
local BlueprintService
local ZoneService
local CanvasService

local BuildingService = Knit.CreateService({
	Name = "BuildingService",
	Client = {
		-- Signals for client updates
		BlockPlaced = Knit.CreateSignal(), -- (blockData)
		BlockRemoved = Knit.CreateSignal(), -- (blockId)
	},
})

-- Constants
local GRID_SIZE = 2 -- 2-stud grid
local BUILDING_AREA_SIZE = Vector3.new(64, 64, 64) -- BuildingArea dimensions

-- Types
type BlockData = {
	id: string,
	itemName: string,
	position: Vector3,
	size: Vector3,
}

--|| Private Functions ||--

-- Get building zone references for a specific player
local function getPlayerBuildingZone(player: Player)
	local zoneData = ZoneService:GetPlayerZone(player)
	if not zoneData then return nil, nil, nil end
	return zoneData.zone, zoneData.area, zoneData.grass
end

-- Snap position to grid based on block size
-- 4x4x4 blocks (half=2) snap to even positions: 2, 4, 6...
-- 2x2x2 blocks (half=1) snap to odd positions: 1, 3, 5...
local function snapToGridForBlockSize(position: Vector3, blockSize: Vector3): Vector3?
	if not position then
		warn("snapToGridForBlockSize: position is nil")
		return nil
	end

	-- Handle serialized Vector3 from network (table with X, Y, Z fields)
	local x, y, z
	if typeof(position) == "table" then
		x, y, z = position.X, position.Y, position.Z
	elseif typeof(position) == "Vector3" then
		x, y, z = position.X, position.Y, position.Z
	else
		warn("snapToGridForBlockSize: invalid position type:", typeof(position))
		return nil
	end

	if not x or not y or not z then
		warn("snapToGridForBlockSize: position has nil components")
		return nil
	end

	local halfSize = blockSize / 2

	-- Snap each axis based on whether block half-size is a multiple of GRID_SIZE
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
		snapAxis(x, halfSize.X),
		snapAxis(y, halfSize.Y),
		snapAxis(z, halfSize.Z)
	)
end

-- Legacy snap function (for backwards compatibility)
local function snapToGrid(position: Vector3): Vector3?
	return snapToGridForBlockSize(position, Vector3.new(4, 4, 4))
end

-- Convert world position to grid coordinates
local function worldToGrid(position: Vector3): Vector3
	return position / GRID_SIZE
end

-- Convert grid coordinates to world position
local function gridToWorld(gridPos: Vector3): Vector3
	return gridPos * GRID_SIZE
end

-- Get player's building data
local function getBuildingData(player: Player)
	local playerData = DataService:GetData(player)
	if not playerData then return nil end
	return playerData.Building
end

-- Canvas of a placed block (saves from before canvases are on canvas 1)
local function getBlockCanvas(block): number
	return block.canvas or 1
end

-- The player's placed blocks on the canvas shown in their zone: placement only checks these
local function getActiveCanvasBlocks(player: Player)
	local buildingData = getBuildingData(player)
	if not buildingData then return {} end

	local activeCanvas = CanvasService:GetActiveCanvas(player)
	local blocks = {}
	for _, block in ipairs(buildingData.PlacedBlocks) do
		if getBlockCanvas(block) == activeCanvas then
			table.insert(blocks, block)
		end
	end
	return blocks
end

-- Generate unique block ID
local function generateBlockId(player: Player): string
	local playerData = DataService:GetData(player)
	if not playerData then return tostring(tick()) end

	local id = string.format("%s_block_%d", player.UserId, playerData.Building.NextBlockId)
	playerData.Building.NextBlockId = playerData.Building.NextBlockId + 1

	return id
end

-- Check if position is within building area bounds
-- BuildingArea origin is at floor level (0,0,0)
-- Bounds: X/Z from -32 to +32, Y from 0 to 64
local function isWithinBounds(player: Player, position: Vector3, blockSize: Vector3): boolean
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("BuildingArea not found for bounds check")
		return false
	end

	-- Get BuildingArea origin position (floor level)
	-- BuildingArea Part.Position.Y - 32 = floor level (Y=0)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	-- Calculate relative position
	local relativePos = position - areaOrigin
	local halfBlockSize = blockSize / 2
	-- Block edges in relative space
	local blockMin = relativePos - halfBlockSize
	local blockMax = relativePos + halfBlockSize

	-- BuildingArea bounds (relative to origin at floor)
	-- X/Z: -32 to +32, Y: 0 to 64
	print(blockMin, blockMax)
	print( blockMin.X >= -32 and blockMax.X <= 32,
	       blockMin.Y >= 0 and blockMax.Y <= 64,
	       blockMin.Z >= -32 and blockMax.Z <= 32)
	return blockMin.X >= -32 and blockMax.X <= 32 and
	       blockMin.Y >= 0 and blockMax.Y <= 64 and
	       blockMin.Z >= -32 and blockMax.Z <= 32
end

-- Check if position overlaps with existing blocks
local function hasCollision(player: Player, position: Vector3, blockSize: Vector3): boolean
	-- Get BuildingArea to convert relative → world position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("BuildingArea not found for collision check")
		return false
	end

	-- Get BuildingArea origin position (floor level)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	local halfSize = blockSize / 2

	for _, block in ipairs(getActiveCanvasBlocks(player)) do
		-- Handle both old (position) and new (relativePosition) data formats
		local existingPos
		if block.relativePosition then
			-- New format: convert relative → world
			local relativePos = Vector3.new(
				block.relativePosition.x,
				block.relativePosition.y,
				block.relativePosition.z
			)
			existingPos = areaOrigin + relativePos
		elseif block.position then
			-- Old format: use absolute position (backwards compatibility)
			existingPos = Vector3.new(block.position.x, block.position.y, block.position.z)
		else
			warn("Block has neither position nor relativePosition!")
			continue
		end

		local existingSize = Vector3.new(block.size.x, block.size.y, block.size.z)
		local existingHalfSize = existingSize / 2

		-- AABB collision detection
		if math.abs(position.X - existingPos.X) < (halfSize.X + existingHalfSize.X) and
		   math.abs(position.Y - existingPos.Y) < (halfSize.Y + existingHalfSize.Y) and
		   math.abs(position.Z - existingPos.Z) < (halfSize.Z + existingHalfSize.Z) then
			return true
		end
	end

	return false
end

-- Check if a block is on the ground level
local function isOnGround(player: Player, position: Vector3, blockSize: Vector3): boolean
	local _, _, grass = getPlayerBuildingZone(player)
	if not grass then return false end

	local grassTop = grass.Position.Y + (grass.Size.Y / 2)
	local blockBottom = position.Y - (blockSize.Y / 2)

	-- Block is on ground if its bottom aligns with grass top (within small tolerance)
	-- Use a small tolerance (0.1) instead of GRID_SIZE for precise ground detection
	return math.abs(blockBottom - grassTop) < 0.5
end

-- Get blocks at a specific grid position (checking for support)
local function getBlocksAt(player: Player, gridX: number, gridY: number, gridZ: number): {BlockData}
	-- Get BuildingArea to convert relative → world position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("BuildingArea not found for getBlocksAt")
		return {}
	end

	-- Get BuildingArea origin position (floor level)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	local blocks = {}

	for _, block in ipairs(getActiveCanvasBlocks(player)) do
		-- Handle both old (position) and new (relativePosition) data formats
		local blockWorldPos
		if block.relativePosition then
			-- New format: convert relative → world
			local relativePos = Vector3.new(
				block.relativePosition.x,
				block.relativePosition.y,
				block.relativePosition.z
			)
			blockWorldPos = areaOrigin + relativePos
		elseif block.position then
			-- Old format: use absolute position (backwards compatibility)
			blockWorldPos = Vector3.new(block.position.x, block.position.y, block.position.z)
		else
			warn("Block has neither position nor relativePosition!")
			continue
		end

		local blockGridPos = worldToGrid(blockWorldPos)
		local blockGridSize = worldToGrid(Vector3.new(block.size.x, block.size.y, block.size.z))

		-- Calculate grid bounds of this block
		local minX = blockGridPos.X - blockGridSize.X / 2
		local maxX = blockGridPos.X + blockGridSize.X / 2
		local minY = blockGridPos.Y - blockGridSize.Y / 2
		local maxY = blockGridPos.Y + blockGridSize.Y / 2
		local minZ = blockGridPos.Z - blockGridSize.Z / 2
		local maxZ = blockGridPos.Z + blockGridSize.Z / 2

		-- Check if target grid position is within this block
		if gridX >= minX and gridX < maxX and
		   gridY >= minY and gridY < maxY and
		   gridZ >= minZ and gridZ < maxZ then
			table.insert(blocks, block)
		end
	end

	return blocks
end

-- Check if a block has proper support underneath
local function hasProperSupport(player: Player, position: Vector3, blockSize: Vector3): boolean
	-- Check if on ground first
	if isOnGround(player, position, blockSize) then
		return true
	end

	local buildingData = getBuildingData(player)
	if not buildingData then return false end

	-- Convert to grid coordinates
	local gridPos = worldToGrid(position)
	local gridSize = worldToGrid(blockSize)

	-- Calculate required grid cells underneath
	-- A 4x4x4 block is 2x2x2 in grid space, needs 2x2 cells filled below
	-- A 2x2x2 block is 1x1x1 in grid space, needs 1x1 cell filled below
	local gridWidth = gridSize.X -- How many grid cells wide
	local gridDepth = gridSize.Z -- How many grid cells deep

	-- Check each grid cell underneath the block
	local requiredCells = {}
	local startX = gridPos.X - gridWidth / 2
	local startZ = gridPos.Z - gridDepth / 2
	local checkY = gridPos.Y - gridSize.Y / 2 - 0.5 -- Just below the block

	-- Generate all required grid positions underneath
	for x = 0, gridWidth - 1 do
		for z = 0, gridDepth - 1 do
			table.insert(requiredCells, {
				x = startX + x + 0.5,
				z = startZ + z + 0.5,
			})
		end
	end

	-- Check if all required cells have support
	for _, cell in ipairs(requiredCells) do
		local blocksBelow = getBlocksAt(player, cell.x, checkY, cell.z)
		if #blocksBelow == 0 then
			return false -- Missing support in this cell
		end
	end

	return true -- All cells have support
end

-- Check if a block has at least one adjacent neighbor (including above/below)
-- Uses AABB edge touching detection to work with mixed block sizes
local function hasAdjacentBlock(player: Player, position: Vector3, blockSize: Vector3): boolean
	-- Get BuildingArea to convert relative → world position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then return false end

	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	local halfSize = blockSize / 2
	local newBlockMin = position - halfSize
	local newBlockMax = position + halfSize

	-- Small tolerance for edge touching detection
	local TOUCH_TOLERANCE = 0.1

	for _, block in ipairs(getActiveCanvasBlocks(player)) do
		local existingPos
		if block.relativePosition then
			local relativePos = Vector3.new(
				block.relativePosition.x,
				block.relativePosition.y,
				block.relativePosition.z
			)
			existingPos = areaOrigin + relativePos
		elseif block.position then
			existingPos = Vector3.new(block.position.x, block.position.y, block.position.z)
		else
			continue
		end

		local existingSize = Vector3.new(block.size.x, block.size.y, block.size.z)
		local existingHalfSize = existingSize / 2
		local existingMin = existingPos - existingHalfSize
		local existingMax = existingPos + existingHalfSize

		-- Check if blocks are touching (edges are within tolerance)
		-- Two blocks are adjacent if they share a face (one axis edges touch, other two axes overlap)

		-- Check X-axis adjacency (left/right touching)
		local xTouching = math.abs(newBlockMax.X - existingMin.X) < TOUCH_TOLERANCE or
		                  math.abs(newBlockMin.X - existingMax.X) < TOUCH_TOLERANCE
		local yOverlap = newBlockMin.Y < existingMax.Y and newBlockMax.Y > existingMin.Y
		local zOverlap = newBlockMin.Z < existingMax.Z and newBlockMax.Z > existingMin.Z

		if xTouching and yOverlap and zOverlap then
			return true
		end

		-- Check Y-axis adjacency (top/bottom touching)
		local yTouching = math.abs(newBlockMax.Y - existingMin.Y) < TOUCH_TOLERANCE or
		                  math.abs(newBlockMin.Y - existingMax.Y) < TOUCH_TOLERANCE
		local xOverlap = newBlockMin.X < existingMax.X and newBlockMax.X > existingMin.X

		if yTouching and xOverlap and zOverlap then
			return true
		end

		-- Check Z-axis adjacency (front/back touching)
		local zTouching = math.abs(newBlockMax.Z - existingMin.Z) < TOUCH_TOLERANCE or
		                  math.abs(newBlockMin.Z - existingMax.Z) < TOUCH_TOLERANCE

		if zTouching and xOverlap and yOverlap then
			return true
		end
	end

	return false
end

-- Check if there's at least one block in the structure with ground support (flood fill check)
local function hasGroundConnection(player: Player, position: Vector3, blockSize: Vector3): boolean
	-- If this block is on ground, structure is valid
	if isOnGround(player, position, blockSize) then
		return true
	end

	local buildingData = getBuildingData(player)
	if not buildingData then return false end

	-- Get BuildingArea to convert relative → world position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("BuildingArea not found for hasGroundConnection")
		return false
	end

	-- Get BuildingArea origin position (floor level)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	-- Flood fill to find if any connected block reaches ground
	-- Start from adjacent positions of the new block (since the new block isn't placed yet)
	local visited = {}
	local gridPos = worldToGrid(position)
	local gridSize = worldToGrid(blockSize)

	-- Initialize queue with all 6 adjacent positions (the new block connects to these)
	local queue = {
		gridPos + Vector3.new(-gridSize.X, 0, 0), -- Left
		gridPos + Vector3.new(gridSize.X, 0, 0),  -- Right
		gridPos + Vector3.new(0, 0, -gridSize.Z), -- Back
		gridPos + Vector3.new(0, 0, gridSize.Z),  -- Forward
		gridPos + Vector3.new(0, gridSize.Y, 0),  -- Up
		gridPos + Vector3.new(0, -gridSize.Y, 0), -- Down
	}

	while #queue > 0 do
		local current = table.remove(queue, 1)
		local key = string.format("%.2f_%.2f_%.2f", current.X, current.Y, current.Z)

		if visited[key] then
			continue
		end
		visited[key] = true

		-- Check if this position has a block
		local blocks = getBlocksAt(player, current.X, current.Y, current.Z)
		for _, block in ipairs(blocks) do
			-- Handle both old (position) and new (relativePosition) data formats
			local blockPos
			if block.relativePosition then
				-- New format: convert relative → world
				local relativePos = Vector3.new(
					block.relativePosition.x,
					block.relativePosition.y,
					block.relativePosition.z
				)
				blockPos = areaOrigin + relativePos
			elseif block.position then
				-- Old format: use absolute position (backwards compatibility)
				blockPos = Vector3.new(block.position.x, block.position.y, block.position.z)
			else
				warn("Block has neither position nor relativePosition!")
				continue
			end

			local blockSize = Vector3.new(block.size.x, block.size.y, block.size.z)

			-- If this block is on ground, we found a connection
			if isOnGround(player, blockPos, blockSize) then
				return true
			end

			-- Add adjacent blocks to queue
			local blockGridSize = worldToGrid(blockSize)
			local directions = {
				Vector3.new(-blockGridSize.X, 0, 0),
				Vector3.new(blockGridSize.X, 0, 0),
				Vector3.new(0, 0, -blockGridSize.Z),
				Vector3.new(0, 0, blockGridSize.Z),
				Vector3.new(0, blockGridSize.Y, 0), -- Up
				Vector3.new(0, -blockGridSize.Y, 0), -- Down
			}

			for _, dir in ipairs(directions) do
				table.insert(queue, current + dir)
			end
		end
	end

	return false
end

--|| Public Functions ||--

-- Tell the blueprint a removed block was filling (if any) that its slot is empty again
local function notifyBlueprintOfRemoval(player: Player, blockData)
	if not BlueprintService or not blockData.relativePosition then return end

	local _, area, _ = getPlayerBuildingZone(player)
	if not area then return end

	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)
	local blockWorldPos = areaOrigin + Vector3.new(
		blockData.relativePosition.x,
		blockData.relativePosition.y,
		blockData.relativePosition.z
	)

	local blueprint, offset = BlueprintService:GetBlueprintAtPosition(player, blockWorldPos)
	if blueprint then
		BlueprintService:OnBlockRemovedFromBlueprint(player, blueprint.Id, offset)
	end
end

-- Validate block placement
function BuildingService:CanPlaceBlock(player: Player, position: Vector3, itemName: string): (boolean, string?)
	-- Get item config
	local itemConfig = ItemData.GetItem(itemName)
	if not itemConfig or itemConfig.type ~= "Block" then
		return false, "Invalid block item"
	end

	if not itemConfig.blockSize then
		return false, "Item is not a building block"
	end

	local blockSize = itemConfig.blockSize

	-- Snap position to grid based on block size
	local snappedPos = snapToGridForBlockSize(position, blockSize)
	if not snappedPos then
		return false, "Invalid position"
	end

	-- Check bounds
	if not isWithinBounds(player, snappedPos, blockSize) then
		return false, "Outside building area"
	end

	-- Check collision with existing placed blocks
	if hasCollision(player, snappedPos, blockSize) then
		return false, "Overlapping with existing block"
	end

	-- Check collision with blueprint slots
	-- A block is allowed if it lands exactly on one of the blueprint's slots.
	-- If it overlaps slots without matching any, it's rejected.
	if BlueprintService then
		local _, area, _ = getPlayerBuildingZone(player)
		if area then
			local areaPosition = area.Position
			local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)
			local halfSize = blockSize / 2

			local playerBlueprints = BlueprintService:GetCanvasBlueprints(player)
			for _, blueprint in pairs(playerBlueprints) do
				if blueprint.Definition and blueprint.Definition.blocks then
					local matchesAnySlot = false
					local overlapsAnySlot = false

					for _, blockReq in ipairs(blueprint.Definition.blocks) do
						local slotBlockConfig = ItemData.GetItem(blockReq.blockType)
						local slotBlockSize = slotBlockConfig and slotBlockConfig.blockSize or Vector3.new(4, 4, 4)
						local slotHalfSize = slotBlockSize / 2

						local slotWorldPos = areaOrigin + blueprint.RelativePosition + blueprint:RotateOffset(blockReq.offset)

						-- AABB collision between new block and this slot
						if math.abs(snappedPos.X - slotWorldPos.X) < (halfSize.X + slotHalfSize.X) and
						   math.abs(snappedPos.Y - slotWorldPos.Y) < (halfSize.Y + slotHalfSize.Y) and
						   math.abs(snappedPos.Z - slotWorldPos.Z) < (halfSize.Z + slotHalfSize.Z) then
							overlapsAnySlot = true

							-- Check if this is an exact positional match for this slot
							if (snappedPos - slotWorldPos).Magnitude < 0.5 then
								matchesAnySlot = true
								break
							end
						end
					end

					-- Block overlaps blueprint slots but doesn't match any slot position
					if overlapsAnySlot and not matchesAnySlot then
						return false, "Block would overlap with blueprint slot"
					end
				end
			end
		end
	end

	-- Check support
	if not hasProperSupport(player, snappedPos, blockSize) then
		-- If no support underneath, check if adjacent to another block
		if not hasAdjacentBlock(player, snappedPos, blockSize) then
			return false, "No support or adjacent block"
		end

		-- If adjacent, check if structure has ground connection
		if not hasGroundConnection(player, snappedPos, blockSize) then
			return false, "Structure must connect to ground"
		end
	end

	return true, nil
end

-- Place a block
function BuildingService:PlaceBlock(player: Player, position: Vector3, itemName: string): (boolean, string?)
	print("[BuildingService] PlaceBlock called for", player.Name, "at position:", position, "item:", itemName)

	-- Validate placement
	local canPlace, errorMsg = self:CanPlaceBlock(player, position, itemName)
	if not canPlace then
		warn("[BuildingService] Cannot place block:", errorMsg)
		return false, errorMsg
	end

	print("[BuildingService] Validation passed")

	-- Get item config
	local itemConfig = ItemData.GetItem(itemName)
	local blockSize = itemConfig.blockSize
	local snappedPos = snapToGridForBlockSize(position, blockSize)

	if not snappedPos then
		warn("[BuildingService] Invalid position for block placement")
		return false, "Invalid position"
	end

	print("[BuildingService] Snapped position:", snappedPos, "for block size:", blockSize)

	-- Check if player has the item equipped
	local inventory = InventoryService:GetInventory(player)
	if not inventory or not inventory.EquippedSlot then
		warn("No item equipped")
		return false, "No item equipped"
	end

	local equippedItem = inventory.Hotbar[inventory.EquippedSlot]
	-- A filled bucket pours its liquid block (Water, Lava) instead of holding the block item
	local equippedConfig = equippedItem and ItemData.GetItem(equippedItem.itemName)
	local pouredFromBucket = equippedConfig ~= nil and equippedConfig.liquidBlock == itemName
	if not equippedItem or (equippedItem.itemName ~= itemName and not pouredFromBucket) then
		warn("Different item equipped")
		return false, "Different item equipped"
	end

	-- Consume item from inventory (a bucket is emptied instead)
	local consumed
	if pouredFromBucket then
		consumed = InventoryService:ReplaceEquippedItem(player, equippedConfig.emptyBucket)
	else
		consumed = InventoryService:RemoveItem(player, equippedItem.id, 1)
	end
	if not consumed then
		warn("Failed to consume item")
		return false, "Failed to consume item"
	end

	local function refund()
		if pouredFromBucket then
			InventoryService:ReplaceEquippedItem(player, equippedConfig.name)
		else
			InventoryService:AddItem(player, itemName, 1)
		end
	end

	-- Create block in world
	local blockModel = self:CreateBlockInWorld(player, itemName, snappedPos, blockSize)
	if not blockModel then
		-- Refund item if block creation failed
		refund()
		return false, "Failed to create block"
	end

	-- Save to player data
	local buildingData = getBuildingData(player)
	if not buildingData then return false, "Building data not found" end

	-- Initialize BuildingAreaId if not set
	if not buildingData.BuildingAreaId then
		local zoneData = ZoneService:GetPlayerZone(player)
		buildingData.BuildingAreaId = zoneData and zoneData.zoneName or tostring(player.UserId)
	end

	-- Get BuildingArea to convert world → relative position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("[BuildingService] BuildingArea not found for saving block")
		refund()
		return false, "Building area not found"
	end

	-- Convert world position to relative position
	-- BuildingArea Part.Position.Y - 32 = floor level (Y=0)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)
	local relativePos = snappedPos - areaOrigin

	local blockId = generateBlockId(player)
	local blockData = {
		id = blockId,
		itemName = itemName,
		relativePosition = {x = relativePos.X, y = relativePos.Y, z = relativePos.Z},
		size = {x = blockSize.X, y = blockSize.Y, z = blockSize.Z},
		buildingAreaId = buildingData.BuildingAreaId,
		canvas = CanvasService:GetActiveCanvas(player),
	}

	print("[BuildingService] Saving block - World pos:", snappedPos, "Relative pos:", relativePos)

	table.insert(buildingData.PlacedBlocks, blockData)

	-- Store block ID in model for reference
	local idValue = Instance.new("StringValue")
	idValue.Name = "BlockId"
	idValue.Value = blockId
	idValue.Parent = blockModel

	-- Store player ID in model
	local playerIdValue = Instance.new("IntValue")
	playerIdValue.Name = "PlayerId"
	playerIdValue.Value = player.UserId
	playerIdValue.Parent = blockModel

	-- Notify client
	self.Client.BlockPlaced:Fire(player, blockData)

	-- Check if block was placed inside a blueprint
	if BlueprintService then
		local blueprint, offset = BlueprintService:GetBlueprintAtPosition(player, snappedPos)
		if blueprint then
			print("[BuildingService] Block inside blueprint:", blueprint.Id, "offset:", offset)
			-- Notify blueprint system (validates correct/wrong block, tracks progress)
			BlueprintService:OnBlockPlacedInBlueprint(player, blueprint.Id, offset, itemName, blockId)
		else
			print("[BuildingService] Block NOT inside any blueprint. World pos:", snappedPos)
		end
	end

	return true, nil
end

-- Remove a placed block silently (no item returned - used when blocks become part of a structure)
function BuildingService:RemoveBlockSilent(player: Player, blockId: string): boolean
	local buildingData = getBuildingData(player)
	if not buildingData then return false end

	-- Find the block in PlacedBlocks
	local blockIndex = nil
	local blockData = nil
	for index, block in ipairs(buildingData.PlacedBlocks) do
		if block.id == blockId then
			blockIndex = index
			blockData = block
			break
		end
	end

	if not blockIndex or not blockData then
		return false
	end

	-- Find and destroy the block in the world
	local zone, _, _ = getPlayerBuildingZone(player)
	if zone then
		for _, child in ipairs(zone:GetChildren()) do
			local childBlockId = child:FindFirstChild("BlockId")
			if childBlockId and childBlockId.Value == blockId then
				child:Destroy()
				break
			end
		end
	end

	-- Remove from PlacedBlocks data (no item refund)
	table.remove(buildingData.PlacedBlocks, blockIndex)

	-- Notify client
	self.Client.BlockRemoved:Fire(player, blockId)

	return true
end

-- Remove a placed block
function BuildingService:RemoveBlock(player: Player, blockId: string): (boolean, string?)
	print("[BuildingService] RemoveBlock called for", player.Name, "blockId:", blockId)

	-- Get building data
	local buildingData = getBuildingData(player)
	if not buildingData then
		warn("[BuildingService] No building data found")
		return false, nil
	end

	-- Find the block in PlacedBlocks
	local blockIndex = nil
	local blockData = nil
	for index, block in ipairs(buildingData.PlacedBlocks) do
		if block.id == blockId then
			blockIndex = index
			blockData = block
			break
		end
	end

	if not blockIndex or not blockData then
		warn("[BuildingService] Block not found in data:", blockId)
		return false, nil
	end

	print("[BuildingService] Block found in data:", blockData.itemName)

	-- Only blocks of the canvas shown in the zone
	if getBlockCanvas(blockData) ~= CanvasService:GetActiveCanvas(player) then
		return false, nil
	end

	-- Liquids only go back into a bucket (TakeLiquid)
	local blockConfig = ItemData.GetItem(blockData.itemName)
	if blockConfig and blockConfig.isLiquid then
		return false, "Use an Iron Bucket to take it"
	end

	-- Find the block in the world
	local zone, _, _ = getPlayerBuildingZone(player)
	if not zone then
		warn("[BuildingService] BuildingZone not found")
		return false, nil
	end

	local blockModel = nil
	for _, child in ipairs(zone:GetChildren()) do
		local childBlockId = child:FindFirstChild("BlockId")
		if childBlockId and childBlockId.Value == blockId then
			blockModel = child
			break
		end
	end

	if not blockModel then
		warn("[BuildingService] Block model not found in world:", blockId)
		-- Still remove from data even if model not found
	else
		-- Destroy the model
		blockModel:Destroy()
		print("[BuildingService] Block model destroyed")
	end

	-- Get item name before removing from data
	local itemName = blockData.itemName

	-- Check if block was inside a blueprint before removing
	notifyBlueprintOfRemoval(player, blockData)

	-- Remove from PlacedBlocks data
	table.remove(buildingData.PlacedBlocks, blockIndex)
	print("[BuildingService] Block removed from data")

	-- Add item back to player's inventory
	InventoryService:AddItem(player, itemName, 1)
	print("[BuildingService] Item added back to inventory:", itemName)

	-- Notify client
	self.Client.BlockRemoved:Fire(player, blockId)

	return true, itemName
end

-- A placed liquid block of this player (BucketService): its liquid and world position
function BuildingService:GetPlacedLiquid(player: Player, blockId: string): (string?, Vector3?)
	local buildingData = getBuildingData(player)
	local _, area, _ = getPlayerBuildingZone(player)
	if not buildingData or not area then return nil, nil end

	for _, block in ipairs(buildingData.PlacedBlocks) do
		if block.id == blockId then
			local blockConfig = ItemData.GetItem(block.itemName)
			if not blockConfig or not blockConfig.isLiquid or not block.relativePosition
				or getBlockCanvas(block) ~= CanvasService:GetActiveCanvas(player)
			then
				return nil, nil
			end
			local areaOrigin = Vector3.new(area.Position.X, area.Position.Y - 32, area.Position.Z)
			local relativePos = Vector3.new(block.relativePosition.x, block.relativePosition.y, block.relativePosition.z)
			return block.itemName, areaOrigin + relativePos
		end
	end

	return nil, nil
end

-- Takes a placed liquid block back out of the world (scooped with a bucket, no item given here)
function BuildingService:RemovePlacedLiquid(player: Player, blockId: string): boolean
	local buildingData = getBuildingData(player)
	if not buildingData or not self:GetPlacedLiquid(player, blockId) then return false end

	for _, block in ipairs(buildingData.PlacedBlocks) do
		if block.id == blockId then
			notifyBlueprintOfRemoval(player, block)
			break
		end
	end

	return self:RemoveBlockSilent(player, blockId)
end

-- Create a block in the world
-- parent: where the model goes (default: the player's BuildingZone; LoadPlacedBlocks passes the
-- hidden folder of a canvas that is not shown, see CanvasService)
function BuildingService:CreateBlockInWorld(player: Player, itemName: string, position: Vector3, size: Vector3, parent: Instance?): Model?
	local itemConfig = ItemData.GetItem(itemName)
	if not itemConfig or not itemConfig.buildingPartPath then
		warn("Invalid building part path for:", itemName)
		return nil
	end

	-- Parse building part path
	local pathParts = string.split(itemConfig.buildingPartPath, ".")
	local current = ReplicatedStorage

	local startIndex = 1
	if pathParts[1] == "ReplicatedStorage" then
		startIndex = 2
	end

	for i = startIndex, #pathParts do
		current = current:FindFirstChild(pathParts[i])
		if not current then
			warn("Building part not found at path:", itemConfig.buildingPartPath)
			return nil
		end
	end

	if not current:IsA("Model") and not current:IsA("BasePart") then
		warn("Building part is not a Model or Part:", itemConfig.buildingPartPath)
		return nil
	end

	-- Clone the building part
	local blockModel = current:Clone()
	blockModel.Name = itemName .. "_Block"

	-- Set position and size
	if blockModel:IsA("Model") and blockModel.PrimaryPart then
		blockModel:SetPrimaryPartCFrame(CFrame.new(position))
		-- Scale model to match size if needed
	elseif blockModel:IsA("BasePart") then
		blockModel.Position = position
		blockModel.Size = size
		blockModel.Anchored = true
		blockModel.CanCollide = true
	end

	-- Parent to player's BuildingZone
	local zone, _, _ = getPlayerBuildingZone(player)
	if parent then
		blockModel.Parent = parent
	elseif zone then
		blockModel.Parent = zone
	else
		blockModel.Parent = Workspace
	end

	return blockModel
end

-- Load all placed blocks for a player
function BuildingService:LoadPlacedBlocks(player: Player)
	local buildingData = getBuildingData(player)
	if not buildingData then return end

	-- Get BuildingArea to convert relative → world position
	local _, area, _ = getPlayerBuildingZone(player)
	if not area then
		warn("[BuildingService] BuildingArea not found for loading blocks")
		return
	end

	-- Get BuildingArea origin position (floor level)
	-- BuildingArea Part.Position.Y - 32 = floor level (Y=0)
	local areaPosition = area.Position
	local areaOrigin = Vector3.new(areaPosition.X, areaPosition.Y - 32, areaPosition.Z)

	for _, blockData in ipairs(buildingData.PlacedBlocks) do
		-- Handle both old (absolute position) and new (relative position) data formats
		local worldPosition
		if blockData.relativePosition then
			-- New format: convert relative → world
			local relativePos = Vector3.new(
				blockData.relativePosition.x,
				blockData.relativePosition.y,
				blockData.relativePosition.z
			)
			worldPosition = areaOrigin + relativePos
			print("[BuildingService] Loading block - Relative:", relativePos, "World:", worldPosition)
		else
			-- Old format: use absolute position (backwards compatibility)
			worldPosition = Vector3.new(blockData.position.x, blockData.position.y, blockData.position.z)
			warn("[BuildingService] Loading old format block with absolute position")
		end

		local size = Vector3.new(blockData.size.x, blockData.size.y, blockData.size.z)

		-- Every canvas is loaded: the hidden ones wait outside the zone (CanvasService)
		blockData.canvas = getBlockCanvas(blockData)
		local parent = CanvasService:GetCanvasParent(player, blockData.canvas)

		local blockModel = self:CreateBlockInWorld(player, blockData.itemName, worldPosition, size, parent)
		if blockModel then
			-- Store block ID in model
			local idValue = Instance.new("StringValue")
			idValue.Name = "BlockId"
			idValue.Value = blockData.id
			idValue.Parent = blockModel

			-- Store player ID in model
			local playerIdValue = Instance.new("IntValue")
			playerIdValue.Name = "PlayerId"
			playerIdValue.Value = player.UserId
			playerIdValue.Parent = blockModel
		end
	end
end

-- Get snapped position for preview (now requires itemName for proper grid alignment)
function BuildingService.Client:GetSnappedPosition(player: Player, position: Vector3, itemName: string?)
	-- Get block size for proper snapping
	local blockSize = Vector3.new(4, 4, 4) -- Default to 4x4x4
	if itemName then
		local itemConfig = ItemData.GetItem(itemName)
		if itemConfig and itemConfig.blockSize then
			blockSize = itemConfig.blockSize
		end
	end

	local snapped = snapToGridForBlockSize(position, blockSize)
	if not snapped then
		return nil
	end

	-- Return as a plain table to avoid serialization issues
	return {
		x = snapped.X,
		y = snapped.Y,
		z = snapped.Z,
	}
end

-- Validate placement for client preview
function BuildingService.Client:ValidatePlacement(player: Player, position: Vector3, itemName: string): (boolean, string?)
	return self.Server:CanPlaceBlock(player, position, itemName)
end

-- Place block (client call)
function BuildingService.Client:PlaceBlock(player: Player, position: Vector3, itemName: string): boolean
	return self.Server:PlaceBlock(player, position, itemName)
end

-- Remove block (client call)
function BuildingService.Client:RemoveBlock(player: Player, blockId: string): (boolean, string?)
	return self.Server:RemoveBlock(player, blockId)
end

-- Get building area info for client
function BuildingService.Client:GetBuildingAreaInfo(player: Player)
	local zone, area, grass = getPlayerBuildingZone(player)
	if not area or not grass then
		return nil
	end

	return {
		position = area.Position,
		size = area.Size,
		grassY = grass.Position.Y + (grass.Size.Y / 2),
	}
end

-- KNIT START
function BuildingService:KnitStart()
	DataService = Knit.GetService("DataService")
	InventoryService = Knit.GetService("InventoryService")
	BlueprintService = Knit.GetService("BlueprintService")
	ZoneService = Knit.GetService("ZoneService")
	CanvasService = Knit.GetService("CanvasService")

	-- Load blocks when players join
	local Players = game:GetService("Players")

	local function onPlayerAdded(player)
		player.CharacterAdded:Connect(function()
			task.wait(1) -- Wait for data to load and zone to be assigned
			self:LoadPlacedBlocks(player)
		end)

		-- Also load if character already exists
		if player.Character then
			task.wait(1)
			self:LoadPlacedBlocks(player)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in pairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end

end

return BuildingService
