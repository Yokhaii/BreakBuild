================================================================================
                    INVENTORY & ITEMS SYSTEM ARCHITECTURE
                    Break & Build - Roblox Game
================================================================================

This document explains how the inventory system and item instantiation work.
Read this to understand how items are defined, stored, moved, equipped,
and persisted.

================================================================================
1. OVERVIEW
================================================================================

The inventory system manages:
- Item definitions (types, properties, models)
- Storage (7 hotbar slots + 21 backpack slots = 28 total)
- Stacking (stackable items combine; tools with durability only while at full durability)
- Equipping (hold items in hand with welded models)
- Dropping (toss items in the world, anyone walking over them picks them up)
- Persistence (ProfileService saves/loads)
- Client sync (server → Rodux via signals)

================================================================================
2. KEY FILES
================================================================================

SERVER:
  src/server/Services/InventoryService.lua
    - AddItem, RemoveItem, MoveHotbarSlot, MoveToHotbar, MoveToBackpack
    - EquipItem, UnequipItem, DropEquippedItem, DropItem, CanAddItem
    - Serialization and sync to client
    - Migrations and cleanup on load

  src/server/Services/DroppedItemService.lua
    - Dropped items in the world: toss, landing, pickup, despawn

  src/server/Services/DataService.lua
    - ProfileService integration
    - LoadData, SaveData, GetData
    - Profile locking and reconciliation

  src/server/Constants/DataTemplate.lua
    - New player data structure template

CLIENT:
  src/client/Controllers/InventoryController.lua
    - Keybind handling (1-7, B, H, G)
    - Drag-and-drop with drop zone registry
    - Backpack toggle, hammer equip

  src/client/Modules/Synchronization/Inventory.lua
    - Converts server signals to Rodux dispatches
    - String-key to numeric-key conversion

  src/client/Controllers/DroppedItemController.lua
    - Animates dropped items: toss arc, then hover (bob) + spin

  src/client/Roact/Components/Global/DropAmountPrompt/
    - "Drop how many?" panel (touch), state in DropPromptReducer

SHARED:
  src/shared/Data/Items/init.lua       -- Central registry
  src/shared/Data/Items/Blocks.lua     -- Block items
  src/shared/Data/Items/Ores.lua       -- Ore/material items
  src/shared/Data/Items/Tools.lua      -- Tool items
  src/shared/Data/Items/Blueprints.lua -- Blueprint items
  src/shared/Data/Items/Structures.lua -- Completed structure items
  src/shared/Data/Items/Seeds.lua      -- Seed items (planted on the CropField)
  src/shared/Data/Items/Crops.lua      -- Crop items (harvested from the CropField)
  src/shared/Data/Items/MobDrops.lua   -- Mob drop items (given when a mob is killed)
  src/shared/Data/Items/Food.lua       -- Food items (cooked / baked / cut, and their Golden versions)
  src/shared/Utils/ItemCategorization.lua -- Hotbar vs backpack routing
  src/shared/Config/DroppedItemConfig.lua -- Drop/pickup/hover tuning

================================================================================
3. ITEM DEFINITION FORMAT
================================================================================

BASE PROPERTIES (all items):
  {
    name = "ItemName",              -- Internal identifier (unique)
    displayName = "Display Name",   -- UI display text
    type = "Block",                 -- Category: Block/Ore/Tool/Blueprint/Structure
    stackable = true,               -- Can items combine in one slot
    maxStack = 64,                  -- Max quantity per stack
    dropable = true,                -- Can be dropped (false: Hammer, Bedrock, ore blocks,
                                    --  Blueprints, Structures)
    description = "...",            -- Tooltip text
    modelPath = "Assets.Items.X",   -- Dot-path to model in ReplicatedStorage
  }

BLOCK-SPECIFIC:
  {
    type = "Block",
    blockSize = Vector3.new(4, 4, 4),  -- Or (2, 2, 2) for half-blocks
    buildingPartPath = "Assets.BuildingBlocks.SandBlock",  -- Clone for placement
  }

