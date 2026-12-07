local TanningRack = {
	id = "TanningRack",
	name = "TanningRack",
	displayName = "Tanning Rack",
	description = "A wooden frame to stretch and dry cow hides. Build it touching your Workbench to upgrade it to Tier 2: a third ingredient slot, iron tools and parts, and Leather from CowSkin.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- A standing frame along X: two posts, a top bar and a bottom bar, two feet under each post.
	-- The hide (CowSkin items) hangs in the 6x4 opening.
	blocks = {
		{ offset = Vector3.new(0, 0, 0), blockType = "SprucePlank" }, -- Anchor block (left post, bottom)
		{ offset = Vector3.new(0, 2, 0), blockType = "SprucePlank" }, -- left post
		{ offset = Vector3.new(0, 4, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(0, 6, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(8, 0, 0), blockType = "SprucePlank" }, -- right post
		{ offset = Vector3.new(8, 2, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(8, 4, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(8, 6, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(2, 6, 0), blockType = "SprucePlank" }, -- top bar
		{ offset = Vector3.new(4, 6, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(6, 6, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(2, 0, 0), blockType = "SprucePlank" }, -- bottom bar
		{ offset = Vector3.new(4, 0, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(6, 0, 0), blockType = "SprucePlank" },
		{ offset = Vector3.new(0, 0, -2), blockType = "SprucePlank" }, -- feet
		{ offset = Vector3.new(0, 0, 2), blockType = "SprucePlank" },
		{ offset = Vector3.new(8, 0, -2), blockType = "SprucePlank" },
		{ offset = Vector3.new(8, 0, 2), blockType = "SprucePlank" },
	},

	-- Item requirements (not blocks): left click the ghost while holding them to put them in
	items = {
		{ itemName = "CowSkin", quantity = 10 },
	},

	-- Upgrade: must be placed touching a completed Workbench (BlueprintFootprint.FindUpgradeTarget)
	upgrade = { stationType = "Workbench", tier = 2 },

	modelPath = "ReplicatedStorage.Assets.Blueprints.TanningRack",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.TanningRack",
	completedItemName = "CompletedTanningRack",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 4,
}

return TanningRack
