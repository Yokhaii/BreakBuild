return {
	TemplateData = 1,

	Dollars = 0,

	-- Inventory System (Unified Hotbar)
	Inventory = {
		-- Hotbar: 7 slots for any non-Ore item (tools, blocks, blueprints, structures)
		Hotbar = {
			-- Each slot: {id: string, itemName: string, quantity: number} or nil
		},

		-- Backpack: Expandable array of items
		Backpack = {
			-- Array of items: {id: string, itemName: string, quantity: number}
		},

		-- Currently equipped slot (nil, 0 for Hammer, or 1-7)
		EquippedSlot = nil,

		-- Next unique ID counter for items
		NextItemId = 1,
	},

	-- Building System
	Building = {
		-- Array of placed blocks
		PlacedBlocks = {
			-- Each block: {
			--   id: string,
			--   itemName: string,
			--   relativePosition: {x: number, y: number, z: number}, -- Relative to BuildingArea origin
			--   size: {x: number, y: number, z: number},
			--   buildingAreaId: string -- Player's BuildingArea identifier (UserId)
			--   canvas: number -- Canvas of the zone it is on (CanvasService, nil = 1)
			-- }
		},

		-- Next unique ID counter for blocks
		NextBlockId = 1,

		-- BuildingArea identifier for this player (defaults to UserId)
		BuildingAreaId = nil,
	},

	-- Canvases: the building layouts of the zone (see CanvasService)
	Canvas = {
		-- Canvas shown in the zone (the others keep running, hidden)
		Active = 1,
		-- Canvases owned (progression / Robux); CanvasConfig.StartingCanvases is the minimum
		Unlocked = 1,
	},

	-- Crafting System
	Crafting = {
		-- Station crafts (see CraftingService "Station Crafting"), keyed by station blueprintId:
		-- ActiveCrafts[blueprintId] = {
		--   recipeId, quantity,
		--   doneUnits:      number (units already in the output slot)
		--   unitStartedAt:  number? (os.time() the current unit started, nil while paused)
		-- }
		ActiveCrafts = {},
		-- Outputs[blueprintId] = { itemName, quantity } results waiting in the station's output slot
		Outputs = {},
		-- Fuels[blueprintId] = { itemName, quantity } fuel left in the station's fuel slot (Furnace)
		Fuels = {},
		-- Legacy single craft (older saves), moved into ActiveCrafts on load
		ActiveCraft = {},
	},

	-- Blueprint System
	Blueprints = {
		-- Array of placed blueprints in BuildingArea
		PlacedBlueprints = {
			-- Each blueprint: {
			--   id: string,
			--   blueprintType: string (e.g., "Workbench", "Furnace"),
			--   relativePosition: {x: number, y: number, z: number}, -- Relative to BuildingArea origin
			--   rotation: number (0, 90, 180, 270 degrees),
			--   ownerId: number (player UserId),
			--   canvas: number (canvas of the zone it is on, CanvasService, nil = 1),
			--   completedAt: number (os.time() when completed, or 0 if not completed),
			--   filledBlocks: {
			--     -- Keyed by offset string "x,y,z"
			--     ["0,0,0"] = { blockType = "SprucePlank", blockId = "abc123" },
			--   },
			-- }
		},

		-- Next unique ID counter for blueprints
		NextBlueprintId = 1,
	},

	-- Legacy tutorial progress, only read once to migrate into Objectives
	Tutorial = {
		CurrentTask = 0,
		Completed = false,
	},

	-- Objective System (see ObjectiveData)
	Objectives = {
		-- Index into ObjectiveData.Main of the current (first not completed) main objective
		-- (0 = not decided yet, set on first load; > #Main once the chain is finished)
		MainIndex = 0,
		-- Counter progress of active objectives: { [objectiveId]: number }
		Progress = {},
		-- Completed objectives (goal met): { [objectiveId]: true }
		Completed = {},
		-- Objectives whose reward was claimed: { [objectiveId]: true }
		Claimed = {},
		-- Side objectives pinned to the HUD (array of ids, max ObjectiveData.MaxPinned)
		Pinned = {},
		-- Side objectives already auto-pinned once: { [objectiveId]: true }
		AutoPinned = {},
		-- Tutorial guidance turned off by the player (the tutorial objectives stay in the chain)
		TutorialSkipped = false,
	},

	-- Settings menu (see AudioService)
	Settings = {
		Sound = {
			-- Volume per sound module category, 0-100
			Volumes = { MUSIC = 50, UI = 50, MISC = 50 },
			-- Music turned off from the Settings music player
			MusicMuted = false,
		},
	},

	-- Chest System
	Chest = {
		-- Items persisted across all chest placements: array of { id, itemName, quantity }
		Items = {},
	},

	-- Passive blueprints (BirdNest...): loot waiting to be collected, keyed by blueprintType.
	-- [blueprintType] = { Stored = { { itemName, quantity }, ... }, FuelSeconds? }  (one entry per trip)
	-- FuelSeconds: fuel left in a fuel passive (Driller), in seconds of production.
	-- Persisted across placements, like the Chest. The production timer itself lives on
	-- each placed blueprint (PlacedBlueprints[i].passiveLastRollAt, or passiveProgress +
	-- passiveUpdatedAt for fuel passives).
	PassiveBlueprints = {},

	-- Crop fields: what grows on each plot, keyed by blueprintType (see CropFieldService).
	-- [blueprintType] = { Plots = { [plotIndex as string] = { seed, plantedAt } } }
	-- Persisted across placements, like the Chest: crops keep growing while picked up.
	CropFields = {},

	-- Tree System
	Tree = {
		-- Currently selected tree type
		SelectedTreeType = "Spruce",

		-- Tree state
		-- nil = no tree ever spawned
		-- "spawning" = tree is spawning (check SpawnedAt + spawnTime)
		-- "spawned" = tree is fully spawned and can be interacted with
		-- "respawning" = tree is respawning after being fully/partially broken
		State = nil,

		-- Timestamp when tree started spawning (os.time())
		SpawnStartedAt = 0,

		-- Timestamp when respawn started (os.time()), 0 if not respawning
		RespawnStartedAt = 0,

		-- Duration for current respawn (seconds), calculated based on full/partial break
		RespawnDuration = 0,

		-- Array of broken log names/indices
		-- Example: {"Log_1", "Log_3"} means Log_1 and Log_3 are broken
		BrokenLogs = {},

		-- Total number of logs in the current tree (set when tree spawns)
		TotalLogs = 0,
	},
}
