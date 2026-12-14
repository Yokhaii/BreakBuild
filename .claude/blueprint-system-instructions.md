================================================================================
                    BLUEPRINT SYSTEM ARCHITECTURE
                    Break & Build - Roblox Game
================================================================================

This document explains how the blueprint system works in this project.
Read this to understand how blueprints are defined, placed, filled,
completed, and how they become functional crafting stations.

================================================================================
1. OVERVIEW
================================================================================

The blueprint system allows players to:
- Place ghost structure outlines in the BuildingArea
- Fill ghost slots with specific block types
- Complete blueprints to create functional crafting stations
- Break completed structures back into items

Blueprint lifecycle:
  1. Player equips Blueprint item → placement mode
  2. Ghost model placed in BuildingArea → UncompletedBlueprint
  3. Player fills slots with correct blocks → progress
  4. All slots filled → CompletedBlueprint (functional station)
  5. Station can be broken → returns Structure item

================================================================================
2. KEY FILES
================================================================================

SERVER:
  src/server/Services/BlueprintService.lua
    - PlaceBlueprint, PlaceStructure
    - OnBlockPlacedInBlueprint (checks if block fills a slot)
    - Blueprint completion and model swap
    - Load/save blueprints, crafting integration

  src/server/Classes/Blueprints/BaseBlueprint.lua
    - Server-side blueprint class
    - Ghost/completed model creation
    - Block filling logic and validation
    - Placement animation (wave effect)
    - Highlight proxy for transparent parts

  src/server/Classes/Blueprints/Workbench.lua (+ Furnace, StoneCutter, LogCutter)
    - Station-specific server behavior overrides

CLIENT:
  src/client/Controllers/BlueprintPlacementController.lua
    - Placement preview and validation
    - Raycast + grid snapping for blueprint position
    - Active blueprint management (visual state)

  src/client/Classes/Blueprints/BaseBlueprint.lua
    - Client-side blueprint class
    - Hover labels, wrong-block highlights
    - Crafting progress billboard
    - Flash effects for block placement

  src/client/Classes/Blueprints/Workbench.lua (+ Furnace, StoneCutter, LogCutter)
    - Station-specific client animations

  src/client/Modules/Synchronization/Blueprint.lua
    - Connects signals to Rodux store

SHARED:
  src/shared/Data/Blueprints/init.lua
    - Blueprint registry, GetBounds(), GetDefinition()

  src/shared/Data/Blueprints/Workbench.lua
  src/shared/Data/Blueprints/Furnace.lua
  src/shared/Data/Blueprints/StoneCutter.lua
  src/shared/Data/Blueprints/LogCutter.lua

================================================================================
3. BLUEPRINT DEFINITION FORMAT
================================================================================

{
  id = "Workbench",
  name = "Workbench",
  displayName = "Workbench",
  description = "Craft tools and equipment.",

  blocks = {
    { offset = Vector3.new(0, 0, 0), blockType = "SprucePlank" },  -- ANCHOR
    { offset = Vector3.new(0, 0, 6), blockType = "SprucePlank" },
    { offset = Vector3.new(6, 0, 0), blockType = "SprucePlank" },
    ...
  },

  items = {                           -- Optional: item requirements (section 19)
    { itemName = "Feather", quantity = 10 },
  },

  modelPath = "ReplicatedStorage.Assets.Blueprints.Workbench",
  completedModelPath = "ReplicatedStorage.Assets.CompletedBlueprints.Workbench",
  completedItemName = "CompletedWorkbench",
  clientClass = "Workbench",          -- Optional: custom client class
  serverClass = "Workbench",          -- Optional: custom server class
  maxQuantity = 1,                    -- Max per player
  requiredRebirth = 0,                -- Gate requirement
  ghostTransparency = 0.55,           -- Visual transparency of ghost
}

OFFSET SYSTEM:
  - The model's PrimaryPart = ANCHOR point
  - offset (0,0,0) = the anchor block itself
  - All other offsets are RELATIVE to the anchor's world position
  - Offsets can be NEGATIVE (blocks behind/below/left of anchor)
  - Supports MIXED BLOCK SIZES:
    - 4x4x4 blocks use even offsets (0, 2, 4, 6...)
    - 2x2x2 blocks use odd offsets (-1, -3, 1, 3...)

================================================================================
4. ALL CURRENT BLUEPRINTS
================================================================================

WORKBENCH:
  - 12 SprucePlank blocks (all 2x2x2, offset spacing of 6 studs)
  - Pattern: 4x1x3 arrangement

FURNACE:
  - 24 HalfStone blocks (all 2x2x2)
  - Pattern: rectangular enclosure

STONECUTTER:
  - 1 Stone (4x4x4) as anchor at (0,0,0)
  - 4 SprucePlank (2x2x2) at odd offsets like (-1,-1,-3)
  - Mixed block sizes example

LOGCUTTER:
  - 0 blocks (special case: always immediately complete)
  - Pre-completed structure, no filling required

BIRDNEST (passive, see section 16):
  - 3 Log (4x4x4) trunk + 16 SprucePlank (2x2x2) nest on top
  - + 10 Feather and 10 Stick put in by clicking the ghost (items, section 19)
  - No crafting: its bird brings back loot every 2 minutes

