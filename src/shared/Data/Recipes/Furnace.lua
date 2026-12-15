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

	-- Baking (crops)
	Bread = {
		id = "Bread",
		displayName = "Bread",
		stationType = "Furnace",
		craftTime = 6,
		order = 12,
		inputs = {
			{ itemName = "Wheat", quantity = 3 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "Bread", quantity = 1 },
		},
	},

	-- Gold coating (Tier 2): any food + 1 Gold Ingot
	GoldenBread = {
		id = "GoldenBread",
		displayName = "Golden Bread",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 13,
		inputs = {
			{ itemName = "Bread", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenBread", quantity = 1 },
		},
	},
	GoldenMelonSlice = {
		id = "GoldenMelonSlice",
		displayName = "Golden Melon Slice",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 14,
		inputs = {
			{ itemName = "MelonSlice", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenMelonSlice", quantity = 1 },
		},
	},
	GoldenCarrot = {
		id = "GoldenCarrot",
		displayName = "Golden Carrot",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 15,
		inputs = {
			{ itemName = "Carrot", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenCarrot", quantity = 1 },
		},
	},
	GoldenCookedSteak = {
		id = "GoldenCookedSteak",
		displayName = "Golden Cooked Steak",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 16,
		inputs = {
			{ itemName = "CookedSteak", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenCookedSteak", quantity = 1 },
		},
	},
	GoldenCookedMutton = {
		id = "GoldenCookedMutton",
		displayName = "Golden Cooked Mutton",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 17,
		inputs = {
			{ itemName = "CookedMutton", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenCookedMutton", quantity = 1 },
		},
	},
	GoldenCookedChicken = {
		id = "GoldenCookedChicken",
		displayName = "Golden Cooked Chicken",
		stationType = "Furnace",
		requiredTier = 2,
		craftTime = 8,
		order = 18,
		inputs = {
			{ itemName = "CookedChicken", quantity = 1 },
			{ itemName = "GoldIngot", quantity = 1 },
			{ fuelTier = 1, quantity = 1 },
		},
		outputs = {
			{ itemName = "GoldenCookedChicken", quantity = 1 },
		},
	},

	-- Tier 3 (Welding Station): diamond and carbon fiber for the diamond tools, uranium.
	-- needCharge recipes use chargeCost % of the station charge per item (ElectricityConfig)
	Diamond = {
		id = "Diamond",
		displayName = "Diamond",
		stationType = "Furnace",
		requiredTier = 3,
		craftTime = 60,
		needCharge = true,
		chargeCost = 10,
		order = 19,
		inputs = {
			{ itemName = "RawDiamond", quantity = 4 },
			{ fuelTier = 2, quantity = 4 },
		},
		outputs = {
			{ itemName = "Diamond", quantity = 1 },
		},
	},
	DiamondHalfBlock = {
		id = "DiamondHalfBlock",
		displayName = "Diamond Half Block",
		stationType = "Furnace",
		requiredTier = 3,
		craftTime = 20,
		needCharge = true,
		chargeCost = 10,
		order = 20,
		inputs = {
			{ itemName = "Diamond", quantity = 4 },
		},
		outputs = {
			{ itemName = "DiamondHalfBlock", quantity = 1 },
		},
	},
	CarbonFiber = {
		id = "CarbonFiber",
		displayName = "Carbon Fiber",
		stationType = "Furnace",
		requiredTier = 3,
		craftTime = 90,
		needCharge = true,
		chargeCost = 5,
		order = 21,
		inputs = {
			{ itemName = "Coal", quantity = 4 },
		},
		outputs = {
			{ itemName = "CarbonFiber", quantity = 1 },
		},
	},
	CarbonFiberStick = {
		id = "CarbonFiberStick",
		displayName = "Carbon Fiber Stick",
		stationType = "Furnace",
		requiredTier = 3,
		craftTime = 60,
		needCharge = true,
		chargeCost = 5,
		order = 22,
		inputs = {
			{ itemName = "CarbonFiber", quantity = 2 },
		},
		outputs = {
			{ itemName = "CarbonFiberStick", quantity = 1 },
		},
	},
	UraniumIngot = {
		id = "UraniumIngot",
		displayName = "Uranium Ingot",
		stationType = "Furnace",
		requiredTier = 3,
		craftTime = 300,
		needCharge = true,
		chargeCost = 10,
		order = 23,
		inputs = {
			{ itemName = "UraniumOre", quantity = 4 },
			{ fuelTier = 2, quantity = 4 },
		},
		outputs = {
			{ itemName = "UraniumIngot", quantity = 1 },
		},
	},
}
