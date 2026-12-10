local HydraulicPress = {
	id = "HydraulicPress",
	name = "HydraulicPress",
	displayName = "Hydraulic Press",
	description = "A heavy iron frame with a steel press, pushed by the fluid of its glass tank. Build it touching your Workbench to upgrade it to Tier 3: Electricity, steel items and boost mode.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- A press frame along X: a Half Concrete base, two iron pillars joined by an iron top bar with the
	-- cylinder on top, a steel rod and press plate hanging from it. A 2x2x2 glass tank one block away
	-- from the base, its iron pipe going up and across to the top of the pillar.
	blocks = {
		{ offset = Vector3.new(0, 0, 0), blockType = "HalfConcrete" }, -- Anchor block (base corner)
		{ offset = Vector3.new(0, 0, 2), blockType = "HalfConcrete" }, -- base (5x3)
		{ offset = Vector3.new(0, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(2, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(2, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(2, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(4, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(4, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(4, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(6, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(6, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(6, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(8, 0, 0), blockType = "HalfConcrete" },
		{ offset = Vector3.new(8, 0, 2), blockType = "HalfConcrete" },
		{ offset = Vector3.new(8, 0, 4), blockType = "HalfConcrete" },
		{ offset = Vector3.new(0, 2, 2), blockType = "IronHalfBlock" }, -- left pillar
		{ offset = Vector3.new(0, 4, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(0, 6, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(0, 8, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 2, 2), blockType = "IronHalfBlock" }, -- right pillar
		{ offset = Vector3.new(8, 4, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 6, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 8, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(0, 10, 2), blockType = "IronHalfBlock" }, -- top bar
		{ offset = Vector3.new(2, 10, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 10, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(6, 10, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(8, 10, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(4, 12, 2), blockType = "IronHalfBlock" }, -- cylinder
		{ offset = Vector3.new(4, 8, 2), blockType = "SteelHalfBlock" }, -- piston rod
		{ offset = Vector3.new(4, 6, 2), blockType = "SteelHalfBlock" },
		{ offset = Vector3.new(2, 4, 2), blockType = "SteelHalfBlock" }, -- press plate
		{ offset = Vector3.new(4, 4, 2), blockType = "SteelHalfBlock" },
		{ offset = Vector3.new(6, 4, 2), blockType = "SteelHalfBlock" },
		{ offset = Vector3.new(12, 0, 2), blockType = "GlassHalfBlock" }, -- tank (2x2x2)
		{ offset = Vector3.new(12, 0, 4), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(14, 0, 2), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(14, 0, 4), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(12, 2, 2), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(12, 2, 4), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(14, 2, 2), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(14, 2, 4), blockType = "GlassHalfBlock" },
		{ offset = Vector3.new(12, 4, 2), blockType = "IronHalfBlock" }, -- pipe
		{ offset = Vector3.new(12, 6, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(12, 8, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(10, 8, 2), blockType = "IronHalfBlock" },
	},

	-- Item requirements (not blocks): left click the ghost while holding them to put them in
	-- The water fills the tank (one full water block for the 2x2x2 tank)
	items = {
		{ itemName = "WaterBucket", quantity = 1 },
	},

	-- Upgrade: must be placed touching a completed Workbench (BlueprintFootprint.FindUpgradeTarget)
	upgrade = { stationType = "Workbench", tier = 3 },

	modelPath = "ReplicatedStorage.Assets.Blueprints.HydraulicPress",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.HydraulicPress",
	completedItemName = "CompletedHydraulicPress",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 6,
}

return HydraulicPress