DRILLER (passive with fuel, see section 16):
  - Crane drill: HalfStone base ring + fire pit at the back, 4 Log mast, Stone counterweight,
    SprucePlank boom and strut, single IronHalfBlock rod from the ground through the boom tip
  - Anchor = a HalfStone corner of the base ring
  - Needs Coal once built (1 Coal = 15 min, up to 32): a find every 3 minutes, up to 50 stored

WINDMILL (passive generator, id "WindMill", see section 16):
  - 90 blocks: HalfStone base ring (5x5, corners cut), SprucePlank body + roof ridge, GlassHalfBlock
    windows, an IronHalfBlock shaft up the middle and axle to the front (-Z), plank sails (1 strip)
  - + 8 Wool and 4 Leather put in by clicking the ghost (items, section 19): the sail cloth + straps
  - Anchor = a HalfStone of the front wall. First source of Electricity, needs nothing to run:
    1 Electricity every 20 minutes (passive.interval 1200), tank of 3 (maxStored), click to collect
  - Client class WindMill: BirdNest billboard ("2/3 · 12:31", "3/3 · Full") + the WindMill_Sail*
    parts turn around the SailAxis attachment (its Z axis = the axle) while the tank has room


  - 28 SprucePlank (2x2x2) border with raised corners + 4 Dirt (4x4x4) plots
  - Anchor = the plank at the sign end; the field extends towards -Z
  - Plant seeds on the plots, harvest the grown crops

================================================================================
5. GetBounds() FUNCTION
================================================================================

Location: src/shared/Data/Blueprints/init.lua

Blueprints.GetBounds(definition) → (minOffset, maxOffset)

  - Iterates all blocks in definition.blocks
  - Finds min/max X, Y, Z across all offsets
  - Returns two Vector3 values representing bounding box
  - Used for placement validation (all blocks must fit in BuildingArea)

================================================================================
6. PLACEMENT FLOW (Client)
================================================================================

BlueprintPlacementController:

  1. Player equips Blueprint/Structure item
     → startPlacementMode(blueprintType, forStructure, structureItemName)

  2. Creates transparent preview model from modelPath
     - Blue highlight = valid position
     - Red highlight = invalid position

  3. Every RenderStepped:
     a. Raycast from mouse to BuildingArea surface
     b. Snap anchor position to grid:
        - 4x4x4 anchor → even grid (0, 2, 4, 6...)
        - 2x2x2 anchor → odd grid (1, 3, 5, 7...)
     c. Check ALL blocks fit in BuildingArea bounds (not just anchor)
     d. Update isValidPlacement flag and highlight color

  4. R (desktop) / HUD RotateButton (touch): turn the preview 90 degrees (section 22)

  5. On click (if valid):
     - For blueprints: BlueprintService:PlaceBlueprint(position, type, rotation)
     - For structures: BlueprintService:PlaceStructure(position, itemName, rotation)
     - On success: stop placement mode, unequip item

================================================================================
7. SERVER-SIDE BLUEPRINT CLASS
================================================================================

BaseBlueprint (Server) - Key Methods:

  FillBlock(offset, blockType, blockId) → (success, isCorrect)
    - Validates offset exists in definition
    - Validates slot not already filled
    - Records fill: { blockType, blockId }
    - Fires OnBlockFilled if correct type
    - Fires OnWrongBlock if incorrect type
    - Auto-checks IsComplete() after each fill
    - Sets CompletedAt = os.time() on completion

  RemoveFilledBlock(offset) → boolean
    - Removes a filled block from slot
    - If was complete → reverts: CompletedAt = 0, fires OnDestroyed

  CreateModel(buildingAreaOrigin) → Model
    - Clones ghost model from modelPath
    - Positions at: buildingAreaOrigin + self.RelativePosition
    - Applies ghost effect (transparency, non-collidable)
    - Creates highlight proxy (glass parts for outline rendering)
    - Adds metadata StringValues: BlueprintId, OwnerId, BlueprintType

  CreateCompletedModel(buildingAreaOrigin) → Model
    - Destroys ghost model
    - Clones from completedModelPath
    - Makes solid and collidable
    - Plays wave placement animation
    - Sets IsStructureComplete = true
    - Adds IsCompletedStructure BoolValue

  _CreateHighlightProxy(model) → Model
    - Creates glass-material parts matching visible parts
    - Required for Roblox Highlight on transparent objects
    - Adds permanent outline effect

  _PlayPlacementAnimation(model, center)
    - Parts offset upward (0.5 studs)
    - Animate back with bounce easing
    - Wave delay based on distance from center
    - Duration: 0.4 seconds

================================================================================
8. CLIENT-SIDE BLUEPRINT CLASS
================================================================================

