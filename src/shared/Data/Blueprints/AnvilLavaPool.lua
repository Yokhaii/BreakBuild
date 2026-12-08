local AnvilLavaPool = {
	id = "AnvilLavaPool",
	name = "AnvilLavaPool",
	displayName = "Anvil & Lava Pool",
	description = "A stone pool of lava and an iron anvil to forge steel. Build it touching your Furnace to upgrade it to Tier 2: a second ingredient slot and Steel Ingots.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- Pool: two Half Stone rings, the lava sits in the 2x2 hole down to the ground.
	-- Anvil: a T of Iron Half Blocks (one foot, a bar of 3 on top along Z), one block away from the pool.
	blocks = {
		{ offset = Vector3.new(0, 0, 0), blockType = "HalfStone" }, -- Anchor block (pool corner)
		{ offset = Vector3.new(0, 0, 2), blockType = "HalfStone" }, -- pool, first layer (a ring)
		{ offset = Vector3.new(0, 0, 4), blockType = "HalfStone" },
		{ offset = Vector3.new(0, 0, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(2, 0, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(2, 0, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(4, 0, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(4, 0, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 0, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 0, 2), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 0, 4), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 0, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(0, 2, 0), blockType = "HalfStone" }, -- pool, second layer
		{ offset = Vector3.new(0, 2, 2), blockType = "HalfStone" },
		{ offset = Vector3.new(0, 2, 4), blockType = "HalfStone" },
		{ offset = Vector3.new(0, 2, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 2, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 2, 2), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 2, 4), blockType = "HalfStone" },
		{ offset = Vector3.new(6, 2, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(2, 2, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(4, 2, 0), blockType = "HalfStone" },
		{ offset = Vector3.new(2, 2, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(4, 2, 6), blockType = "HalfStone" },
		{ offset = Vector3.new(10, 0, 2), blockType = "IronHalfBlock" }, -- anvil foot
		{ offset = Vector3.new(10, 2, 0), blockType = "IronHalfBlock" }, -- anvil top
		{ offset = Vector3.new(10, 2, 2), blockType = "IronHalfBlock" },
		{ offset = Vector3.new(10, 2, 4), blockType = "IronHalfBlock" },
	},

	-- Item requirements (not blocks): left click the ghost while holding them to put them in
	items = {
		{ itemName = "LavaBucket", quantity = 4 },
	},

	-- Upgrade: must be placed touching a completed Furnace (BlueprintFootprint.FindUpgradeTarget)
	upgrade = { stationType = "Furnace", tier = 2 },

	modelPath = "ReplicatedStorage.Assets.Blueprints.AnvilLavaPool",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.AnvilLavaPool",
	completedItemName = "CompletedAnvilLavaPool",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 5,
}

return AnvilLavaPool