TOOL-SPECIFIC (Breaking Tools):
  {
    type = "Tool",
    stackable = true,              -- Tools with maxDurability: stack only at full durability
    maxStack = 16,                 --  (others, e.g. Hammer / buckets: stackable false, maxStack 1)
    isBreakingTool = true,
    breakSpeed = 1.0,              -- Multiplier (higher = faster)
    toolTier = "Wood",             -- Hand/Wood/Stone/Iron/Gold/Diamond
    canBreakAll = false,           -- Bypass tier check if true
    maxDurability = 20,            -- Uses (completed breaks) before the tool is destroyed
                                   -- (Wood 20, Stone 100, Iron 200, Steel 500, Diamond 1000;
                                   --  nil = unbreakable: Hammer, DevPickaxe)
  }

TOOL-SPECIFIC (Combat, see combat-system-instructions.md):
  {
    type = "Tool",
    isCombatTool = true,
    damage = 10,                   -- Health removed per hit
    attackSpeed = 1.0,             -- Cooldown = CombatConfig.BaseAttackCooldown / attackSpeed
    maxDurability = 20,            -- Hits on mobs before the sword is destroyed
                                   -- (Wood 20, Stone 100, Iron 200, Steel 500, Diamond 1000)
  }

TOOL-SPECIFIC (Hammer):
  {
    type = "Tool",
    isRemovalTool = true,
    dropable = false,              -- Cannot be dropped
  }

BLUEPRINT-SPECIFIC:
  {
    type = "Blueprint",
    stackable = false,
    isBlueprintTool = true,
    blueprintType = "Workbench",   -- Links to blueprint definition
  }

STRUCTURE-SPECIFIC:
  {
    type = "Structure",
    isStructure = true,
    blueprintType = "Workbench",   -- Links back to blueprint
    placementModelPath = "Assets.CompletedBlueprints.Workbench",
  }

================================================================================
4. ALL CURRENT ITEMS
================================================================================

BLOCKS:
  Dirt (4x4x4) | Grass (4x4x4) | Stone (4x4x4) | Sand (4x4x4)
  Log (4x4x4) | SprucePlank (2x2x2) | HalfStone (2x2x2) | IronHalfBlock (2x2x2) | Bedrock (4x4x4)
  SteelHalfBlock / DiamondHalfBlock (2x2x2) | Concrete (4x4x4) | HalfConcrete (2x2x2): plain Parts like IronHalfBlock
  (DiamondHalfBlock = IronHalfBlock in cyan 89,221,237; icon 3DModel/diamond_half_block.blend),
  icons from 3DModel/steel_half_block.blend, concrete_block.blend, half_concrete_block.blend
  GlassHalfBlock (2x2x2): semi-transparent (Plastic, Transparency 0.5, CastShadow off, NOT the
  Glass material). Icon: 3DModel/glass_half_block.blend + 3DModel/make_glass_icon.py (see-through, outline only around it
  + white shine streaks)
  Water / Lava (4x4x4, isLiquid): never in the inventory, carried in a bucket
  (building-system-instructions.md section 13)

ORES:
  StoneShard | Stick | IronOre | RawGold | RawDiamond | IronIngot | SteelIngot | GoldIngot
  Diamond | CarbonFiber | CarbonFiberStick | UraniumOre | UraniumIngot (Tier 3 Furnace materials;
  3DModel/tier3_items.blend. UraniumOre / UraniumIngot are the Raw Diamond / Steel Ingot models in green.
  UraniumOre has no source yet)
  Leather (crafted: 2 CowSkin at a Tier 2 Workbench; 3DModel/leather.blend)
  Electricity (only from generators: the Windmill; 3DModel/electricity.blend, held like Coal)
  All stackable (max 64)

