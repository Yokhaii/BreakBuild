-- Food.lua
-- Item data for cooked food (mob drops cooked in the Furnace, see Recipes/Furnace)

local Food = {
	CookedSteak = {
		name = "CookedSteak",
		displayName = "Cooked Steak",
		type = "Food",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A steak grilled in the Furnace",
		modelPath = "ReplicatedStorage.Assets.Items.CookedSteak",
	},
	CookedMutton = {
		name = "CookedMutton",
		displayName = "Cooked Mutton",
		type = "Food",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A roasted leg of sheep meat",
		modelPath = "ReplicatedStorage.Assets.Items.CookedMutton",
	},
	CookedChicken = {
		name = "CookedChicken",
		displayName = "Cooked Chicken",
		type = "Food",
		stackable = true,
		maxStack = 64,
		dropable = true,
		description = "A golden roasted chicken leg",
		modelPath = "ReplicatedStorage.Assets.Items.CookedChicken",
	},
}

return Food
