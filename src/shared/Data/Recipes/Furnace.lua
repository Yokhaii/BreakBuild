return {
	Charcoal = {
		id = "Charcoal",
		displayName = "Charcoal",
		stationType = "Furnace",
		craftTime = 8,
		order = 1,
		inputs = {
			{ itemName = "Log", quantity = 2 },
			{ fuelTier = 1, quantity = 2 },
		},
		outputs = {
			{ itemName = "Charcoal", quantity = 1 },
		},
	},

	IronIngot = {
		id = "IronIngot",
		displayName = "Iron Ingot",
		stationType = "Furnace",
		craftTime = 10,
		order = 2,
		inputs = {
			{ itemName = "IronOre", quantity = 4 },
			{ fuelTier = 1, quantity = 4 },
		},
		outputs = {
			{ itemName = "IronIngot", quantity = 1 },
		},
	},
	Sand = {
		id = "Sand",
		displayName = "Sand",
		stationType = "Furnace",
		craftTime = 4,
		order = 3,
		inputs = {
			{ itemName = "Dirt", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "Sand", quantity = 1 },
		},
	},
	-- Tier 2 (Anvil & Lava Pool)
	SteelIngot = {
		id = "SteelIngot",
		displayName = "Steel Ingot",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 300,
		order = 4,
		inputs = {
			{ itemName = "IronIngot", quantity = 2 },
			{ itemName = "Coal", quantity = 1 },
			{ fuelTier = 2, quantity = 4 },
		},
		outputs = {
			{ itemName = "SteelIngot", quantity = 1 },
		},
	},
	GoldIngot = {
		id = "GoldIngot",
		displayName = "Gold Ingot",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 15,
		order = 5,
		inputs = {
			{ itemName = "RawGold", quantity = 4 },
			{ fuelTier = 2, quantity = 4 },
		},
		outputs = {
			{ itemName = "GoldIngot", quantity = 1 },
		},
	},
	GlassHalfBlock = {
		id = "GlassHalfBlock",
		displayName = "Glass Half Block",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 10,
		order = 6,
		inputs = {
			{ itemName = "Sand", quantity = 4 },
		},
		outputs = {
			{ itemName = "GlassHalfBlock", quantity = 1 },
		},
	},
	IronHalfBlock = {
		id = "IronHalfBlock",
		displayName = "Iron Half Block",
		stationType = "Furnace",
		craftTime = 10,
		order = 7,
		inputs = {
			{ itemName = "IronIngot", quantity = 4 },
		},
		outputs = {
			{ itemName = "IronHalfBlock", quantity = 1 },
		},
	},
	SteelHalfBlock = {
		id = "SteelHalfBlock",
		displayName = "Steel Half Block",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 20,
		order = 8,
		inputs = {
			{ itemName = "SteelIngot", quantity = 4 },
		},
		outputs = {
			{ itemName = "SteelHalfBlock", quantity = 1 },
		},
	},

	-- Cooking (mob drops)
	CookedSteak = {
		id = "CookedSteak",
		displayName = "Cooked Steak",
		stationType = "Furnace",
		craftTime = 6,
		order = 9,
		inputs = {
			{ itemName = "Steak", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "CookedSteak", quantity = 1 },
		},
	},
	CookedMutton = {
		id = "CookedMutton",
		displayName = "Cooked Mutton",
		stationType = "Furnace",
		craftTime = 6,
		order = 10,
		inputs = {
			{ itemName = "SheepMeat", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "CookedMutton", quantity = 1 },
		},
	},
	CookedChicken = {
		id = "CookedChicken",
		displayName = "Cooked Chicken",
		stationType = "Furnace",
		craftTime = 6,
		order = 11,
		inputs = {
			{ itemName = "RawChicken", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "CookedChicken", quantity = 1 },
		},
	},
}