TOOLS (Breaking):
  WoodenPickaxe (speed 1.0, tier Wood)
  StonePickaxe (speed 1.5, tier Stone)
  IronPickaxe (speed 2.0, tier Iron)
  SteelPickaxe (speed 2.5, tier Steel)
  DiamondPickaxe (speed 3.5, tier Diamond)
  WoodenAxe / StoneAxe / IronAxe / SteelAxe / DiamondAxe
  WoodenShovel / StoneShovel / IronShovel / SteelShovel / DiamondShovel
  Diamond tools: the Steel tool models (same meshes and grip) with a diamond head and a carbon fiber
  handle + a _Weave MeshPart (grey bands) welded to the Handle. 3DModel/tier3_items.blend

TOOLS (Combat):
  WoodenSword (1.75 dmg) / StoneSword (2.5) / IronSword (3.5) / SteelSword (5) / DiamondSword (7)

TOOLS (Special):
  Hammer (slot 0, removal tool, non-droppable)
  IronBucket (bucketFills) / WaterBucket / LavaBucket (liquidBlock): scoop and pour liquids.
  InventoryService:ReplaceEquippedItem(player, itemName) swaps the bucket in its slot.

SEEDS (type "Seed", hotbar, see CropData):
  WheatSeeds | CarrotSeeds | MelonSeeds

CROPS (type "Crop", backpack like ores):
  Wheat | Carrot | Melon

MOB DROPS (type "MobDrop", backpack like ores, see MobData drops):
  Steak | CowSkin (Cow) | Wool | SheepMeat (Sheep) | Feather | RawChicken (Chicken)

FOOD (type "Food", backpack, no use yet: sold in the shop, see ShopData):
  CookedSteak (Steak) | CookedMutton (SheepMeat) | CookedChicken (RawChicken)  (Furnace)
  Bread (3 Wheat, Furnace) | MelonSlice (1 Melon -> 4, backpack). Carrot (a Crop) counts as food.
  Golden<Food>: any food + 1 GoldIngot in a Tier 2 Furnace, sells for twice the food:
  GoldenBread | GoldenMelonSlice | GoldenCarrot | GoldenCookedSteak | GoldenCookedMutton |
  GoldenCookedChicken. Models: the food's Tool cloned, parts recolored in 3 gold shades
  (dark 184,124,16 / mid 222,160,28 / light 252,205,62, from the GoldIngot).
  3DModel/food.blend: Bread, MelonSlice and the golden copies (icon renders; golden icons
  rendered with the Standard view transform, the others AgX like the existing icons).

BLUEPRINTS:
  WorkbenchBlueprint | FurnaceBlueprint | StoneCutterBlueprint | ... | WindMillBlueprint

STRUCTURES:
  CompletedWorkbench | CompletedFurnace | CompletedStoneCutter | CompletedLogCutter | ... | CompletedWindMill

================================================================================
5. INVENTORY DATA STRUCTURE
================================================================================

IN-MEMORY (PlayerData.Inventory):
  {
    Hotbar = {
      [1] = { id = "123_1", itemName = "WoodenPickaxe", quantity = 1 },
      [2] = nil,
      ...
      [7] = nil,
    },
    Backpack = {
      ["1"] = { id = "123_2", itemName = "Stone", quantity = 32 },
      ["2"] = nil,
      ...
      ["21"] = nil,
    },
    EquippedSlot = nil,    -- nil (nothing), 0 (Hammer), or 1-7
    NextItemId = 3,        -- Counter for unique item IDs
  }

NOTE: Backpack uses STRING keys ("1" to "21") for JSON/ProfileService
compatibility. Hotbar uses numeric keys [1] to [7].

