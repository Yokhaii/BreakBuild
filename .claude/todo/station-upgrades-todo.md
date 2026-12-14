# TODO — Station Upgrades (Workbench & Furnace)

Status: **design agreed (revised 2026-12-01). Workbench Tier 2 (Tanning Rack) done 2026-12-07; Hydraulic Press structure (Workbench Tier 3) done 2026-12-10 (no electricity yet); the rest not implemented.**

Read first when picking this up: `blueprint-system-instructions.md`, `crafting-system-instructions.md`, `building-system-instructions.md`, and the root `CLAUDE.md` ("New item, end to end") for every new model.

## Concept

A Workbench or Furnace is upgraded by placing an **upgrade blueprint touching the existing station**. Each upgrade adds one tier, up to **Tier 4**.

## Rules

- The upgrade blueprint must be placed at a position that **touches** the station's blueprint.
- An upgrade structure upgrades **exactly one** station: the one it touches. If it touches several, it only applies to one, never more.
- Upgrades are applied **in order**: you can't skip a tier.
- If the upgrade structure is removed, the station **goes back to Tier 1**, not to the previous tier, and its **charge is lost completely**.
- Show clear feedback when an upgrade applies (e.g. "Tier 2!" popup, particles, change on the station).

## Tier table

| Tier | Furnace | Workbench | Unlocks |
|---|---|---|---|
| 1 | Base | Base | Furnace 1 ingredient slot / Workbench 2 slots |
| 2 | **Anvil + Lava Pool** (one single structure) | **Tanning Rack** | Furnace 2 slots / Workbench 3 slots |
| 3 | **Welding Station** | **Hydraulic Press** | **Electricity**: charge (0–100%), electric recipes, boost mode. Furnace also gets 3 slots; Workbench stays at 3 slots |
| 4 | **Robotic Arm** | **Robotic Arm** | **Plug** (direct generator connection) + Chest link + auto-craft |

- The Robotic Arm is the same structure for both stations. Each station needs its own Robotic Arm.
- Anvil + Lava Pool: blueprint data, ghost, completed model and structure item done 2026-12-08 (24 HalfStone, 4 IronHalfBlock, 4 LavaBucket deposited); Furnace reads Tier 2 with it. Icons done.
- Hydraulic Press: blueprint data, ghost, completed model, structure item and icon done 2026-12-10 (15 HalfConcrete, 18 IronHalfBlock, 5 SteelHalfBlock, 8 GlassHalfBlock, 1 WaterBucket deposited); the Workbench reads Tier 3 with it. Needs no charge. New blocks for it: SteelHalfBlock (4 SteelIngot, Furnace T2), Concrete (4 Stone + 4 Sand, Workbench) and HalfConcrete (1 Concrete -> 4).
- Welding Station: blueprint data, ghost, completed model, structure item and icon done 2026-12-11 (11 HalfConcrete, 29 IronHalfBlock, 5 SteelHalfBlock, no items); the Furnace reads Tier 3 with it (playtested). Furnace UI electricity (charge, Electricity slot, boost switch, "Furnace · Tier 3" title) done 2026-12-11, same component as the Workbench. Tier 3 materials done 2026-12-11: Diamond, Diamond Half Block, Carbon Fiber, Carbon Fiber Stick, Uranium Ingot (Furnace) and the electric Diamond tools (Workbench).
- No 4-ingredient Workbench recipes for now (maybe later).
- Upgrade structures get **increasingly expensive** per tier. The Robotic Arm is the showcase recipe: lots of hard-to-get items.

## What each tier unlocks (material ladder)

Each tier unlocks a **material line**. Recipes are gated by an explicit **`requiredTier`** field on the recipe (server validates too), not by their number of inputs.

| Tier | Workbench | Furnace |
|---|---|---|
| 1 | Wood and Stone items | Iron Ingot |
| 2 | Tanning Rack: Iron items (Iron Gear...), Leather (from CowSkin) | Anvil + Lava Pool: Steel Ingot, Gold Ingot |
| 3 | Hydraulic Press: Steel items (Steel Gear...), all electric | Welding Station: the new alloy needed for the Robotic Arm (electric) |

The Workbench tier always comes before the Furnace tier of the same level (you need the Workbench to mine for the Furnace):

```
WB T1 (wood, stone) → F T1 (iron ingot) → WB T2 Tanning Rack (iron items, Iron Gear, leather)
→ Windmill → F T2 Anvil + Lava Pool (steel ingot) → WB T3 Hydraulic Press (steel items, electric)
→ F T3 Welding Station (new alloy, electric) → Robotic Arm (T4 for both)
```

