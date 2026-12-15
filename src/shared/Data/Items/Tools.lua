-- Tools.lua
-- Item data for tool-type items

--[[
	Breaking Tool Properties:
	- isBreakingTool: boolean - whether this tool can break blocks
	- breakSpeed: number - multiplier for breaking speed (1 = normal, 2 = twice as fast)
	- toolTier: string - determines which materials this tool can break
	  Tiers: "Wood" < "Stone" < "Iron" < "Steel" < "Gold" < "Diamond"
	  A tool can break materials of its tier or lower
	- toolCategory: string - determines which type of materials this tool can break
	  Categories: "Pickaxe" (stone/ore), "Axe" (logs), "Shovel" (dirt/sand), "Hammer" (structures)
	- maxDurability: number? - uses before the tool is destroyed (nil = unbreakable)
	  Breaking tools: one per completed break. Swords: one per hit on a mob.
	  Wood 20, Stone 100, Iron 200, Steel 500, Diamond 1000
	  These tools stack (maxStack 16) only at full durability: a worn one keeps its own slot
]]

local Tools = {
	Hammer = {
		name = "Hammer",
		displayName = "Hammer",
		type = "Tool",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A hammer for removing placed blocks and structures",
		modelPath = "Assets.Items.Hammer",
		isRemovalTool = true,
		-- Breaking properties for structures
		isBreakingTool = true,
		breakSpeed = 1.0,
		toolTier = "Wood",
		toolCategory = "Hammer",
	},
	DevPickaxe = {
		name = "DevPickaxe",
		displayName = "DEv Pickaxe",
		type = "Tool",
		stackable = false,
		maxStack = 1,
		dropable = true,
		description = "I'm fast as f*** boy",
		modelPath = "Assets.Items.DevPickaxe",
		-- Breaking properties
		isBreakingTool = true,
		breakSpeed = 50,
		toolTier = "Wood",
		toolCategory = "Pickaxe",
		-- For testing: bypass tier and category checks
		canBreakAll = true,
	},

	WoodenPickaxe = {
		name = "WoodenPickaxe",
		displayName = "Wooden Pickaxe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A basic wooden pickaxe for mining",
		modelPath = "Assets.Items.WoodenPickaxe",
		-- Breaking properties
		isBreakingTool = true,
		breakSpeed = 1,
		toolTier = "Wood",
		toolCategory = "Pickaxe",
		maxDurability = 20,
	},

	StonePickaxe = {
		name = "StonePickaxe",
		displayName = "Stone Pickaxe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A stone pickaxe for mining harder materials",
		modelPath = "Assets.Items.StonePickaxe",
		-- Breaking properties
		isBreakingTool = true,
		breakSpeed = 1.5,
		toolTier = "Stone",
		toolCategory = "Pickaxe",
		maxDurability = 100,
	},

	IronPickaxe = {
		name = "IronPickaxe",
		displayName = "Iron Pickaxe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "An iron pickaxe for mining rare materials",
		modelPath = "Assets.Items.IronPickaxe",
		isBreakingTool = true,
		breakSpeed = 2.0,
		toolTier = "Iron",
		toolCategory = "Pickaxe",
		maxDurability = 200,
	},

	SteelPickaxe = {
		name = "SteelPickaxe",
		displayName = "Steel Pickaxe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A steel pickaxe for mining the toughest materials",
		modelPath = "Assets.Items.SteelPickaxe",
		isBreakingTool = true,
		breakSpeed = 2.5,
		toolTier = "Steel",
		toolCategory = "Pickaxe",
		maxDurability = 500,
	},
	DiamondPickaxe = {
		name = "DiamondPickaxe",
		displayName = "Diamond Pickaxe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A diamond pickaxe on a carbon fiber handle, the fastest miner",
		modelPath = "Assets.Items.DiamondPickaxe",
		isBreakingTool = true,
		breakSpeed = 3.5,
		toolTier = "Diamond",
		toolCategory = "Pickaxe",
		maxDurability = 1000,
	},

	-- Axes
	WoodenAxe = {
		name = "WoodenAxe",
		displayName = "Wooden Axe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A basic wooden axe for chopping",
		modelPath = "Assets.Items.WoodenAxe",
		isBreakingTool = true,
		breakSpeed = 1.0,
		toolTier = "Wood",
		toolCategory = "Axe",
		maxDurability = 20,
	},

	StoneAxe = {
		name = "StoneAxe",
		displayName = "Stone Axe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A stone axe for chopping harder materials",
		modelPath = "Assets.Items.StoneAxe",
		isBreakingTool = true,
		breakSpeed = 1.5,
		toolTier = "Stone",
		toolCategory = "Axe",
		maxDurability = 100,
	},

	IronAxe = {
		name = "IronAxe",
		displayName = "Iron Axe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "An iron axe for chopping tough materials",
		modelPath = "Assets.Items.IronAxe",
		isBreakingTool = true,
		breakSpeed = 2.0,
		toolTier = "Iron",
		toolCategory = "Axe",
		maxDurability = 200,
	},

	SteelAxe = {
		name = "SteelAxe",
		displayName = "Steel Axe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A steel axe for chopping the toughest materials",
		modelPath = "Assets.Items.SteelAxe",
		isBreakingTool = true,
		breakSpeed = 2.5,
		toolTier = "Steel",
		toolCategory = "Axe",
		maxDurability = 500,
	},
	DiamondAxe = {
		name = "DiamondAxe",
		displayName = "Diamond Axe",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A diamond axe on a carbon fiber handle, the fastest woodcutter",
		modelPath = "Assets.Items.DiamondAxe",
		isBreakingTool = true,
		breakSpeed = 3.5,
		toolTier = "Diamond",
		toolCategory = "Axe",
		maxDurability = 1000,
	},

	-- Shovels
	WoodenShovel = {
		name = "WoodenShovel",
		displayName = "Wooden Shovel",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A basic wooden shovel for digging",
		modelPath = "Assets.Items.WoodenShovel",
		isBreakingTool = true,
		breakSpeed = 1.0,
		toolTier = "Wood",
		toolCategory = "Shovel",
		maxDurability = 20,
	},

	StoneShovel = {
		name = "StoneShovel",
		displayName = "Stone Shovel",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A stone shovel for digging faster",
		modelPath = "Assets.Items.StoneShovel",
		isBreakingTool = true,
		breakSpeed = 1.5,
		toolTier = "Stone",
		toolCategory = "Shovel",
		maxDurability = 100,
	},

	IronShovel = {
		name = "IronShovel",
		displayName = "Iron Shovel",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "An iron shovel for digging through tough ground",
		modelPath = "Assets.Items.IronShovel",
		isBreakingTool = true,
		breakSpeed = 2.0,
		toolTier = "Iron",
		toolCategory = "Shovel",
		maxDurability = 200,
	},

	SteelShovel = {
		name = "SteelShovel",
		displayName = "Steel Shovel",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A steel shovel for digging through the toughest ground",
		modelPath = "Assets.Items.SteelShovel",
		isBreakingTool = true,
		breakSpeed = 2.5,
		toolTier = "Steel",
		toolCategory = "Shovel",
		maxDurability = 500,
	},
	DiamondShovel = {
		name = "DiamondShovel",
		displayName = "Diamond Shovel",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A diamond shovel on a carbon fiber handle, the fastest digger",
		modelPath = "Assets.Items.DiamondShovel",
		isBreakingTool = true,
		breakSpeed = 3.5,
		toolTier = "Diamond",
		toolCategory = "Shovel",
		maxDurability = 1000,
	},

	-- Swords (combat tools)
	WoodenSword = {
		name = "WoodenSword",
		displayName = "Wooden Sword",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A basic wooden sword for combat",
		modelPath = "Assets.Items.WoodenSword",
		isCombatTool = true,
		damage = 1.75, -- Cow (10 health) in 6 hits
		attackSpeed = 1.5,
		toolTier = "Wood",
		maxDurability = 20,
	},

	StoneSword = {
		name = "StoneSword",
		displayName = "Stone Sword",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A stone sword with improved damage",
		modelPath = "Assets.Items.StoneSword",
		isCombatTool = true,
		damage = 2.5, -- Cow in 4 hits
		attackSpeed = 1.5,
		toolTier = "Stone",
		maxDurability = 100,
	},

	IronSword = {
		name = "IronSword",
		displayName = "Iron Sword",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "An iron sword with high damage",
		modelPath = "Assets.Items.IronSword",
		isCombatTool = true,
		damage = 3.5, -- Cow in 3 hits
		attackSpeed = 1.5,
		toolTier = "Iron",
		maxDurability = 200,
	},
	SteelSword = {
		name = "SteelSword",
		displayName = "Steel Sword",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A steel sword with devastating damage",
		modelPath = "Assets.Items.SteelSword",
		isCombatTool = true,
		damage = 5, -- Cow in 2 hits
		attackSpeed = 1.5,
		toolTier = "Steel",
		maxDurability = 500,
	},
	DiamondSword = {
		name = "DiamondSword",
		displayName = "Diamond Sword",
		type = "Tool",
		stackable = true, -- only at full durability (ItemData.IsWorn)
		maxStack = 16,
		dropable = true,
		description = "A diamond blade on a carbon fiber grip, the deadliest sword",
		modelPath = "Assets.Items.DiamondSword",
		isCombatTool = true,
		damage = 7, -- Cow in 2 hits, Chicken in 1
		attackSpeed = 1.5,
		toolTier = "Diamond",
		maxDurability = 1000,
	},

	-- Buckets (see BucketService): an empty bucket scoops a liquid block (bucketFills),
	-- a filled one pours its liquidBlock in the BuildingArea and turns back into emptyBucket
	IronBucket = {
		name = "IronBucket",
		displayName = "Iron Bucket",
		type = "Tool",
		stackable = false,
		maxStack = 1,
		dropable = true,
		description = "Scoops up water or lava",
		modelPath = "Assets.Items.IronBucket",
		bucketFills = {
			Water = "WaterBucket",
			Lava = "LavaBucket",
		},
	},
	WaterBucket = {
		name = "WaterBucket",
		displayName = "Water Bucket",
		type = "Tool",
		stackable = false,
		maxStack = 1,
		dropable = true,
		description = "A bucket of water. Pour it in your building area",
		modelPath = "Assets.Items.WaterBucket",
		liquidBlock = "Water",
		emptyBucket = "IronBucket",
	},
	LavaBucket = {
		name = "LavaBucket",
		displayName = "Lava Bucket",
		type = "Tool",
		stackable = false,
		maxStack = 1,
		dropable = true,
		description = "A bucket of lava. Pour it in your building area",
		modelPath = "Assets.Items.LavaBucket",
		liquidBlock = "Lava",
		emptyBucket = "IronBucket",
	},
}

return Tools