TOOL DURABILITY:
  Tools with maxDurability carry item.durability (remaining uses).
  - They STACK ONLY AT FULL DURABILITY (stackable, maxStack 16): several can be
    crafted in one batch and collected as one stack. ItemData.IsWorn(itemName,
    durability) / ItemData.CanStackOnto(item, itemName) are the shared checks
    (AddItem, CanAddItem, ChestService, ShopService).
  - AddItem with a worn durability (dropped / chest tool) gives each tool its own
    slot (quantity 1); full ones merge into a full stack of the same tool
  - Using a tool from a full stack (WearEquippedTool): the used one stays in hand
    (quantity 1, now worn), the others move to another slot via AddItem, or are
    dropped in front of the player when the inventory is full. With no ground
    either, they stay under the worn one (broken one by one, the next starts full)
  - BreakingService calls InventoryService:WearEquippedTool(player) on every
    completed break, CombatService on every hit landed on a mob (swords);
    at 0 the tool is unequipped, removed, and ToolBroken fires
  - Chests store each WORN tool as its own entry with its durability; full tools
    stack like any item (entry without durability)
  - Tools saved before durability existed are filled to full on load
  - DurabilityBar (Roact/Components/Global) shows it on hotbar/backpack/chest
    slots once the tool has been used

ITEM ID FORMAT:
  "{UserId}_{NextItemId}"   -- e.g., "12345678_42"
  Special: "woodenpickaxe_starter" for the initial pickaxe

CONSTANTS:
  HOTBAR_SIZE = 7
  BACKPACK_SIZE = 21
  Total capacity = 28 slots

================================================================================
6. ADDING ITEMS (InventoryService:AddItem)
================================================================================

AddItem(player, itemName, quantity):
  1. Validate item exists via ItemData.GetItem(itemName)
  2. Determine target: hotbar or backpack (ItemCategorization)
  3. If stackable:
     a. Search existing stacks of same item (hotbar first, then backpack)
     b. Add to existing stack if below maxStack
     c. Overflow to new slots if needed
  4. If non-stackable:
     a. Create new item with unique ID
     b. Place in first empty slot (hotbar → backpack)
  5. Return false if no space available
  6. Fire InventoryUpdated signal to client

ITEM CATEGORIZATION:
  - Tools, Blueprints, Structures → prefer Hotbar
  - Blocks, Ores, Crops, MobDrops, Food → prefer Backpack
  - If preferred target is full, overflow to other

================================================================================
7. REMOVING ITEMS (InventoryService:RemoveItem)
================================================================================

RemoveItem(player, itemId, quantity):
  1. Search hotbar slots [1-7] for matching ID
  2. Search backpack slots ["1"-"21"] for matching ID
  3. If quantity >= item.quantity: remove item entirely (set slot to nil)
  4. Else: reduce item.quantity by amount
  5. Return false if item not found
  6. Fire InventoryUpdated signal

================================================================================
8. MOVING ITEMS
================================================================================

MoveHotbarSlot(player, fromSlot, toSlot):
  - Swaps two hotbar positions
  - Handles equip state transfer

MoveToHotbar(player, itemId, targetSlot):
  - Moves item from backpack to specific hotbar slot
  - Swaps if target slot is occupied

MoveToBackpack(player, slot):
  - Moves hotbar item to first empty backpack slot
  - Unequips if that slot was equipped

SwapGridSlots (client-side):
  - Grid indices 1-21 = backpack slots
  - Grid indices 22-28 = hotbar slots 1-7
  - Optimistic update: Rodux swaps immediately, server confirms async

================================================================================
9. EQUIP/UNEQUIP SYSTEM
================================================================================

EQUIP (InventoryService:EquipItem):
  For Hammer (slot 0):
    1. Validate player is in BuildingArea
    2. Unequip any previous item
    3. Clone Hammer model from Assets.Items.Hammer
    4. Position at RightGripAttachment
    5. WeldConstraint: Part0=RightHand, Part1=Hammer PrimaryPart
    6. Set EquippedSlot = 0
    7. Fire ItemEquipped(player, 0, "Hammer")

  For regular items (slot 1-7):
    1. Validate hotbar slot contains item
    2. Unequip any previous item
    3. Clone item model from modelPath
    4. Position at RightGripAttachment
    5. WeldConstraint: Part0=RightHand, Part1=PrimaryPart
    6. Set EquippedSlot = slot
    7. Fire ItemEquipped(player, slot, itemName)