BaseBlueprint (Client) - Key Methods:

  SetModel(model)
    - Stores reference to workspace model

  ShowHoverLabel(offset, buildingAreaOrigin)
    - Billboard above specific block: "Need: {requiredType}"
    - 150px wide, 40px tall, 50 stud max distance

  HideHoverLabel()
    - Destroys hover billboard

  CreateWrongBlockHighlight(blockModel, blockId)
    - Red outline on incorrectly placed block
    - Color: RGB(255, 50, 50)

  RemoveWrongBlockHighlight(blockId)
    - Removes specific wrong-block highlight

  UpdateVisuals()
    - Correct fills: Transparency = 1 (invisible, block shows through)
    - Wrong fills: Transparency = 0.5, red tint
    - Empty slots: Transparency = 0.6-0.7, blue tint

  FlashBlockSlot(offset, isCorrect)
    - 3 rapid flashes (green if correct, red if wrong)
    - Each flash: 0.1s color + 0.1s wait

  ShowCraftingProgress(progress, secsRemaining)
    - Progress billboard on structure (5.4 x 1.2 studs: time label on top,
      bar on the bottom 45%)
    - Shows fill bar and time label ("Xm:YYs" or "Ready!")
    - 60 stud max visible distance

  RefreshNameBillboard()
    - Name billboard (definition.displayName) on COMPLETED structures only
    - None on station upgrades (definition.upgrade: Tanning Rack, Anvil & Lava Pool,
      Hydraulic Press, Welding Station): only the Workbench / Furnace they upgrade is named
    - Enabled only while the local player is in the BuildingArea:
      BuildingController.BuildingAreaChanged -> BlueprintPlacementController
      calls RefreshNameBillboard on every active blueprint
    - Same adornee as the progress billboard (BillboardAttach > PrimaryPart),
      stacked right above it (NAME_BILLBOARD_OFFSET is derived from the
      progress billboard size), so the timer reads under the name
    - BlueprintCompleted is fired BEFORE the server builds the completed model:
      _WaitForCompletedModel polls the zone (up to 5s) for the model with
      BlueprintId + IsCompletedStructure

  HideCraftingProgress()
    - Destroys crafting billboard

  OnCrafting(progress) -- Override in subclasses
  OnCraftReceived()    -- Override in subclasses

================================================================================
9. BLOCK FILLING FLOW
================================================================================

When a player places a block in the BuildingArea:

  1. BuildingService:PlaceBlock() succeeds
  2. BuildingService checks if block position is inside any blueprint
  3. Calls BlueprintService:OnBlockPlacedInBlueprint(player, blockPos, blockType, blockId)
  4. BlueprintService finds which blueprint and which offset the block is at
  5. Calls blueprint:FillBlock(offset, blockType, blockId)
  6. Server fires BlueprintBlockFilled signal to client:
     (blueprintId, offset, blockType, isCorrect)
  7. Client updates visuals: flash + highlight update

