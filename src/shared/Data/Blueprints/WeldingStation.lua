local WeldingStation = {
	id = "WeldingStation",
	name = "WeldingStation",
	displayName = "Welding Station",
	description = "A steel welding table with its torch arm and gas cylinders. Build it touching your Furnace to upgrade it to Tier 3: a third ingredient slot, Electricity and boost mode.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- A welding table along X: two Half Concrete legs (one layer) under an Iron Half Block top, a steel
	-- bar lying on it. Behind the table an iron post bends forward over it, the steel torch hanging from
	-- its end. One block away, two iron gas cylinders with steel valves stand on a Half Concrete plinth,
	-- the back one's hose running along to the top of the torch post.
	blocks = {
		{ offset = Vector3.new(0, 0, 0), blockType = "HalfConcrete" }, -- Anchor block (left leg corner)
		{ offset = Vector3.new(0, 0, 2), blockType = "HalfConcrete" }, -- left leg (2x2)
		{ offset = Vector3.new(2, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(2, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(8, 0, 0), blockType = "HalfConcrete" }, -- right leg (2x2)
		{ offset = Vector3.new(8, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(10, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(10, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(0, 2, 0), blockType = "IronHalfBlock" }, -- table top (6x2)
		{ offset = Vector3.new(2, 2, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 2, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(6, 2, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 2, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(10, 2, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(0, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(2, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(6, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(10, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(6, 4, 0), blockType = "SteelHalfBlock" }, -- work piece (steel bar)
		{ offset = Vector3.new(8, 4, 0), blockType = "SteelHalfBlock" },
		{ offset = Vector3.new(4, 0, 4), blockType = "IronHalfBlock" }, -- arm post (behind the table)
		{ offset = Vector3.new(4, 2, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 4, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 6, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 8, 4), blockType = "IronHalfBlock" }, -- arm, forward over the table
		{ offset = Vector3.new(4, 8, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 8, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 6, 0), blockType = "SteelHalfBlock" }, -- torch
		{ offset = Vector3.new(14, 0, 0), blockType = "HalfConcrete" }, -- cylinder plinth (1x3)
		{ offset = Vector3.new(14, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(14, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(14, 2, 0), blockType = "IronHalfBlock" }, -- gas cylinders, a gap between them
		{ offset = Vector3.new(14, 4, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(14, 6, 0), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(14, 2, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(14, 4, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(14, 6, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(14, 8, 0), blockType = "SteelHalfBlock" }, -- valves
		{ offset = Vector3.new(14, 8, 4), blockType = "SteelHalfBlock" },
		{ offset = Vector3.new(12, 8, 4), blockType = "IronHalfBlock" }, -- hose, back valve to the torch arm
		{ offset = Vector3.new(10, 8, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 8, 4), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(6, 8, 4), blockType = "IronHalfBlock" },
	},

	-- Upgrade: must be placed touching a completed Furnace (BlueprintFootprint.FindUpgradeTarget)
	upgrade = { stationType = "Furnace", tier = 3 },

	modelPath = "ReplicatedStorage.Assets.Blueprints.WeldingStation",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.WeldingStation",
	completedItemName = "CompletedWeldingStation",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 7,
}

return WeldingStation
