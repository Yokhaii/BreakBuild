--[[
	BucketService.lua
	Buckets and liquid blocks, server side (see .claude/building-system-instructions.md, section 13):
	- Client:Fill(kind, id): the player clicked a liquid holding an empty bucket (IronBucket).
	  kind "Global" = Breaking Area liquid block (id = grid key "x,y,z"), "Placed" = one of their
	  own liquid blocks in the BuildingArea (id = blockId), "River" = the Outside river
	  (id = the clicked point, endless water). The block is taken and the bucket becomes
	  bucketFills[liquid] (WaterBucket / LavaBucket) in the same hotbar slot.
	- Pouring a filled bucket is a normal BuildingService:PlaceBlock(position, liquidBlock).
	- Registers the liquid collision groups (BucketConfig): players and the usual raycasts go
	  through liquid blocks, the bucket raycast hits them.
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BucketConfig = require(ReplicatedStorage.Shared.Config.BucketConfig)
local WaterZones = require(ReplicatedStorage.Shared.Utils.WaterZones)

local InventoryService
local BuildingService
local GlobalBreakingAreaService

local BucketService = Knit.CreateService({
	Name = "BucketService",
	Client = {},
})

--|| Helpers ||--

local function registerCollisionGroups()
	for _, group in ipairs({ BucketConfig.LiquidCollisionGroup, BucketConfig.LiquidQueryCollisionGroup }) do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(BucketConfig.LiquidCollisionGroup, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(BucketConfig.LiquidCollisionGroup, BucketConfig.LiquidCollisionGroup, false)
	PhysicsService:CollisionGroupSetCollidable(BucketConfig.LiquidQueryCollisionGroup, BucketConfig.LiquidCollisionGroup, true)
	PhysicsService:CollisionGroupSetCollidable(BucketConfig.LiquidQueryCollisionGroup, "Default", true)
end

-- Item config of the equipped empty bucket (bucketFills), nil otherwise
local function getEquippedEmptyBucket(player: Player)
	local inventory = InventoryService:GetInventory(player)
	local slot = inventory and inventory.EquippedSlot
	if not slot or slot == 0 then return nil end
	local item = inventory.Hotbar[slot]
	local itemConfig = item and ItemData.GetItem(item.itemName)
	if itemConfig and itemConfig.bucketFills then
		return itemConfig
	end
	return nil
end

local function isInRange(player: Player, position: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	return (root.Position - position).Magnitude <= BucketConfig.Range + BucketConfig.ServerRangeTolerance
end

--|| Public ||--

function BucketService:Fill(player: Player, kind: string, id: any): (boolean, string?)
	local bucketConfig = getEquippedEmptyBucket(player)
	if not bucketConfig then
		return false, "Hold an empty bucket"
	end

	local liquidType, position
	if kind == "Global" and type(id) == "string" then
		liquidType, position = GlobalBreakingAreaService:GetLiquid(id)
	elseif kind == "Placed" and type(id) == "string" then
		liquidType, position = BuildingService:GetPlacedLiquid(player, id)
	elseif kind == "River" and typeof(id) == "Vector3" then
		if WaterZones.IsInWater(id + Vector3.new(0, 0.5, 0)) then
			liquidType, position = BucketConfig.RiverLiquid, id
		end
	end

	local filledBucket = liquidType and bucketConfig.bucketFills[liquidType]
	if not filledBucket then
		return false, "Nothing to scoop here"
	end
	if not isInRange(player, position) then
		return false, "Too far away"
	end

	if kind == "Global" then
		GlobalBreakingAreaService:RemoveLiquid(id)
	elseif kind == "Placed" then
		BuildingService:RemovePlacedLiquid(player, id)
	end

	InventoryService:ReplaceEquippedItem(player, filledBucket)
	return true, nil
end

--|| Client ||--

function BucketService.Client:Fill(player: Player, kind: string, id: any): (boolean, string?)
	return self.Server:Fill(player, kind, id)
end

--|| Knit Lifecycle ||--

function BucketService:KnitInit()
	registerCollisionGroups()
end

function BucketService:KnitStart()
	InventoryService = Knit.GetService("InventoryService")
	BuildingService = Knit.GetService("BuildingService")
	GlobalBreakingAreaService = Knit.GetService("GlobalBreakingAreaService")
end

return BucketService
