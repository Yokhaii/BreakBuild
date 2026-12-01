--[[
	CombatService.lua
	Fighting system, server side (see .claude/combat-system-instructions.md):
	- Client:Attack(mobId): the player clicked a mob they aim at, holding a sword. No hitboxes:
	  the client says which mob, the server checks the sword, the cooldown and the range,
	  then knocks the mob back and damages it (BaseMob:TakeDamage). Each landed hit
	  uses one durability point of the sword (InventoryService:WearEquippedTool)
	- When a mob dies, its MobData drops go to the killer's inventory
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local InventoryService
local MobService
local DroppedItemService

local CombatService = Knit.CreateService({
	Name = "CombatService",
	Client = {},
})

local lastAttackAt = {} -- [player] = os.clock() of the last landed hit

--|| Helpers ||--

-- Item config of the equipped sword (isCombatTool), nil otherwise
local function getEquippedSword(player: Player)
	local inventory = InventoryService:GetInventory(player)
	local slot = inventory and inventory.EquippedSlot
	if not slot or slot == 0 then return nil end
	local item = inventory.Hotbar[slot]
	local itemConfig = item and ItemData.GetItem(item.itemName)
	if itemConfig and itemConfig.isCombatTool then
		return itemConfig
	end
	return nil
end

-- Drop quantity: a number or { min, max }
local function rollQuantity(quantity): number
	if type(quantity) == "table" then
		return math.random(quantity[1], quantity[2])
	end
	return quantity or 1
end

local function giveDrops(player: Player, mob)
	for _, drop in ipairs(mob.Data.drops or {}) do
		local quantity = rollQuantity(drop.quantity)
		if quantity > 0 and not InventoryService:AddItem(player, drop.itemName, quantity) then
			-- Inventory full: toss it in front of the player instead
			DroppedItemService:DropItem(player, drop.itemName, quantity)
		end
	end
end

--|| Public Functions ||--

-- Seconds between two hits with this sword
function CombatService:GetAttackCooldown(itemConfig): number
	return CombatConfig.BaseAttackCooldown / (itemConfig.attackSpeed or 1)
end

-- Returns true when the hit landed
function CombatService:Attack(player: Player, mobId: number): boolean
	if typeof(mobId) ~= "number" then return false end

	local sword = getEquippedSword(player)
	if not sword then return false end

	local now = os.clock()
	local previous = lastAttackAt[player]
	if previous and now - previous < self:GetAttackCooldown(sword) - CombatConfig.ServerCooldownTolerance then
		return false
	end

	local mob = MobService:GetMob(mobId)
	if not mob or mob.IsDead then return false end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	if (mob:GetPosition() - root.Position).Magnitude > CombatConfig.AttackRange + CombatConfig.ServerRangeTolerance then
		return false
	end

	lastAttackAt[player] = now
	mob:ApplyKnockback(root.Position)
	mob:TakeDamage(sword.damage or 1, player)
	InventoryService:WearEquippedTool(player)
	return true
end

function CombatService.Client:Attack(player: Player, mobId: number): boolean
	return self.Server:Attack(player, mobId)
end

--|| Knit Lifecycle ||--

function CombatService:KnitStart()
	InventoryService = Knit.GetService("InventoryService")
	MobService = Knit.GetService("MobService")
	DroppedItemService = Knit.GetService("DroppedItemService")

	MobService.MobSpawned:Connect(function(mob)
		mob.Died:Connect(function(killer)
			if typeof(killer) == "Instance" and killer:IsA("Player") and killer.Parent then
				giveDrops(killer, mob)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAttackAt[player] = nil
	end)
end

return CombatService
