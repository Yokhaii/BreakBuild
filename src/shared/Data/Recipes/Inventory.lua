return {
	SprucePlank = {
		id = "SprucePlank",
		displayName = "Spruce Plank",
		stationType = "Inventory",
		craftTime = 2,
		order = 1,
		inputs = {
			{ itemName = "Log", quantity = 1 },
		},
		outputs = {
			{ itemName = "SprucePlank", quantity = 4 },
		},
	},
	HalfStone = {
		id = "HalfStone",
		displayName = "Half Stone",
		stationType = "Inventory",
		craftTime = 3,
		order = 2,
		inputs = {
			{ itemName = "Stone", quantity = 1 },
		},
		outputs = {
			{ itemName = "HalfStone", quantity = 4 },
		},
	},
	StoneShard = {
		id = "StoneShard",
		displayName = "Stone Shard",
		stationType = "Inventory",
		craftTime = 3,
		order = 3,
		inputs = {
			{ itemName = "HalfStone", quantity = 4 },
		},
		outputs = {
			{ itemName = "StoneShard", quantity = 1 },
		},
	},
	Stick = {
		id = "Stick",
		displayName = "Stick",
		stationType = "Inventory",
		craftTime = 2,
		order = 4,
		inputs = {
			{ itemName = "SprucePlank", quantity = 2 },
		},
		outputs = {
			{ itemName = "Stick", quantity = 1 },
		},
	},
	MelonSlice = {
		id = "MelonSlice",
		displayName = "Melon Slice",
		stationType = "Inventory",
		craftTime = 2,
		order = 5,
		inputs = {
			{ itemName = "Melon", quantity = 1 },
		},
		outputs = {
			{ itemName = "MelonSlice", quantity = 4 },
		},
	},
}
