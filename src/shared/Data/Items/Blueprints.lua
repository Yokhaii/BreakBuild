-- Blueprints.lua
-- Item data for blueprint-type items
-- Each blueprint type gets its own item entry

local Blueprints = {
	WorkbenchBlueprint = {
		name = "WorkbenchBlueprint",
		displayName = "Workbench Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Workbench",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "Workbench",
	},

	FurnaceBlueprint = {
		name = "FurnaceBlueprint",
		displayName = "Furnace Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Furnace",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "Furnace",
	},

	ChestBlueprint = {
		name = "ChestBlueprint",
		displayName = "Chest Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Chest",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "Chest",
	},

	BirdNestBlueprint = {
		name = "BirdNestBlueprint",
		displayName = "Bird Nest Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Bird Nest",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "BirdNest",
	},

	CropFieldBlueprint = {
		name = "CropFieldBlueprint",
		displayName = "Crop Field Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Crop Field",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "CropField",
	},

	DrillerBlueprint = {
		name = "DrillerBlueprint",
		displayName = "Driller Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Driller",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "Driller",
	},

	TanningRackBlueprint = {
		name = "TanningRackBlueprint",
		displayName = "Tanning Rack Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Tanning Rack",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "TanningRack",
	},

	AnvilLavaPoolBlueprint = {
		name = "AnvilLavaPoolBlueprint",
		displayName = "Anvil & Lava Pool Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building an Anvil & Lava Pool",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "AnvilLavaPool",
	},

	HydraulicPressBlueprint = {
		name = "HydraulicPressBlueprint",
		displayName = "Hydraulic Press Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Hydraulic Press",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "HydraulicPress",
	},

	WindMillBlueprint = {
		name = "WindMillBlueprint",
		displayName = "Windmill Blueprint",
		type = "Blueprint",
		stackable = false,
		maxStack = 1,
		dropable = false,
		description = "A blueprint for building a Windmill",
		modelPath = "Assets.Items.Blueprint",
		isBlueprintTool = true,
		blueprintType = "WindMill",
	},
}

return Blueprints
