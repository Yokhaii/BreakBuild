-- MobDrops.lua
-- Item data for what mobs drop when they die (see MobData drops)

local MobDrops = {
	Steak = {
		name = "Steak",
		displayName = "Steak",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A juicy piece of beef from a cow",
		modelPath = "ReplicatedStorage.Assets.Items.Steak",
	},
	CowSkin = {
		name = "CowSkin",
		displayName = "Cow Skin",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A spotted hide from a cow",
		modelPath = "ReplicatedStorage.Assets.Items.CowSkin",
	},
	Wool = {
		name = "Wool",
		displayName = "Wool",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A fluffy ball of wool from a sheep",
		modelPath = "ReplicatedStorage.Assets.Items.Wool",
	},
	SheepMeat = {
		name = "SheepMeat",
		displayName = "Sheep Meat",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "Raw meat from a sheep",
		modelPath = "ReplicatedStorage.Assets.Items.SheepMeat",
	},
	Feather = {
		name = "Feather",
		displayName = "Feather",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A light white feather from a chicken",
		modelPath = "ReplicatedStorage.Assets.Items.Feather",
	},
	RawChicken = {
		name = "RawChicken",
		displayName = "Raw Chicken",
		type = "MobDrop",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "An uncooked chicken leg",
		modelPath = "ReplicatedStorage.Assets.Items.RawChicken",
	},
}

return MobDrops
