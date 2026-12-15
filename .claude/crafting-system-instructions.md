================================================================================
                    CRAFTING SYSTEM ARCHITECTURE
                    Break & Build - Roblox Game
================================================================================

This document explains how the crafting system works in this project.
Read this to understand how crafting stations, recipes, timers, and
item production function.

================================================================================
1. OVERVIEW
================================================================================

The crafting system allows players to:
- Use completed blueprint structures as crafting stations
- Select recipes from station-specific lists
- Craft items in batches with timed production
- Receive items automatically or on next station visit

Four crafting station types:
  1. Workbench    = Tools (pickaxes, axes, shovels, swords)
  2. Furnace      = Smelting (ore → ingot, dirt → sand)
  3. StoneCutter  = Stone processing (stone → shards/half-blocks)
  4. LogCutter    = Wood processing (log → planks)

================================================================================
2. KEY FILES
================================================================================

SERVER:
  src/server/Services/CraftingService.lua
    - Session management (start/end)
    - Recipe validation and item consumption
    - Timer-based crafting with progress broadcast
    - Delivery logic (immediate or deferred)
    - Persistence of active crafts across sessions

CLIENT:
  src/client/Controllers/CraftingController.lua
    - StartSession(blueprintId), EndSession(), CraftItem(recipeId, qty)
    - Bridges server calls to Rodux state

  src/client/Modules/Synchronization/Crafting.lua
    - Connects CraftingService signals to Rodux store
    - Updates billboard progress on structures

SHARED:
  src/shared/Data/Recipes/init.lua
    - Recipe registry: GetRecipe(id), GetRecipesForStation(type)
    - Aggregates all station recipe modules

  src/shared/Data/Recipes/Workbench.lua    (12 recipes)
  src/shared/Data/Recipes/Furnace.lua      (2 recipes)
  src/shared/Data/Recipes/StoneCutter.lua  (2 recipes)
  src/shared/Data/Recipes/LogCutter.lua    (1 recipe)

================================================================================
3. RECIPE DATA STRUCTURE
================================================================================

{
  id = "WoodenPickaxe",
  displayName = "Wooden Pickaxe",
  stationType = "Workbench",
  craftTime = 3,                    -- Seconds per unit
  order = 1,                        -- Display order in UI list
  inputs = {
    { itemName = "SprucePlank", quantity = 3 },
  },
  outputs = {
    { itemName = "WoodenPickaxe", quantity = 1 },
  },
}

FUEL (Furnace):
  A fuel input is { fuelTier = N, quantity = Q }: Q fuel units of tier N or better.
  An item gives floor(fuelValue / N) units (Log/SprucePlank 1, Coal/Charcoal 2).
  A craft burns ONE fuel type, from the Furnace's FUEL SLOT (server side, saved):
  Crafting.Fuels[blueprintId] = { itemName, quantity }, one stack (item maxStack). The fuel stays
  in the Furnace when the UI closes (put 50 Coal, leave it, smelt later) and burns per craft.
    - AddFuel(blueprintId, itemName, quantity): from the inventory into the slot, capped by the
      stack. A different fuel already there goes back to the inventory first (swap).
    - RemoveFuel(blueprintId): back to the inventory, as much as fits.
    - CraftItem checks the slot's units (getMissingFuelReason) and burns from it
      (burnStationFuel); too weak a fuel (Planks for Tier 2) gives 0 units.
    - Station picked up / gone: the fuel comes back like the output (releaseStation).
  The crafting pool holds INGREDIENTS only (an item that is also fuel, Coal for Steel / Log for
  Charcoal, dropped on the ingredient row is an ingredient). Older saved crafts that never took
  their inputs still burn inventory fuel (chooseFuelItem: cheapest fuel that covers it alone,
  ItemData.GetFuelsByTier order).
  Furnace UI: ingredient slots on top (count from the station tier, Config.IngredientSlotsByTier),
  the fuel slot underneath (its own drop zone "furnace_fuel", never locked, X = RemoveFuel).
  An item dropped on the ingredient row that no recipe here uses as an ingredient but is fuel
  (Planks, Charcoal) goes to the fuel slot. Smelt shows only when the slot covers the matched
  craft; otherwise the status reads "🔥 2/8 fuel" in red.
  Recipe cards show the fuel after a divider with a flame badge.

