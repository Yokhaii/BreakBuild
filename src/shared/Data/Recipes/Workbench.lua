return {
	-- Wood tier
	WoodenPickaxe = {
		id = "WoodenPickaxe",
		displayName = "Wooden Pickaxe",
		stationType = "Workbench",
		craftTime = 3,
		order = 1,
		inputs = {
			{ itemName = "SprucePlank", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "WoodenPickaxe", quantity = 1 },
		},
	},
	WoodenAxe = {
		id = "WoodenAxe",
		displayName = "Wooden Axe",
		stationType = "Workbench",
		craftTime = 3,
		order = 2,
		inputs = {
			{ itemName = "SprucePlank", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "WoodenAxe", quantity = 1 },
		},
	},
	WoodenShovel = {
		id = "WoodenShovel",
		displayName = "Wooden Shovel",
		stationType = "Workbench",
		craftTime = 3,
		order = 3,
		inputs = {
			{ itemName = "SprucePlank", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "WoodenShovel", quantity = 1 },
		},
	},
	WoodenSword = {
		id = "WoodenSword",
		displayName = "Wooden Sword",
		stationType = "Workbench",
		craftTime = 3,
		order = 4,
		inputs = {
			{ itemName = "SprucePlank", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "WoodenSword", quantity = 1 },
		},
	},

	-- Stone tier
	StonePickaxe = {
		id = "StonePickaxe",
		displayName = "Stone Pickaxe",
		stationType = "Workbench",
		craftTime = 10,
		order = 5,
		inputs = {
			{ itemName = "StoneShard", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "StonePickaxe", quantity = 1 },
		},
	},
	StoneAxe = {
		id = "StoneAxe",
		displayName = "Stone Axe",
		stationType = "Workbench",
		craftTime = 10,
		order = 6,
		inputs = {
			{ itemName = "StoneShard", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "StoneAxe", quantity = 1 },
		},
	},
	StoneShovel = {
		id = "StoneShovel",
		displayName = "Stone Shovel",
		stationType = "Workbench",
		craftTime = 10,
		order = 7,
		inputs = {
			{ itemName = "StoneShard", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "StoneShovel", quantity = 1 },
		},
	},
	StoneSword = {
		id = "StoneSword",
		displayName = "Stone Sword",
		stationType = "Workbench",
		craftTime = 10,
		order = 8,
		inputs = {
			{ itemName = "StoneShard", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
		},
		outputs = {
			{ itemName = "StoneSword", quantity = 1 },
		},
	},

	-- Tier 2 (Tanning Rack): Leather, iron tools with a leather grip, then concrete blocks
	Leather = {
		id = "Leather",
		displayName = "Leather",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 9,
		inputs = {
			{ itemName = "CowSkin", quantity = 2 },
		},
		outputs = {
			{ itemName = "Leather", quantity = 1 },
		},
	},
	IronPickaxe = {
		id = "IronPickaxe",
		displayName = "Iron Pickaxe",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 10,
		inputs = {
			{ itemName = "IronIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "IronPickaxe", quantity = 1 },
		},
	},
	IronAxe = {
		id = "IronAxe",
		displayName = "Iron Axe",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 11,
		inputs = {
			{ itemName = "IronIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "IronAxe", quantity = 1 },
		},
	},
	IronShovel = {
		id = "IronShovel",
		displayName = "Iron Shovel",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 12,
		inputs = {
			{ itemName = "IronIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "IronShovel", quantity = 1 },
		},
	},
	IronSword = {
		id = "IronSword",
		displayName = "Iron Sword",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 13,
		inputs = {
			{ itemName = "IronIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "IronSword", quantity = 1 },
		},
	},
	IronBucket = {
		id = "IronBucket",
		displayName = "Iron Bucket",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 14,
		inputs = {
			{ itemName = "IronIngot", quantity = 6 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "IronBucket", quantity = 1 },
		},
	},
	Concrete = {
		id = "Concrete",
		displayName = "Concrete",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 5,
		order = 15,
		inputs = {
			{ itemName = "Stone", quantity = 4 },
			{ itemName = "Sand", quantity = 4 },
		},
		outputs = {
			{ itemName = "Concrete", quantity = 1 },
		},
	},
	HalfConcrete = {
		id = "HalfConcrete",
		displayName = "Half Concrete",
		stationType = "Workbench",
		requiredTier = 2,
		craftTime = 3,
		order = 16,
		inputs = {
			{ itemName = "Concrete", quantity = 1 },
		},
		outputs = {
			{ itemName = "HalfConcrete", quantity = 4 },
		},
	},

	-- Tier 3 (Hydraulic Press): electric steel tools with a leather grip
	SteelPickaxe = {
		id = "SteelPickaxe",
		displayName = "Steel Pickaxe",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 420,
		needCharge = true, -- electric: each one uses chargeCost % of the station charge
		chargeCost = 10,
		order = 17,
		inputs = {
			{ itemName = "SteelIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "SteelPickaxe", quantity = 1 },
		},
	},
	SteelAxe = {
		id = "SteelAxe",
		displayName = "Steel Axe",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 420,
		needCharge = true,
		chargeCost = 10,
		order = 18,
		inputs = {
			{ itemName = "SteelIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "SteelAxe", quantity = 1 },
		},
	},
	SteelShovel = {
		id = "SteelShovel",
		displayName = "Steel Shovel",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 420,
		needCharge = true,
		chargeCost = 10,
		order = 19,
		inputs = {
			{ itemName = "SteelIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "SteelShovel", quantity = 1 },
		},
	},
	SteelSword = {
		id = "SteelSword",
		displayName = "Steel Sword",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 420,
		needCharge = true,
		chargeCost = 10,
		order = 20,
		inputs = {
			{ itemName = "SteelIngot", quantity = 3 },
			{ itemName = "Stick", quantity = 2 },
			{ itemName = "Leather", quantity = 2 },
		},
		outputs = {
			{ itemName = "SteelSword", quantity = 1 },
		},
	},

	-- Tier 3: electric diamond tools on a carbon fiber handle (materials from the Tier 3 Furnace)
	DiamondPickaxe = {
		id = "DiamondPickaxe",
		displayName = "Diamond Pickaxe",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 600,
		needCharge = true,
		chargeCost = 10,
		order = 21,
		inputs = {
			{ itemName = "DiamondHalfBlock", quantity = 1 },
			{ itemName = "CarbonFiberStick", quantity = 2 },
		},
		outputs = {
			{ itemName = "DiamondPickaxe", quantity = 1 },
		},
	},
	DiamondAxe = {
		id = "DiamondAxe",
		displayName = "Diamond Axe",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 600,
		needCharge = true,
		chargeCost = 10,
		order = 22,
		inputs = {
			{ itemName = "DiamondHalfBlock", quantity = 1 },
			{ itemName = "CarbonFiberStick", quantity = 2 },
		},
		outputs = {
			{ itemName = "DiamondAxe", quantity = 1 },
		},
	},
	DiamondShovel = {
		id = "DiamondShovel",
		displayName = "Diamond Shovel",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 600,
		needCharge = true,
		chargeCost = 10,
		order = 23,
		inputs = {
			{ itemName = "DiamondHalfBlock", quantity = 1 },
			{ itemName = "CarbonFiberStick", quantity = 2 },
		},
		outputs = {
			{ itemName = "DiamondShovel", quantity = 1 },
		},
	},
	DiamondSword = {
		id = "DiamondSword",
		displayName = "Diamond Sword",
		stationType = "Workbench",
		requiredTier = 3,
		craftTime = 600,
		needCharge = true,
		chargeCost = 10,
		order = 24,
		inputs = {
			{ itemName = "DiamondHalfBlock", quantity = 1 },
			{ itemName = "CarbonFiberStick", quantity = 2 },
		},
		outputs = {
			{ itemName = "DiamondSword", quantity = 1 },
		},
	},
}