GHOST REVEAL (shared BaseBlueprint:GetVisibleOffsetKeys, used by the server ghost model and the
client highlights; showAll = every slot, when no building block is held):
  - Nothing built yet: the anchor (0,0,0), plus the first block of each part that doesn't touch the
    anchor's part (lowest, closest to the anchor). "Touch" = a face, an edge or a corner
    (_BuildNeighborMap), so a ring with cut corners (Windmill base) is one part.
  - Once a block is built: every slot that can be built NOW, layer by layer:
      on the blueprint's ground level (bottom of its lowest block), or
      every blueprint block directly below it built, or
      hanging next to a built block: nothing below it, or a column below that never reaches the
      ground (the Windmill's bottom sail hangs from its hub, so the hub shows first)
  - Any slot can still be filled even when not shown (FillBlock doesn't check visibility).

WRONG BLOCKS:
  - Wrong type blocks still fill the slot
  - Blueprint won't complete until ALL slots have CORRECT types
  - Client shows red highlight on wrong blocks
  - Player must remove wrong block and place correct one

================================================================================
10. COMPLETION FLOW
================================================================================

  1. blueprint:FillBlock() detects IsComplete() == true
     (all offsets filled with correct blockType)
  2. Sets CompletedAt = os.time()
  3. Fires OnCompleted signal
  4. Server: All individual blocks removed (silent, no item return)
  5. Server: CreateCompletedModel() swaps ghost → solid
  6. Server: Fires BlueprintCompleted signal to all clients
  7. Client: Rodux updated (completeBlueprint action)
  8. Client: Wrong-block highlights cleared
  9. Structure is now functional (crafting station ready)
  10. Structure registered as breakable with BreakingService

================================================================================
11. PERSISTENCE
================================================================================

PlayerData.Blueprints:
  {
    HasReceivedLogCutter = false,
    PlacedBlueprints = { ... },
    NextBlueprintId = 1,
  }

SERIALIZED BLUEPRINT:
  {
    id = "blueprint_1",
    blueprintType = "Workbench",
    relativePosition = { x = 4, y = 0, z = 2 },
    rotation = 0,                      -- 0/90/180/270 around the anchor (section 22)
    ownerId = 12345678,
    completedAt = 1234567890,          -- os.time() or 0
    depositedItems = { Feather = 10 }, -- items put in (definition.items), section 19
    filledBlocks = {
      ["0,0,0"] = { blockType = "SprucePlank", blockId = "123_5" },
      ["0,0,6"] = { blockType = "SprucePlank", blockId = "123_6" },
      ...
    },
  }

ON PLAYER JOIN:
  BlueprintService:LoadPlayerBlueprints() recreates all ghost/completed models

ON PLAYER LEAVE:
  All blueprint models destroyed (data persists in PlayerData)

================================================================================
12. RODUX STATE
================================================================================

BlueprintReducer state:
  {
    AvailableBlueprints = {
      {
        Id = "Workbench",
        Name = "Workbench",
        Description = "...",
        Image = "rbxassetid://...",
        Materials = {
          { Type = "SprucePlank", Amount = 12 },
        },
        IsUnlocked = true,
        RequiredRebirth = 0,
        MaxQuantity = 1,
      },
      ...
    },
    PlacedBlueprints = {
      ["blueprint_1"] = {
        id = "blueprint_1",
        blueprintType = "Workbench",
        completedAt = 1234567890,
      },
      ...
    },
  }

NOTE: AvailableBlueprints only includes blueprints with blocks > 0
(LogCutter excluded since it has 0 blocks and is always complete)

BlueprintActions:
  - addBlueprint(blueprintData)
  - removeBlueprint(blueprintId)
  - completeBlueprint(blueprintId)

================================================================================
13. IN-WORLD METADATA
================================================================================

On ghost models:
  BlueprintId (StringValue)       -- Unique ID
  OwnerId (IntValue)              -- Player UserId
  BlueprintType (StringValue)     -- "Workbench", "Furnace", etc.

On completed models (additionally):
  IsCompletedStructure (BoolValue) = true

================================================================================
14. SIGNALS / EVENTS
================================================================================

BlueprintService → Client:
  - BlueprintPlaced(blueprintData)
  - BlueprintRemoved(blueprintId)
  - BlueprintBlockFilled(blueprintId, offset, blockType, isCorrect)
  - BlueprintBlockRemoved(blueprintId, offset)
  - BlueprintItemDeposited(blueprintId, itemName, depositedTotal)
  - BlueprintCompleted(blueprintId)
  - StructurePlaced(structureData)
  - CraftingProgressUpdated(blueprintId, progress, secsRemaining)
  - CraftingProgressCleared(blueprintId)

Server-Side Signals:
  blueprint.OnCompleted
  blueprint.OnDestroyed
  blueprint.OnBlockFilled(offset, blockType, blockId)
  blueprint.OnWrongBlock(offset, blockType, requiredType)

================================================================================
15. ADDING A NEW BLUEPRINT
================================================================================

To add a new blueprint/crafting station:

1. Create definition: src/shared/Data/Blueprints/NewStation.lua
   Follow format in section 3. Key decisions:
   - Choose blocks array (types and offsets)
   - Set maxQuantity (usually 1)

2. Register in src/shared/Data/Blueprints/init.lua
   - Add require and insert into definitions table

3. Create models in ReplicatedStorage:
   - Ghost model at Assets.Blueprints.NewStation
   - Completed model at Assets.CompletedBlueprints.NewStation
   - Model PrimaryPart = anchor position

4. Create items in src/shared/Data/Items/:
   - Blueprint item in Blueprints.lua (isBlueprintTool, blueprintType)
   - Structure item in Structures.lua (isStructure, blueprintType)

5. Add images in src/shared/Data/Images/:
   - Blueprint image in Blueprints.lua
   - Structure image in Structures.lua

6. Optional: Create custom server/client classes
   - src/server/Classes/Blueprints/NewStation.lua
   - src/client/Classes/Blueprints/NewStation.lua
   - Set clientClass/serverClass in definition

7. If it's a crafting station: Create recipe file and UI
   (See crafting-system-instructions.txt)

================================================================================
16. PASSIVE BLUEPRINTS
================================================================================

A blueprint with a `passive` table produces loot by itself once completed
(no UI, no session). Handled by src/server/Services/PassiveBlueprintService.lua.

  passive = {
    interval = 120,   -- seconds per trip (one loot roll per trip)
    maxStored = 10,   -- trips waiting in the structure; timer pauses when full
    loot = { { itemName = "WheatSeeds", weight = 35, min = 1, max = 3 }, ... },
  }

STORAGE:
  - Loot: PlayerData.PassiveBlueprints[blueprintType].Stored = { {itemName, quantity} }
  - PICKED UP = EMPTIED (every passive): when no structure of that type is placed anymore
    (hammer, broken), BlueprintChanged -> emptyPickedUpPassives gives back the stored loot
    (and fuel, see FUEL), dropped in front of the player if the inventory is full. Placed
    again, it always starts empty. Also run on join (LoadPlayerBlueprints ->
    EmptyPickedUpPassives) for loot left in older saves.
  - Timer: PlacedBlueprints[i].passiveLastRollAt (os.time()). Offline time counts
    on rejoin (capped by maxStored); time spent picked up does not.

FLOW:
  - Server ticks every 1s, rolls finished trips for loaded, completed blueprints
  - ItemsReturned(blueprintId, items, wasOffline, blueprintType) -> client text notification.
    The client reads the texts from the definition by blueprintType: the blueprint itself may
    not exist client side (hidden canvas, offline finds fired before the build is loaded)
  - StateUpdated(blueprintId, { stored, maxStored, interval, secsRemaining? })
    -> client class SetPassiveState -> crafting billboard reused as timer,
       label = capacity + timer ("3/10 · 1:24", "10/10 · Full")
  - Click on the structure (_OnInteract) -> PassiveBlueprintService:Collect
    -> InventoryService:AddItem per trip, stops at the first that does not fit

To add one: add `passive` to the definition + a client class with
SetPassiveState/_OnInteract (copy src/client/Classes/Blueprints/BirdNest.lua).
Notification texts: passive.foundText / offlineText ("Your Driller dug up %s!").

FUEL (passive.fuel, the Driller):
  fuel = { itemName = "Coal", secondsPerItem = 900, maxItems = 32 }
  - Produces only while it has fuel and room. Fuel left (seconds) is kept in
    PassiveBlueprints[blueprintType].FuelSeconds (with the loot); the current
    find's progress lives on the placed blueprint (passiveProgress + passiveUpdatedAt).
    Offline time counts, up to the fuel left. Full storage = paused, no fuel burned.
  - Picked up: besides the finds, floor(FuelSeconds / secondsPerItem) fuel items come back
    (the one burning is lost). Placed again, it starts empty.
  - Holding the fuel item, a click on the completed structure -> PassiveBlueprintService:AddFuel
    (ONE per click, refused at maxItems). Any other click collects. ControlHints "Add Coal".
  - State adds isRunning + fuel = { itemName, quantity, maxQuantity, secondsLeft }.
  - Client class src/client/Classes/Blueprints/Driller.lua:
      main billboard "12/50 · 2:31" / "No fuel" / "Full", stacked on top of the fuel billboard
        (_GetProgressBillboardAdornee override -> FuelBillboardAttach)
      fuel billboard (FuelBillboardAttach, next to the fire pit): fuel icon "3/32" + time left,
        "Add Coal!" when empty
      while running: the "Fire" part's emitters/light on (Furnace FX), parts named
        Driller_Rod* turn around their vertical axis (client CFrame, captured after the
        placement wave)
  - Completed model (3DModel/driller_blueprint.blend): invisible anchor HalfStone_Block +
    BillboardAttach + FuelBillboardAttach, Fire part cloned from the Furnace.

THE BIRD (server, src/server/Classes/Bird.lua):
  - BirdNest (server class) overrides CreateCompletedModel to spawn
    ReplicatedStorage.Assets.Bird in the nest (anchor + (0, 12, 0)), as a sibling
    of the nest model ("Bird_<blueprintId>"), and destroys it in DestroyModel.
  - Rig: Bird_Body (anchored root) + Motor6Ds Head/WingL/WingR/Tail, AnimationController.
  - Animations via Packages.Animation on the server (PlayAnimOnServer/StopAnimOnServer):
    Bird_Idle / Bird_Fly in Shared.AnimationDataFolder. Keyframes are generated by
    3DModel/bird_animations.py and uploaded with 3DModel/export_to_roblox.py.
  - Trips follow PassiveBlueprintService:GetState: after a rest in the nest it takes off,
    loops around the nest and flies away (hidden), then comes back so it lands when the
    trip's loot is rolled. It stays in the nest while the nest is full.

================================================================================
17. THE CHEST LID
================================================================================

The completed Chest (ReplicatedStorage.Assets.CompletedBlueprints.Chest, source
3DModel/chest_blueprint.blend) opens its lid while the player has it open.

  - Rig: Chest_Wood (body, anchored) --Motor6D "Lid"--> Chest_LidWood, on the back
    hinge axis. The other Chest_Lid* parts are welded to Chest_LidWood.
    AnimationController + Animator on the model.
  - BaseBlueprint:CreateCompletedModel anchors every part, so the Chest server class
    unanchors the Chest_Lid* parts once the placement wave is over
    (_PlayPlacementAnimation returns the wave duration).
  - ChestService:OpenChest -> chest:Open(), CloseChest -> chest:Close().
  - Animations via Packages.Animation on the server, in Shared.AnimationDataFolder:
    Chest_Open (once) + Chest_Opened (looped, Idle priority, holds the lid open
    under Chest_Open), Chest_Close (once). Keyframes are generated by
    3DModel/chest_animations.py and uploaded with 3DModel/export_to_roblox.py.

================================================================================
18. THE CROP FIELD
================================================================================

A blueprint with `plotBlockType` grows crops: every block of that type in its
blocks list is one plot (PlotIndex = order in the list). Handled by
src/server/Services/CropFieldService.lua. Crops are defined in
src/shared/Data/CropData.lua, keyed by seed item:

  WheatSeeds = {
    cropName = "Wheat", growTime = 60,              -- seconds, offline time counts
    stageModels = { "...Assets.Crops.WheatStage1", ..2, ..3 },  -- last = ripe
    harvest = { { itemName = "Wheat", quantity = 1 }, { itemName = "WheatSeeds", quantity = 1 } },
  }

  Wheat 60s | Carrot 120s | Melon 240s. Each harvest gives 1 crop + 1 seed back.
  Plot positions come from the definition's Dirt blocks (top surface = offset + 2).
  Seeds come from the BirdNest loot table.

STORAGE:
  PlayerData.CropFields[blueprintType].Plots[tostring(plotIndex)] = { seed, plantedAt }
  Kept when the field is picked up (like the Chest); crops keep growing meanwhile.

INTERACTION (client class src/client/Classes/Blueprints/CropField.lua):
  Left click / tap only. BuildingController calls blueprint:_OnInteract(player, screenPosition)
  on an owned completed structure (desktop click and touch tap).
  - Holding seeds + click on an empty plot -> CropFieldService:Plant(blueprintId, plotIndex)
    (uses one equipped seed).
  - Any other click -> CropFieldService:Harvest(blueprintId): every ripe plot.
  - Hover highlight: BuildingController asks blueprint:GetHoverHighlightAdornee(screenPosition)
    every frame (optional hook for any structure): Instance = outline only that part,
    false = no outline, nil = whole structure. CropField returns the plot under the
    cursor while seeds are held, the whole field otherwise.
  - Each planted plot shows "<Crop> · 1:23" / "<Crop> · Ready!" above it.

MODELS:
  - Completed model (3DModel/cropfield_blueprint.blend): stylized raised bed, invisible
    anchor plank "SprucePlank_Block" as PrimaryPart, BillboardAttach under it, one part
    per plot named CropField_Plot<n> (n = Dirt order in the definition) with its ridges
    (CropField_Plot<n>_Ridges) parented under it.
  - Server class src/server/Classes/Blueprints/CropField.lua tags the "_Plot<n>" parts of
    the completed model with a "PlotIndex" attribute and clones the current stage
    model (Assets.Crops.<Crop>Stage<n>, PrimaryPart "Root" = plot top centre) into the
    completed model. CropFieldService ticks every 1s -> field:SyncPlots(plots, now),
    which only swaps a model when its crop/stage changed.
  - Source: 3DModel/crops.blend (seeds, crops and the 9 stage models).

================================================================================
19. ITEM REQUIREMENTS (NOT BLOCKS)
================================================================================

A blueprint can also need items that are not blocks (BirdNest: 10 Feather +
10 Stick). Listed in the definition's `items`; the blueprint completes only
when every block slot is correct AND every item is in (shared IsComplete).

  - Player holds the item (hotbar, equipped) and left clicks / taps the ghost
    -> BlueprintService:DepositItem(blueprintId): takes ONE of the equipped item
       per click (10 clicks for 10 Feathers), refused once none is missing
       (GetMissingItemCount). Can complete the blueprint.
  - Stored in blueprint.DepositedItems = { [itemName] = quantity }, saved as
    PlacedBlueprints[i].depositedItems. Removing the ghost with the Hammer
    (RemoveUncompletedBlueprint) gives them back (dropped on the ground when
    the inventory is full).
  - FILLED BUCKETS (LavaBucket for the Anvil & Lava Pool): a deposit only takes the
    liquid, the slot becomes the emptyBucket (InventoryService:ReplaceEquippedItem).
    They are NOT given back when the ghost is removed: the player kept the bucket,
    so returning a LavaBucket would hand out a free IronBucket. The lava is lost.
    A filled bucket is in building mode (pour), but on a ghost that still needs it
    the click / tap deposits instead of pouring (canDepositInto, GetDepositTarget).
  - Client (BuildingController, outside building mode): the ghost is a target
    only while the equipped item is still needed (canDepositInto) -> outline
    + name billboard, ControlHints "Place" (GetDepositTarget). Built blocks
    cover the ghost, so aiming at a block that fills a ghost slot targets the
    ghost (getBlueprintModelFilledBy).
  - The ghost's requirements billboard and the Blueprint menu Materials list
    the items after the blocks ("Feather 3/10").

================================================================================
20. FOOTPRINT AND UPGRADE BLUEPRINTS
================================================================================

src/shared/Utils/BlueprintFootprint.lua is the one place that says where a blueprint
sits, used by the placement preview (client) and BlueprintService (server). Every function
takes the rotation right after the anchor (placed blueprints: blueprint.Rotation):
  - GetBlockBoxes / GetAABB: each block at its real size (SprucePlank 2x2x2, Stone 4x4x4)
  - Overlaps: AABB overlap, touching faces don't count (server hasCollision, and the
    preview turns red on overlap)
  - AreTouching: a block of A shares a face with a block of B
  - FindUpgradeTarget(definition, anchorRelative, rotation, blueprints): the ONE completed
    station an upgrade blueprint touches, or nil

UPGRADE BLUEPRINT (TanningRack): `upgrade = { stationType = "Workbench", tier = 2 }`.
  - It can only be placed touching a completed station of that type: the preview is
    GREEN there (HIGHLIGHT_UPGRADE_COLOR) and RED elsewhere; clicking a red spot shows
    "Place it touching your Workbench". PlaceBlueprint / PlaceStructure refuse it too
    ("Must touch your Workbench").
  - The station tier is computed from the touching upgrades (crafting doc, STATION TIERS).

ANVIL & LAVA POOL (Furnace Tier 2): `upgrade = { stationType = "Furnace", tier = 2 }`.
  - Pool: two rings of 12 HalfStone (4x4 outside), the lava sits in the 2x2 hole down to
    the ground. Anvil: a T of 4 IronHalfBlock (one foot, a bar of 3 on top along Z), one
    block away from the pool. Plus 4 LavaBucket deposited in the ghost (items).
  - The anvil doesn't touch the pool. Before anything is built the ghost shows the anchor and the
    first block of each part that doesn't touch the anchor's part (lowest, closest to the anchor):
    here the anvil foot (GHOST REVEAL, section 9).
  - Ghost: Assets.Blueprints.AnvilLavaPool (building-part clones + BillboardAttach).

HYDRAULIC PRESS (Workbench Tier 3): `upgrade = { stationType = "Workbench", tier = 3 }`.
  - 46 blocks: a 5x3 HalfConcrete base (anchor = a base corner), two IronHalfBlock pillars joined
    by an IronHalfBlock top bar with one more on top (the cylinder), a SteelHalfBlock rod and 3-wide
    press plate hanging from it, a 2x2x2 GlassHalfBlock tank one block away from the base and its
    IronHalfBlock pipe up and across to the top of the pillar. Plus 1 WaterBucket deposited (items):
    the water fills the tank, the player keeps the IronBucket.
  - Tier 3 only counts with the Tanning Rack (Tier 2) also touching the Workbench (GetStationTier).
  - Ghost: Assets.Blueprints.HydraulicPress (building-part clones + BillboardAttach (4, 14.5, 2)).

WELDING STATION (Furnace Tier 3): `upgrade = { stationType = "Furnace", tier = 3 }`.
  - 45 blocks, all 2x2x2: a welding table (two 2x2 HalfConcrete legs, one layer, anchor = a left leg
    corner, under a 6x2 IronHalfBlock top, 2 SteelHalfBlock work piece on it), an IronHalfBlock post
    behind the table bending forward over it with a SteelHalfBlock torch hanging from its end, and one
    block away two IronHalfBlock gas cylinders (3 tall, a gap between them) with SteelHalfBlock valves
    on a 1x3 HalfConcrete plinth, the back valve's IronHalfBlock hose running along to the post top.
    11 HalfConcrete, 29 IronHalfBlock, 5 SteelHalfBlock. No items.
  - Tier 3 only counts with the Anvil & Lava Pool (Tier 2) also touching the Furnace (GetStationTier).
  - Ghost: Assets.Blueprints.WeldingStation (building-part clones + BillboardAttach (7, 10.5, 2)).

WELDING STATION MODEL (3DModel/welding_station_blueprint.blend, asset WeldingStation_Blueprint):
  - The .blend holds the 45 ghost blocks as hidden Ref_Block_* cubes (Reference_WeldingStation_Root).
  - Completed model: invisible anchor "HalfConcrete_Block" (PrimaryPart, left leg corner) +
    BillboardAttach (7, 10.5, 2) + WeldGlow (5.2, 4.6, 0, orange PointLight, Range 7, Shadows on),
    15 MeshParts WeldingStation_<Part>. Body (Concrete, Iron (frame + gas cylinders), Plate) has
    structure studs (UV cube 3.0), details (IronDark, Steel, Brass, Hose, HotMetal, Flame, Gauge,
    Needle, Hazard, HazardDark, Mask, Visor) smaller studs (UV cube 1.0).
  - HotMetal (weld bead) and Flame (torch flame) are Neon, CastShadow off.
  - Part.Color = Blender linear color converted to sRGB (exports/weldingstation_colors.json, with
    the part centers used to place them, CFrame * Angles(0, pi, 0)).
  - Assets.Items.CompletedWeldingStation = the same model at scale 0.16, unanchored, welded to the
    anchor, no attachments / light. Icon: exports/icons/WeldingStation_icon.png (IconCam angle of the
    Hydraulic Press mirrored to the table's front, -Z), uploaded as 111686617588510.

WINDMILL MODEL (3DModel/windmill_blueprint.blend, asset WindMill_Blueprint):
  - The .blend holds the 90 ghost blocks as hidden Ref_Block_* cubes (Reference_WindMill_Root),
    1 Blender m = 1 stud, anchor block centered at the origin, Roblox (x, y, z) = Blender (x, z, -y).
  - Completed model: invisible anchor "HalfStone_Block" (PrimaryPart) + BillboardAttach (-2, 12.5, 4)
    + SailAxis (-2, 8, -4.9), 11 MeshParts WindMill_<Part>. Body (Stone, Wood, Gable, Roof) has
    structure studs (UV cube 3.0; the sloped Roof is projected along each slope), details (Door,
    Glass, Iron, Sail_Hub, Sail_Spars, Sail_Wool, Sail_Leather) smaller studs (UV cube 1.0).
  - WindMill_Glass: Transparency 0.5, CastShadow off. WindMill_Sail* parts: CanCollide off (they turn).
  - Part.Color = Blender linear color converted to sRGB (exports/windmill_colors.json).
  - Assets.Items.CompletedWindMill = the same model at scale 0.16, unanchored, welded to the anchor,
    no attachments. Icon: exports/icons/WindMill_icon.png (IconCam seen from the sails side).

ANVIL & LAVA POOL MODEL (3DModel/anvil_lava_pool_blueprint.blend, asset AnvilLavaPool_Blueprint):
  - Completed model: invisible anchor "HalfStone_Block" (PrimaryPart, pool corner) +
    BillboardAttach (5, 5, 3), 12 MeshParts AnvilLavaPool_<Part>. Body (Plinth, Stone,
    StoneDark, StoneLight, Lava, Iron, Steel) has structure studs (UV cube 3.0), details
    (LavaHot, LavaCrust, HotMetal, HammerHead, ToolWood) smaller studs (UV cube 1.0).
  - Lava, LavaHot and HotMetal are Neon. Lava has a PointLight (Attachment "LavaGlow" above
    the lava, Shadows on, Range 8) so the glow doesn't tint the outside walls.
  - Part.Color = Blender linear color converted to sRGB (exports/anvillavapool_colors.json).
  - Assets.Items.CompletedAnvilLavaPool = the same model at scale 0.16, unanchored, welded
    to the anchor, no BillboardAttach / light (like CompletedTanningRack).
  - Icons: AnvilLavaPoolBlueprint uses the shared blueprint icon (138694101145915), the structure
    icon is exports/icons/AnvilLavaPool_icon.png (IconCam in the .blend, same angle and sun as
    the Tanning Rack), uploaded as 92392251648479.

HYDRAULIC PRESS MODEL (3DModel/hydraulic_press_blueprint.blend, asset HydraulicPress_Blueprint):
  - The .blend holds the 46 ghost blocks as hidden Ref_Block_* cubes (Reference_HydraulicPress_Root).
  - Completed model: invisible anchor "HalfConcrete_Block" (PrimaryPart, base corner) +
    BillboardAttach (4, 14.5, 2), 12 MeshParts HydraulicPress_<Part>. Body (Plinth, Concrete, Iron,
    Steel) has structure studs (UV cube 3.0), details (IronDark, SteelLight, Hazard, HazardDark,
    Gauge, Needle, Glass, Water) smaller studs (UV cube 1.0).
  - HydraulicPress_Glass: Transparency 0.5, CastShadow off. HydraulicPress_Water: Glass material,
    Transparency 0.3, CastShadow off, color of Assets.BuildingParts.Water (13, 105, 172).
  - Part.Color = Blender linear color converted to sRGB (exports/hydraulicpress_colors.json, with
    the part centers used to place them, CFrame * Angles(0, pi, 0)).
  - Assets.Items.CompletedHydraulicPress = the same model at scale 0.16, unanchored, welded to the
    anchor, no BillboardAttach. Icon: exports/icons/HydraulicPress_icon.png (IconCam in the .blend,
    same angle and sun as the Anvil & Lava Pool), uploaded as 99564297681398.

TANNING RACK MODEL (3DModel/tanningrack_blueprint.blend, asset TanningRack_Blueprint):
  - Completed model: invisible anchor "SprucePlank_Block" (PrimaryPart, bottom of the left
    post) + BillboardAttach (4, 8.5, 0), 11 MeshParts TanningRack_<Part>. Frame wood
    (Wood/WoodDark) has structure studs (UV cube 3.0), details (Hide, Spots, Rope, Iron,
    Blade, ToolWood, Bucket, MalletHandle, Liquid) smaller studs (UV cube 1.0).
  - Part.Color = Blender linear color converted to sRGB (same as the Driller).
  - Assets.Items.CompletedTanningRack = the same model at scale 0.16, unanchored, welded
    to the anchor (like CompletedDriller). Icon: exports/icons/TanningRack_icon.png.

================================================================================
21. GETTING BLUEPRINTS, LIMITS (rules)
================================================================================

  - Blueprint and Structure items are NEVER in the shop (bought or sold) and NEVER
    dropable. ShopData refuses both types even if a price entry is added
    (NEVER_IN_SHOP); every blueprint/structure item has dropable = false.
  - The Blueprint menu GET calls BlueprintService:GetBlueprintItem(blueprintType) ->
    GiveBlueprint: only a defined, placeable (blocks > 0), unlocked (requiredRebirth 0)
    blueprint, refused when the player already holds that blueprint item or already
    has maxQuantity placed ("You already have a Workbench"). The client shows the reason.
    There is no open client AddItem remote (only the dev-only AddItemAdmin).
  - maxQuantity counts placed ghosts + completed structures on EVERY canvas (building doc
    section 14) and is checked by PlaceBlueprint AND PlaceStructure (placing a structure item).

================================================================================
22. ROTATION
================================================================================

A blueprint / structure turns around its ANCHOR block (the model's PrimaryPart), on Y only,
by 90 degree steps, always the same way (clockwise seen from above): rotation 0/90/180/270.
Chosen while placing, saved with the blueprint, never changed afterwards (pick it up with
the Hammer and place it again to turn it).

src/shared/Utils/BlueprintRotation.lua:
  RotateOffset / UnrotateOffset (whole-number swaps, exact on the grid), ToCFrame, Next,
  Normalize (nil = 0: saves from before rotation), IsValid (server check on client input)

RULE: definition offsets and filled-slot keys ("x,y,z") stay UNROTATED. Only positions in
the BuildingArea are rotated. Never write `RelativePosition + blockReq.offset`; use:
  blueprint:RotateOffset(offset) / :UnrotateOffset(offset) / :OffsetToWorld(offset, origin)
  blueprint:GetAnchorCFrame(origin)  -- PivotTo / SetPrimaryPartCFrame of its models
  BlueprintFootprint.* (rotation argument) for boxes, overlap, touching, upgrades
  World -> slot: BlueprintService:GetBlueprintAtPosition unrotates the offset

Every block is a cube and a 90 degree turn only swaps X/Z, so block sizes and the odd/even
grid snapping never change. Things inside the models (billboards, Fire, Chest lid, Driller
rod) turn with them; the CropField crops and the BirdNest bird are placed from
GetAnchorCFrame so they turn too.

CLIENT (BlueprintPlacementController): currentRotation, back to 0 for every placement.
  R (KeybindController "RotateBlueprint", only in placement mode) or
  BlueprintPlacementController:RotatePlacement() (touch RotateButton) -> Next rotation.
  Desktop re-validates on the next frame; a touch preview is re-validated where it is.
  UIReducer.IsPlacingBlueprint (setPlacingBlueprint) drives the ControlHints "Rotate [R]"
  row and the HUD RotateButton (touch only, just left of Roblox's jump button).
SERVER: PlaceBlueprint / PlaceStructure / ValidateBlueprintPlacement(position, type, rotation)
  refuse anything but 0/90/180/270 ("Invalid rotation"); nil = 0.

================================================================================
END OF DOCUMENT
================================================================================