HOLD POSE (client, InventoryController):
  The default R15 Animate script only plays its "toolnone" hold animation for a Tool with
  a direct Handle child, which our welded "<Item>_Equipped" models are not. So while one is
  in the local character, InventoryController plays Humanoid_ToolHold (looped, Idle
  priority): right arm a bit forward, elbow bent, item held at waist height, the arm no
  longer swings while walking/running (lower than Roblox's toolnone). Only the right arm
  joints are weighted, so the run keeps moving the torso and legs. Action animations
  (Humanoid_Mining, Humanoid_SwordSwing) play over it.
  Source: 3DModel/humanoid_animations.py (change the RightUpperArm / RightLowerArm angles
  to raise or lower it, upload, put the id in AnimationDataFolder/Humanoid_ToolHold.lua).

UNEQUIP (InventoryService:UnequipItem):
  1. Destroy equipped model
  2. Destroy weld constraint
  3. Set EquippedSlot = nil
  4. Fire ItemUnequipped signal

DROP:
  InventoryService:DropItem(player, itemId, quantity)
    1. Find the stack (hotbar or backpack), check itemConfig.dropable
    2. DroppedItemService:DropItem tosses `quantity` (with tool durability) in
       front of the player; returns false when there is no ground (nothing removed)
    3. RemoveItem(itemId, quantity) (unequips if the equipped stack is emptied)
    4. Fire ItemDropped. The client version resyncs the inventory on failure
       (the client removes the stack optimistically)
  InventoryService:DropEquippedItem(player) -- G key: DropItem(equipped, 1)

  CLIENT WAYS TO DROP:
    - G: one of the equipped item
    - Drag a slot out of the inventory UI (HUD hotbar card, or the backpack
      InventoryFrame onto the dark background): the whole stack on mouse;
      on touch with quantity > 1, the DropAmountPrompt asks how many
    - Not dropable: "This item can't be dropped" text notification

DROPPED ITEM IN WORLD (DroppedItemService, DroppedItemConfig):
  Model "{itemName}_Dropped" in Workspace.DroppedItems, tagged "DroppedItem".
  Same model as the held one (hand size), authored orientation, all parts
  anchored + CanCollide/CanQuery/CanTouch false. The server places it at its
  landing spot at once (ground raycast, + HoverHeight); attributes
  ItemName, Quantity, StartCenter, LandCenter, DroppedAt (server time),
  FallTime let DroppedItemController animate the toss arc, then the bob/spin.
  Stacks of more than 1 get a client "x12" BillboardGui once landed, adorned
  to an invisible part at the item's center (Height attribute = item height).
  Pickup (server, every 0.1s): any player within PickupRadius once landed
  (DroppedAt + FallTime), the dropper only after OwnerPickupDelay (2s),
  only if InventoryService:CanAddItem. Despawns after DespawnTime (5 min).
  Dropped items are not saved.

================================================================================
10. KEYBINDS (InventoryController)
================================================================================

  1-7: Toggle equip hotbar slot (only when backpack closed)
  Backquote (`) or B: Toggle backpack open/close
  H: Equip/unequip Hammer (only in BuildingArea)
  G: Drop one of the equipped item
  HUD hotbar: click = equip, drag onto a slot = swap, drag out = drop stack

================================================================================
11. DATA PERSISTENCE
================================================================================

PROFILESERVICE INTEGRATION (DataService):
  Store: ProfileService.GetProfileStore("DataTest_1_16", ProfileTemplate)
  Key format: "Player_" .. player.UserId

LOAD FLOW:
  1. ProfileStore:LoadProfileAsync("Player_" .. UserId)
  2. profile:Reconcile() -- fills missing template keys
  3. Cached in DataService.Profiles[player]
  4. Returns profile.Data (direct mutable reference)

SAVE FLOW:
  1. PlayerRemoving event triggers
  2. profile:Release() -- writes to DataStore
  3. Removed from cache

DATA ACCESS:
  DataService:GetData(player) -- yields until loaded, returns profile.Data

================================================================================
12. DATA TEMPLATE (New Player)
================================================================================

  Inventory = {
    Hotbar = {},
    Backpack = {},
    EquippedSlot = nil,
    NextItemId = 1,
  }
  Building = {
    PlacedBlocks = {},
    NextBlockId = 1,
    BuildingAreaId = nil,
  }
  Crafting = {
    ActiveCraft = {},
  }
  Blueprints = {
    HasReceivedLogCutter = false,
    PlacedBlueprints = {},
    NextBlueprintId = 1,
  }
  Tree = {
    SelectedTreeType = "Spruce",
    State = nil,
    SpawnStartedAt = 0,
    RespawnStartedAt = 0,
    RespawnDuration = 0,
    BrokenLogs = {},
    TotalLogs = 0,
  }

================================================================================
13. CLIENT-SERVER SYNCHRONIZATION
================================================================================

SERVER → CLIENT FLOW:
  1. Server modifies inventory data
  2. Server serializes (string-keyed backpack)
  3. Fires InventoryUpdated(player, serializedInventory)
  4. Client Synchronization module receives
  5. Converts string keys to numeric indices
  6. Dispatches InventoryActions.setInventory() to Rodux
  7. UI components re-render reactively

RODUX INVENTORY STATE:
  {
    Hotbar = { [1..7] = item or nil },
    Backpack = { [1..21] = item or nil },
    EquippedSlot = nil/0/1-7,
    HammerAvailable = bool,
    BackpackOpen = bool,
    DevPickerOpen = bool,
  }

================================================================================
14. SIGNALS / EVENTS
================================================================================

Server → Client:
  - InventoryUpdated(player, serializedInventory)
  - ItemEquipped(player, slot, itemName)
  - ItemUnequipped(player)
  - ItemDropped(player, itemName, quantity)

Rodux Actions:
  - setInventory(state)
  - setHotbar(hotbar)
  - setBackpack(backpack)
  - setEquippedSlot(slot)
  - setHammerAvailable(bool)
  - setBackpackOpen(bool)
  - swapGridSlots(fromGridIndex, toGridIndex)
  - removeGridSlot(gridIndex)

================================================================================
15. MIGRATIONS (on load)
================================================================================

InventoryService runs these on each player join:
  1. migrateToUnifiedHotbar() -- old dual-hotbar → single hotbar
     migrateHotbarKeys() -- a hotbar saved with slot 1 empty comes back as
       string keys ("3"): converted back to numeric slots
  2. migrateBackpack() -- numeric keys → string keys
  3. removeHammerFromInventory() -- clear stray Hammer items
  4. renameLegacyItems() -- RENAMED_ITEMS (Seed -> WheatSeeds) in inventory, chest, passive loot
  5. cleanupInvalidItems() -- remove items whose name no longer exists
  6. ensureStarterPickaxe() -- add WoodenPickaxe if not present

================================================================================
16. ADDING A NEW ITEM
================================================================================

To add a new item:

1. Add definition to appropriate file in src/shared/Data/Items/:
   - Blocks.lua, Ores.lua, Tools.lua, Blueprints.lua, or Structures.lua

2. Follow the format for that item type (see section 3)

3. Add image entry in src/shared/Data/Images/ (matching category file)

4. Add model to ReplicatedStorage.Assets at the specified modelPath

5. For blocks: add building part model at buildingPartPath

6. The item will automatically be available in the inventory system
   (no changes needed to InventoryService or controllers)

================================================================================
END OF DOCUMENT
================================================================================