- **Steel is the first big milestone.**
- Recipes that move up: Iron tools → Workbench T2, Steel Ingot → Furnace T2, Steel items (Steel Sword...) → Workbench T3. No migration needed (game not live).
- Iron tools use the 3rd slot: Iron Ingot + Stick + Leather (grip).
- Steel Ingot keeps its **fuel tier** requirement (tier 2 fuel) on top of the station tier.
- Gold Ingot is Furnace T2 too (decided 2026-12-08); gold becomes important later for electric circuits.

## What a "slot" means

A slot is one **input ingredient** of a recipe, i.e. one entry of the recipe's `inputs` array (`Data/Recipes/*.lua`).
- Slots are first a **visual**: the station UI shows as many input slots as its tier allows, so an upgraded station looks stronger.
- They also cap the inputs: a recipe can't have more inputs than the station's slots. But higher-tier recipes don't have to fill them: each recipe uses 1, 2 or 3 inputs, whatever makes sense.
- The recipe list shows every recipe whose `requiredTier` is reached, **including the lower-tier ones**.
- **Furnace: fuel is its own slot and doesn't count.** Ingredient slots: Tier 1 = 1, Tier 2 = 2, Tier 3+ = 3 (e.g. alloys).
  - New Furnace UI layout: ingredient slots in a row on top, the **fuel slot below them**, instead of everything side by side (approved):
    ```
     Furnace T1        Furnace T2          Furnace T3
       [ ]              [ ] [ ]            [ ] [ ] [ ]
       [🔥]  → [out]     [🔥]   → [out]       [🔥]    → [out]
    ```
  - Fuel inputs today are mixed into `inputs` as `{ fuelTier = 1, quantity = N }` (`Data/Recipes/Furnace.lua`). Only non-fuel inputs count toward the slot limit (or move fuel to its own recipe field).

## Electricity (Tier 3+)

- **Electricity** is a new item, shown with a **thunder icon** in the crafting UI.
- A Tier 3+ station has a **charge from 0 to 100%**. The player charges it by putting Electricity items into it: **1 Electricity = +20%** (changed 2026-12-10, was 10%).
- Two recipe fields, set per recipe:
  - `chargeCost`: charge consumed **per item** (e.g. 1, 5, 10, 20... up to 100).
  - `needCharge`: `true` → electric recipe, can't craft without charge. `false` → `chargeCost` is the boost cost.
- **Electric recipes** (`needCharge = true`): in a batch, only the items the charge covers are crafted; the rest aren't crafted and stay in the craft UI.
- **Boost mode** (toggle on/off on the station), for non-electric recipes:
  - **100% faster**: craft time halved. Recipes with a normal craft time **under 10s become instant**.
  - Costs `chargeCost` per item. In a batch, the items the charge covers are boosted, the rest are crafted at normal speed (e.g. 99 items at 1% with 40% charge → 40 boosted, 59 normal).
- For now: **every steel item crafted at the Hydraulic Press is electric** (`needCharge = true`).
- Electricity is meant to be **passive** for the player, not a grind.

### Generators (separate blueprints, later)

Electricity **only** comes from generators. Generators are always **blueprints** you fill and run, never a simple Workbench craft.

| Generator | Made from | Generation | Tank | Pluggable |
|---|---|---|---|---|
| **Windmill** | Wood, Stone, Leather, Wool, Iron Gear | 1 Electricity / 20 min | 3 max | No |
| **Fuel Generator** | Steel, Steel Gear + heavier materials | Faster | Bigger | Yes |
| **Nuclear Plant** | Aluminium, Steel, Carbon Sheet + hard-to-get materials; needs lots of electricity to craft | Fastest | Biggest | Yes |

- Each generator stores Electricity in its own **tank**; the player **collects** it, like the BirdNest.
- Once a station is Tier 4, it can be **plugged** into a Fuel Generator or Nuclear Plant and draws charge directly, with no collecting.

### Progression order (must not deadlock)

The Windmill must be buildable **before** any electricity exists, so it only uses low-tier parts: the **Iron Gear** (Tanning Rack, no charge). Same for the Welding Station and Hydraulic Press (Tier 3 upgrades): their recipes need no charge.

