local Driller = {
	id = "Driller",
	name = "Driller",
	displayName = "Driller",
	description = "A crane drill that digs deep under your base. Once built, put Coal in it: each Coal keeps it drilling for 15 minutes (up to 32 Coal, 8 hours). Every 3 minutes it brings up a find: stone, iron ore, coal, and sometimes raw gold or diamond. Up to 50 finds wait in the Driller, click it to collect them.",

	-- Block requirements: offset is relative to anchor (PrimaryPart position)
	-- Mixed block sizes: 4x4x4 slots use even offsets, 2x2x2 slots use odd offsets
	blocks = {
		{ offset = Vector3.new(0, 0, 0), blockType = "HalfStone" }, -- Anchor block (2x2x2)
		{ offset = Vector3.new(0, 0, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 0, 4), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 0, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(2, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(4, 0, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(4, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(6, 0, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(6, 0, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(6, 0, 4), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(6, 0, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(12, 0, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(3, 1, 3), blockType = "Log" }, -- 4x4x4
		{ offset = Vector3.new(0, 2, 0), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 2, 6), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(12, 2, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(0, 4, 2), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(0, 4, 4), blockType = "HalfStone" }, -- 2x2x2
		{ offset = Vector3.new(12, 4, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(3, 5, 3), blockType = "Log" }, -- 4x4x4
		{ offset = Vector3.new(12, 6, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(12, 8, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(3, 9, 3), blockType = "Log" }, -- 4x4x4
		{ offset = Vector3.new(12, 10, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(6, 12, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(6, 12, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(12, 12, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-1, 13, 3), blockType = "Stone" }, -- 4x4x4
		{ offset = Vector3.new(3, 13, 3), blockType = "Log" }, -- 4x4x4
		{ offset = Vector3.new(8, 14, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(8, 14, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(12, 14, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(-2, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(-2, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(0, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(2, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(4, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(4, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(6, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(6, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(8, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(8, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(10, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(10, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(12, 16, 2), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(12, 16, 4), blockType = "IronHalfBlock" }, -- 2x2x2
		{ offset = Vector3.new(12, 16, 6), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(14, 16, 4), blockType = "SprucePlank" }, -- 2x2x2
		{ offset = Vector3.new(12, 18, 4), blockType = "IronHalfBlock" }, -- 2x2x2
	},

	modelPath = "ReplicatedStorage.Assets.Blueprints.Driller",
	completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.Driller",
	completedItemName = "CompletedDriller",
	clientClass = "Driller",
	serverClass = "Driller",
	maxQuantity = 1,
	requiredRebirth = 0,
	order = 999, -- position in the Blueprint menu

	-- Passive production (handled by PassiveBlueprintService), only while it burns fuel
	passive = {
		interval = 180, -- seconds of drilling per find
		maxStored = 50, -- finds waiting in the Driller before it stops
		emptyOnPickup = true, -- picked up / broken: gives back its finds and unburned fuel
		-- Held fuel item put in by clicking the completed Driller, one per click
		fuel = {
			itemName = "Coal",
			secondsPerItem = 900, -- 15 minutes of drilling per Coal
			maxItems = 32, -- 8 hours
		},
		foundText = "Your Driller dug up %s!",
		offlineText = "While you were away, your Driller dug up %s!",
		-- One entry is rolled per find (weights are relative). min/max = quantity range (default 1)
		loot = {
			{ itemName = "Stone", weight = 45, min = 1, max = 3 },
			{ itemName = "IronOre", weight = 25, min = 1, max = 2 },
			{ itemName = "Coal", weight = 15 },
			{ itemName = "RawGold", weight = 10 },
			{ itemName = "RawDiamond", weight = 5 },
		},
	},
}

return Driller
