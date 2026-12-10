local WindMill = {
	id = "WindMill",
	name = "WindMill",
	displayName = "Windmill",
	description = "Your first source of Electricity. The wind turns its sails: every 20 minutes it makes 1 Electricity, up to 3 stored in its tank. It needs nothing to run. Click it to collect the Electricity.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- Mixed block sizes: 4x4x4 slots use even offsets, 2x2x2 slots use odd offsets
	blocks = {
		{ offset = Vector3.new(-6, 0, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-6, 0, 4), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-6, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-4, 0, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-4, 0, 8), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-2, 0, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-2, 0, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 0, 8), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 0, 0), blockType = "HalfStone" }, -- Anchor block (2x2x2)
		{ offset = Vector3.new(0, 0, 8), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 0, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 0, 4), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-6, 2, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-6, 2, 4), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-6, 2, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-4, 2, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-4, 2, 8), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-2, 2, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 2, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 2, 8), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(0, 2, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 2, 8), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 2, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 2, 4), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(2, 2, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(-6, 4, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-6, 4, 4), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-6, 4, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 4, 0), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-4, 4, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 4, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 4, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 4, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 4, 8), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(0, 4, 0), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(0, 4, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 4, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 4, 4), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(2, 4, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-6, 6, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-6, 6, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-6, 6, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 6, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 6, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 6, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 6, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 6, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 6, 8), blockType = "GlassHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(0, 6, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 6, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 6, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 6, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 6, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 6, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 6, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 6, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-6, 8, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-4, 8, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, -4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, -2), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, 0), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, 2), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 8, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 8, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 8, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, -4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, 0), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 10, 8), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 12, -4), blockType = "SprucePlank" }, -- 2x2x2
	},

	-- Item requirements (not blocks): put in by clicking the ghost while holding them.
	-- They show on the completed sails: Wool = sail cloth, Leather = straps
	items = {
		{ itemName = "Wool", quantity = 8 },
		{ itemName = "Leather", quantity = 4 },
	},

	modelPath = "ReplicatedStorage.Assets.Blueprints.WindMill",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.WindMill",
	completedItemName = "CompletedWindMill",
	clientClass = "WindMill",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 999, -- position in the Blueprint menu

	-- Passive production (handled by PassiveBlueprintService): needs nothing to run
	passive = {
		interval = 1200, -- seconds per Electricity (20 minutes)
		maxStored = 3, -- the tank: production stops while it is full
		foundText = "Your Windmill made %s!",
		offlineText = "While you were away, your Windmill made %s!",
		loot = {
			{ itemName = "Electricity", weight = 1 },
		},
	},
}

return WindMill