- **Iron Gear**: low-tier part, used by the Windmill and other lower blueprints.
- **Steel Gear**: high-end part (Hydraulic Press, electric), used by the Fuel Generator and later blueprints.

```
WB T2 → Iron Gear → Windmill → Welding Station / Hydraulic Press (T3) → charge
```

## Tier 4: automation

- Unlocks the **Plug** and the **Chest link**.
- The station **does not** use everything in the Chest freely. The player **sets a recipe** on the station.
  - 1 recipe slot by default, 2–3 with a Robux purchase.
- The recipe runs automatically whenever the Chest has all required ingredients **and the station has enough charge**. Output goes into the Chest.
- **Every automatic craft consumes charge.** No charge → it stops. The Plug is what keeps it running.
- **Works offline.** On rejoin, compute what was crafted while away (time away ÷ craft time, stopped when ingredients run out, the Chest is full, or charge runs out). The player only gets the loot once they're back in the game.
- Show a "welcome back" summary of what was produced.

## End game

- The **Nuclear Plant** is now the final generator (see above).
- **Demonic Hotel**: end-game blueprint, infernal branch (Furnace line / Lava Pool).
- Glass tubes are dropped as a general system. Possible special case: the Nuclear Plant must be linked by tube to a water pool.

## Open questions

- [ ] `chargeCost` value of each recipe (steel tools 10%, boost default 1% per item, decided 2026-12-10).
- [x] The Welding Station materials: Diamond (4 Raw Diamond), Diamond Half Block, Carbon Fiber (4 Coal, electric), Carbon Fiber Stick, Uranium Ingot (4 Uranium Ore, electric) → Diamond tools. Done 2026-12-11.
- [ ] Uranium Ore source (ore block in the Breaking Area, added later by the user) and what Uranium Ingots are for.
- [ ] Recipes for each upgrade blueprint (Robotic Arm). Tanning Rack, Anvil + Lava Pool, Hydraulic Press and Welding Station done.
- [ ] What the Plug is physically (cable, connector block...) and its range.
- [ ] Fuel Generator / Nuclear Plant exact rates and tank sizes.
- [ ] Tier and charge stored on the station instance: how they're saved and restored.

## Tasks

- [ ] Data: add tier info and upgrade definitions to `Data/Blueprints/Workbench.lua` and `Furnace.lua`.
- [ ] Data: new upgrade blueprints (Anvil + Lava Pool, Tanning Rack, Welding Station, Hydraulic Press, Robotic Arm).
- [ ] Data: Electricity item + thunder icon.
- [ ] Models + icons for each new blueprint (Blender → Roblox pipeline).
- [x] Server: detect an upgrade blueprint touching a station on completion; apply the tier in order, to one station only. (computed: BlueprintFootprint.GetStationTier)
- [x] Server: reset to Tier 1 and clear charge when an upgrade structure is removed. (Tier computed; charge cleared by clearUnpoweredCharges, 2026-12-10)
- [x] Crafting: `requiredTier` on recipes; filter by station tier (server validates too, not only the UI).
- [ ] Recipes: Steel tools at WB T3 done 2026-12-10 (3 SteelIngot + 2 Stick + 2 Leather, 7 min, electric 10%). Iron tools, Leather, Steel Ingot + Gold Ingot done. Concrete + HalfConcrete at WB T2.
- [x] Crafting: station charge, Electricity item charging (+20%), per-item electric cost, boost mode toggle (halved time, < 10s instant, per-item cost, partial batches). Done 2026-12-10 (Workbench UI; Furnace UI 2026-12-11).
- [x] UI: Workbench/Furnace crafting panel renders the slot count from the tier instead of a fixed 2.
- [ ] UI: Furnace redesign: ingredient slots on top (1/2/3 by tier), fuel slot underneath.
- [x] UI: Electricity slot (charge %) + boost flick switch left of the Workbench input slots, ⚡ cost on electric recipe cards. Done 2026-12-10.
- [ ] Recipes: new tier recipes (1–3 inputs, whatever makes sense), electric recipes, Iron Gear (WB T2), Steel Gear (WB T3, electric).
- [ ] UI: show the current tier and the next upgrade on the station.
- [ ] Generators: Windmill blueprint (tank + collect, like BirdNest). Fuel Generator and Nuclear Plant later.
- [ ] Tier 4: Plug, Chest link, set-recipe UI, auto-craft loop with charge, offline computation, rejoin summary.
- [ ] Robux: extra auto-recipe slots.
- [ ] Playtest in Studio.