RECIPE CLICKS (Workbench + Furnace, Modules/CraftingUtils/PoolFill):
  A click works around what the player already put in: PoolFill.Arrange keeps the pool items the
  recipe uses (up to the number of sets), puts the others back in the inventory, and takes the
  missing ingredients (as many as there are). Sets = the most any pool ingredient covers
  (6 IronOre -> 2 IronIngot), lowered until the inventory can complete them.
  Furnace: then tops up the fuel slot (PoolFill.PlanFuel: the slot's fuel if it can cover it,
  else the cheapest fuel that covers it alone, the old one swapped out). Clicking the recipe the
  pool already matches adds one more set (Furnace and Workbench, up to 99), if the ingredients
  (and the Furnace's fuel) exist.
  Removing one item (X) takes only that item out of the pool.

RECIPE LIST ORDER (Workbench + Furnace RecipeList):
  Recipes the player can make once come first, the others after (greyed, IsLocked); each group
  keeps its usual order (Workbench: station recipes, then backpack ones; then recipe.order).
  "Can make" counts the inventory + the pool (items put in the slots stay the player's), and for
  Furnace fuel PoolFill.CanFuel (fuel slot + inventory, one fuel type like the server).

POOL vs INVENTORY (Modules/Synchronization/Inventory):
  The pool is client-only (the server still has its items). The inventory shown is ALWAYS the
  last server inventory minus the pool, recomputed on every InventoryUpdated and pool change:
  items leaving the pool reappear, server updates never duplicate pool items. After a craft the
  pool is emptied when the server answers (CraftingController), not before.

STATION TIERS (requiredTier):
  A recipe can set requiredTier (default 1). The station tier comes from
  BlueprintService:GetStationTier (BlueprintFootprint.GetStationTier): 1 + every upgrade
  blueprint (definition.upgrade, completed) touching the station, in order. It is computed,
  not saved: removing the upgrade or moving the station drops it back to Tier 1.
  - StartSession sends only the recipes the tier allows (lower tiers included) + `tier`
  - CraftItem re-checks the tier ("Needs a Tier 2 Workbench")
  - Recipes.CanCraftAt(recipe, stationType, tier?) / GetRecipesUsableAt(stationType, tier?):
    tier nil = ignore tiers
  - UI: activeSession.tier -> Config.IngredientSlotsByTier (Workbench {2, 3, 3, 3},
    Furnace {1, 2, 3, 3}); the titles read "Workbench · Tier 2" / "Furnace · Tier 3"
  - Recipe filters (shared Roact/Components/Crafting/RecipeFilter, Workbench + Furnace):
    toggle buttons above the list, "Tier N" for each tier that has recipes here (the
    Workbench also has "Default" first, for the backpack/Inventory recipes).
    ONE selected at a time (selecting another replaces it, clicking the selected one clears
    it); none selected = every recipe. Local UI state, resets on reopen.

ELECTRICITY (Tier 3+ stations, src/shared/Config/ElectricityConfig.lua):
  A station at MinStationTier (3) or more has a CHARGE in percent, saved per station:
  Crafting.Charges[blueprintId] = 0..100, and a BOOST SWITCH: Crafting.Boosts[blueprintId] = true.
  - AddCharge(blueprintId, quantity): Electricity items from the inventory, each +ChargePerItem (20%),
    only as many as fit under MaxCharge (100%: an item is never half used). Never given back.
  - Electric recipes (recipe.needCharge = true, recipe.chargeCost = % per item, the steel tools: 10%):
    refused without charge ("Needs 10% charge"); a batch only crafts the items the charge covers
    (the rest of the pool goes back to the inventory). Charge is taken when the craft starts.
    The batch is cut to what the charge covers BEFORE the input and fuel checks, so an electric
    recipe with fuel (UraniumIngot) only needs fuel for those items (Furnace UI: smeltCount).
  - SetBoost(blueprintId, enabled): with the switch ON, a timed non-electric craft boosts the items
    the charge covers (Recipes.GetChargeCost: recipe.chargeCost or DefaultBoostCost 1% each):
    craft time * 0.5, instant when the normal time is under 10s (Recipes.GetBoostedCraftTime).
    ActiveCrafts[...].boostedUnits = the first N units, getUnitTime gives each unit's time.
  - Cancel: like fuel, the charge already taken is used.
  - Lost: releaseStation (station picked up / broken) and clearUnpoweredCharges (any BlueprintChanged,
    and on join after ResumePlayerCraft): a station below Tier 3 loses its charge and boost.
  - State: StationStateUpdated adds charge and boost (and craft.boostedUnits, craft.unitTime is the
    current unit's time).
  UI (Workbench and Furnace, Tier 3+: shared Roact/Components/Crafting/ElectricityPanel), set apart on
  the left of the input slots: the charge % (small text), a
  phone-style battery filling with the charge (green > 50%, yellow, red <= 20%), the blue Electricity
  slot (drop target, small ⚡ icon in its top-left corner, no %), then the boost flick switch (knob up +
  yellow = ON). The row is left-aligned with narrower slots (Config.ElectricSlotSize) so the output
  slot stays clear of the Craft button. Electricity dropped on the slot or on an input slot charges
  the station (CraftingController:AddCharge). Electric recipe cards end with "⚡ 10%". Status before
  crafting: "⚡ 20% / 30%" (red: can't craft, orange: partial batch), "⚡ Boost 4/5" with the switch ON.
  Furnace (Tier 3 = Welding Station): same group left of the input area (drop zone "furnace_charge";
  Electricity dropped on the ingredient row charges it too), Smelt needs the charge for electric
  recipes, status after the fuel check ("🔥 2/8 fuel" first), electric recipe cards show "⚡ 10%"
  before the fuel divider.

RECIPE LOOKUP:
  Recipes.GetRecipe(recipeId)               -- Single recipe by ID
  Recipes.GetRecipesForStation(stationType) -- All recipes for station type
  Recipes.All                               -- Full table of all recipes

================================================================================
4. ALL CURRENT RECIPES
================================================================================

WORKBENCH (stationType = "Workbench"):
  Wooden tier (3s):  3 SprucePlank + 2 Stick → 1 WoodenPickaxe/Axe/Shovel/Sword
  Stone tier (10s):  3 StoneShard + 2 Stick → 1 StonePickaxe/Axe/Shovel/Sword
  --- Tier 2 (Tanning Rack touching the Workbench, requiredTier = 2) ---
  Leather (5s):      2 CowSkin → 1 Leather
  Iron tier (5s):    3 IronIngot + 2 Stick + 2 Leather → 1 IronPickaxe/Axe/Shovel/Sword
  IronBucket (5s):   6 IronIngot + 2 Leather → 1 IronBucket
  Concrete (5s):     4 Stone + 4 Sand → 1 Concrete (4x4x4 building block)
  HalfConcrete (3s): 1 Concrete → 4 HalfConcrete
  --- Tier 3 (Hydraulic Press + Tanning Rack touching the Workbench, requiredTier = 3) ---
  Steel tier (7min): 3 SteelIngot + 2 Stick + 2 Leather → 1 SteelPickaxe/Axe/Shovel/Sword
                     (electric: needCharge, 10% charge each)
  Diamond tier (10min): 1 DiamondHalfBlock + 2 CarbonFiberStick → 1 DiamondPickaxe/Axe/Shovel/Sword
                     (electric: needCharge, 10% charge each; materials from the Tier 3 Furnace)

FURNACE (stationType = "Furnace"):
  IronIngot (10s):   4 IronOre → 1 IronIngot
  Sand (4s):         1 Dirt → 1 Sand
  IronHalfBlock (10s): 4 IronIngot → 1 IronHalfBlock (no fuel, 2x2x2 building block)
  Cooking (6s, Tier 1 fuel x1): Steak → CookedSteak | SheepMeat → CookedMutton |
                     RawChicken → CookedChicken
  Bread (6s, Tier 1 fuel x1): 3 Wheat → 1 Bread
  --- Tier 2 (Anvil & Lava Pool touching the Furnace, requiredTier = 2) ---
  SteelIngot (5min): 2 IronIngot + 1 Coal (carbon) + Tier 2 fuel x4 → 1 SteelIngot
  GoldIngot (15s):   4 RawGold + Tier 2 fuel x4 → 1 GoldIngot
  GlassHalfBlock (10s): 4 Sand → 1 GlassHalfBlock (no fuel, 2x2x2 building block)
  SteelHalfBlock (20s): 4 SteelIngot → 1 SteelHalfBlock (no fuel, 2x2x2 building block)
  Gold coating (8s, Tier 1 fuel x1): 1 food + 1 GoldIngot → Golden<Food>, for every food:
                     Bread | MelonSlice | Carrot | CookedSteak | CookedMutton | CookedChicken
  --- Tier 3 (Welding Station touching the Furnace, requiredTier = 3) ---
  Diamond (60s):      4 RawDiamond + Tier 2 fuel x4 → 1 Diamond (electric, 10% charge each)
  DiamondHalfBlock (20s): 4 Diamond → 1 DiamondHalfBlock (electric, 10% charge each, no fuel, 2x2x2 block)
  CarbonFiber (90s):  4 Coal → 1 CarbonFiber (electric, 5% charge each, no fuel)
  CarbonFiberStick (60s): 2 CarbonFiber → 1 CarbonFiberStick (electric, 5% charge each)
  UraniumIngot (5min): 4 UraniumOre + Tier 2 fuel x4 → 1 UraniumIngot (electric, 10% charge each)
                     UraniumOre has no source yet (no ore block, not in the Driller): shop only

STONECUTTER (stationType = "StoneCutter"):
  HalfStone (3s):    1 Stone → 4 HalfStone
  StoneShard (3s):   1 Stone → 4 StoneShard

LOGCUTTER (stationType = "LogCutter"):
  SprucePlank (2s):  1 Log → 4 SprucePlank

INVENTORY (stationType = "Inventory", crafted from the backpack):
  Also listed and crafted at the Workbench (Recipes.CanCraftAt / GetRecipesUsableAt,
  CRAFTS_INVENTORY_RECIPES), after the Workbench recipes, and instant there too.
  Stick (2s):        2 SprucePlank → 1 Stick (every tool needs 2)
  MelonSlice (2s):   1 Melon → 4 MelonSlice

================================================================================
5. SESSION MANAGEMENT
================================================================================

SESSION LIFECYCLE:
  1. Player approaches completed structure (proximity)
  2. Client calls CraftingController:StartSession(blueprintId)
  3. Server validates blueprint access via CanPlayerUse(player.UserId)
  4. Server creates session: { blueprintId, stationType }
  5. Server returns recipes for that station type
  6. Client dispatches to Rodux: CraftingActions.setSession(...)
  7. UI renders recipe list for the station
  8. Player closes UI → CraftingController:EndSession()
  9. Active craft continues even after session ends

SESSION STATE (server):
  sessions[player] = {
    blueprintId = "id",
    stationType = "Workbench",
  }

================================================================================
6. STATION CRAFTING (CraftingService "Station Crafting")
================================================================================

One craft at a time PER STATION; stations craft in parallel.

CraftItem(recipeId, qty) on the open station (ingredients from the inventory, fuel from the slot):
  - Refused: station already crafting ("Already crafting"), output slot holding another
    item ("Take the result out first"), missing inputs. Refusals fire CraftFailed(reason)
    -> client text notification.
  - Inputs (ingredients + fuel) are taken RIGHT AWAY.
  - Instant recipes (craftTime 0, backpack recipes at the Workbench): the whole result goes
    into the output slot at once (needs room for all of it).
  - Timed: ActiveCrafts[blueprintId] = { recipeId, quantity, doneUnits = 0, unitStartedAt }.

UNITS: every recipe.craftTime seconds one unit finishes and its result goes into the station's
  OUTPUT SLOT (Outputs[blueprintId], one stack: item maxStack, 1 for tools).
  advanceCraft computes finished units from os.time(), so offline time counts.
  Output slot full -> the craft PAUSES (unitStartedAt = nil, that unit is done and waits).
  updateStation advances, fires StationStateUpdated and task.delay()s to the next unit.

COLLECT (CollectOutput(blueprintId)): the player clicks the output slot; as many results as fit
  go to the inventory (ItemCrafted fires here, objectives count collected results). A paused
  craft resumes. Opening a station NEVER hands results over: always collected by hand.

CANCEL (CancelCraft(blueprintId)): finished units stay in the output slot, the ingredients of
  the units not done come back (burned fuel is lost). Inventory full -> dropped on the ground.

STATION REMOVED (BlueprintChanged and the blueprint is gone, or gone on join): its output, fuel and
  the unused ingredients go to the inventory (or the ground).

CLIENT:
  - StationStateUpdated(blueprintId, { craft?, output?, fuel? }) -> CraftingReducer.StationStates
    (every station) + blueprint:SetCraftState (billboard: "4:12", "2 ready · 4:12",
    "3 ready · Full", "5 ready"; OnCrafting / OnCraftReceived for the station visuals).
  - Modules/CraftingUtils/StationCraft: unit progress, ingredients left, CanStart, status text.
  - Furnace / Workbench UIs: while crafting the input slots show the ingredients left (locked,
    drops ignored, recipe clicks ignored), Cancel replaces the craft button, "3/10 · 4:12"
    status top right, progress bar = current unit. The output slot shows the stored results
    (click = collect, TutorialTargets "<Station>OutputSlot"), else a preview of the pool's craft.

================================================================================
7. ITEM CONSUMPTION LOGIC
================================================================================

findItemsByName(inventory, itemName):
  - Searches Hotbar[1..7] first, then Backpack["1".."21"]
  - Returns total quantity and list of sources with IDs

hasRequiredInputs(player, recipe, quantity):
  - For each recipe input: needed = input.quantity * quantity
  - Checks total found >= needed for all inputs
  - Returns error reason if insufficient

removeInputs(player, recipe, quantity):
  - Gets all sources for each input item
  - Removes from sources in order until needed amount reached
  - Calls InventoryService:RemoveItem(player, itemId, count) per stack

addOutputs(player, recipe, quantity):
  - For each recipe output: count = output.quantity * quantity
  - Calls InventoryService:AddItem(player, itemName, count)
  - Returns false if inventory full

================================================================================
8. PERSISTENCE
================================================================================

PlayerData.Crafting (updated in place, the source of truth):
  ActiveCrafts[blueprintId] = {
    recipeId, quantity,
    doneUnits = 3,              -- units already in the output slot
    unitStartedAt = os.time(),  -- current unit start, nil while paused (output full)
  }
  Outputs[blueprintId] = { itemName, quantity }
  Fuels[blueprintId] = { itemName, quantity }   -- the Furnace's fuel slot

ON PLAYER JOIN: ResumePlayerCraft (after LoadPlayerBlueprints) migrates older saves (single
  ActiveCraft, or { startedAt, duration } crafts: inputs taken now if they weren't), catches up
  offline units and fires every station's state (billboards right away).

================================================================================
9. SIGNALS / EVENTS
================================================================================

CraftingService -> Client:
  - SessionStarted(recipes) / SessionEnded
  - StationStateUpdated(blueprintId, { craft?, output?, fuel? })
  - CraftFailed(reason, blueprintId?)
CraftingService (server): ItemCrafted(player, itemName, quantity)
Client methods: StartSession, EndSession, CraftItem(recipeId, qty), CollectOutput(blueprintId),
  CancelCraft(blueprintId), AddFuel(blueprintId, itemName, qty), RemoveFuel(blueprintId),
  CraftInventoryItem(recipeId, qty)

================================================================================
10. ADDING A NEW RECIPE
================================================================================

To add a new recipe:

1. Add recipe entry to the appropriate station file:
   src/shared/Data/Recipes/[StationType].lua

2. Follow this format:
   {
     id = "UniqueRecipeId",
     displayName = "Display Name",
     stationType = "StationType",
     craftTime = 5,
     order = nextOrder,
     inputs = { { itemName = "X", quantity = N }, ... },
     outputs = { { itemName = "Y", quantity = M }, ... },
   }

3. Ensure all input/output item names exist in src/shared/Data/Items/init.lua

4. Ensure input/output items have images in src/shared/Data/Images/

================================================================================
11. ADDING A NEW CRAFTING STATION
================================================================================

To add a new station type:

1. Create recipe file: src/shared/Data/Recipes/NewStation.lua
2. Add require to src/shared/Data/Recipes/init.lua
3. Create blueprint definition: src/shared/Data/Blueprints/NewStation.lua
4. Create server class: src/server/Classes/Blueprints/NewStation.lua
5. Create client class: src/client/Classes/Blueprints/NewStation.lua
6. Create UI application: src/client/Roact/Applications/NewStation/
   - init.lua (main component)
   - Components/RecipeList/ and Components/RecipeCard/
7. Add item definitions: Blueprint item + Structure item in Items/
8. Add images for new items

================================================================================
END OF DOCUMENT
================================================================================
