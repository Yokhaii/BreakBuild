================================================================================
                    COMBAT SYSTEM ARCHITECTURE
                    Break & Build - Roblox Game
================================================================================

This document explains how players fight mobs: aiming, hitting, knockback,
health bars, death and drops. Mobs themselves: see mob-system-instructions.md.

================================================================================
1. OVERVIEW
================================================================================

  The simplest possible fighting: NO hitboxes.
  - Only swords (items with isCombatTool) can hit mobs.
  - Holding a sword, the mob under the mouse within AttackRange is AIMED: same outline
    highlight as the breaking preview on blocks + its health bar.
  - Click (tap on touch) = one swing (Humanoid_SwordSwing). On an aimed mob the client
    asks CombatService:Attack(mobId); the server checks and deals the damage.
  - Every hit: knockback + short red flash. At 0 health the mob plays its Death
    animation (rolls onto its side), a smoke puff when it lands, fades out, and the
    killer gets its drops in the inventory.

  Who does what:
    CombatController (client)  aim, swing animation, cooldown, Attack request
    CombatService (server)     validation (sword, cooldown, range), knockback, damage, drops
    BaseMob (server)           ApplyKnockback, TakeDamage, Die (Dead attribute)
    MobMover (server)          Knockback(velocity, duration)
    BaseMob (client)           aim highlight, hit flash, health bar, death visuals

================================================================================
2. KEY FILES
================================================================================

SERVER:
  src/server/Services/CombatService.lua
  src/server/Classes/Mobs/BaseMob.lua     ApplyKnockback, TakeDamage, Die
  src/server/Classes/Mobs/MobMover.lua    Knockback
  src/server/Services/MobService.lua      despawns a dead body after DeathDespawnDelay

CLIENT:
  src/client/Controllers/CombatController.lua
  src/client/Classes/Mobs/BaseMob.lua     SetAimed, FlashHit, health bar, PlayDeath
  src/client/Controllers/MobController.lua  GetMob(model) -> client mob class
  src/client/Controllers/ControlHintsController.lua  "Attack" left click hint

SHARED:
  src/shared/Config/CombatConfig.lua      all tuning (range, cooldown, knockback, colors...)
  src/shared/Data/Items/Tools.lua         swords: isCombatTool, damage, attackSpeed
  src/shared/Data/Items/MobDrops.lua      drop items (type "MobDrop", backpack)
  src/shared/Data/MobData/<Mob>.lua       drops + animations.Death
  src/shared/AnimationDataFolder/Humanoid_SwordSwing.lua
  src/shared/AnimationDataFolder/Mobs/<Mob>_Death.lua

ASSETS (place file only, NOT synced by Rojo, save the place):
  ReplicatedStorage.Assets.Items.<Sword> / <Drop>   Tool > Model > MeshParts + Handle

3D / ANIMATION SOURCES:
  3DModel/swords.blend           Wooden/Stone/Iron/Steel swords (+ icon camera)
  3DModel/mob_drops.blend        Steak, CowSkin, Wool, SheepMeat, Feather, RawChicken,
                                 CookedSteak, CookedMutton, CookedChicken
  3DModel/mob_animations.py      <Mob>_Death (death_roll)
  3DModel/humanoid_animations.py Humanoid_SwordSwing + Humanoid_ToolHold (R15)
                                 The swing keys the whole upper body (LowerTorso, UpperTorso,
                                 Head, right arm) so the run can't move it; legs and left arm
                                 stay free so running continues under the slash

================================================================================
3. SWORDS
================================================================================

  Tools.lua: WoodenSword 1.75 dmg | StoneSword 2.5 | IronSword 3.5 | SteelSword 5 | DiamondSword 7,
  attackSpeed 1.0 (Steel and Diamond 1.5). Hits to kill (Cow 10 / Sheep 8 / Chicken 4 health):
  Wooden 6/5/3 | Stone 4/4/2 | Iron 3/3/2 | Steel 2/2/1 | Diamond 2/2/1. Cooldown = CombatConfig.BaseAttackCooldown / attackSpeed (0.5s).
  maxDurability: Wood 20 | Stone 100 | Iron 200 | Steel 500 | Diamond 1000. Each landed hit on a mob
  uses one point (InventoryService:WearEquippedTool); missed swings cost nothing.
  Model: Tool > Model (PrimaryPart = invisible 1/3 stud "Handle" at the middle of the
  grip, rotated like the pickaxe Handle) > <Sword>_Blade / _Guard / _Handle MeshParts,
  welded to Handle. Equipped like any item (InventoryService:EquipItem).

================================================================================
4. ATTACK FLOW
================================================================================

CLIENT (CombatController, Heartbeat):
  1. No sword equipped -> nothing aimed
  2. Raycast from the mouse (excludes the character). The hit part's ancestor Model
     with a MobId attribute, not Dead, hit point within AttackRange (20 studs) -> aimed
     -> MobController:GetMob(model):SetAimed(true)
  Touch: the tapped mob stays aimed until it dies or gets out of range.

  Click / tap (not gameProcessed), sword equipped, cooldown over:
  1. Animation:PlayAnim("Humanoid_SwordSwing", character)  (also when missing)
  2. Mob under the point in range -> CombatService:Attack(mobId)

SERVER (CombatService:Attack):
  1. Equipped hotbar item isCombatTool
  2. Cooldown since the last landed hit (minus ServerCooldownTolerance)
  3. Mob exists and is alive
  4. Character root -> mob center <= AttackRange + ServerRangeTolerance (26)
  5. mob:ApplyKnockback(root.Position), mob:TakeDamage(sword.damage, player)
     -> Health attribute; Passive mobs flee (OnDamaged), Hostile chase
  6. InventoryService:WearEquippedTool(player): -1 sword durability, broken at 0

KNOCKBACK (MobMover:Knockback): for KnockbackDuration (0.3s) the plane velocity follows
  a push away from the attacker (KnockbackSpeed 18, fading out) instead of the behavior,
  plus an upward pop (KnockbackUpSpeed 12). Also applied on the killing hit; dead
  bodies keep stepping their mover so it plays out.

================================================================================
5. CLIENT VISUALS (client BaseMob)
================================================================================

  One Highlight per mob ("CombatHighlight"), only while aimed or flashing (Roblox
  renders a limited number of Highlights):
    aimed      outline AimOutlineColor / AimOutlineTransparency (= breaking preview)
    hit flash  Health attribute goes down -> FillColor HitColor at
               HitFillTransparency, tweened back to invisible over HitFlashDuration
  Health bar: BillboardGui "HealthBar" in PlayerGui (like the game's other billboards),
    adorned to the RootPart above the model, shown while hurt or aimed, green -> red.
    Billboards parented inside the mob model did not render in testing.

================================================================================
6. DEATH
================================================================================

  SERVER: TakeDamage -> Health 0 -> Die(killer): Immobile, attribute Dead = true,
    Died signal. MobService despawns the body after CombatConfig.DeathDespawnDelay
    (2.3s); CombatService gives the drops on Died.
  CLIENT: Dead attribute -> PlayDeath:
    - stops the move animation, plays data.animations.Death through the Animation
      package (preloaded when the mob streams in)
    - KeyframeReached "Landed" -> track:AdjustSpeed(0) (holds the pose; the package
      has no pause) + smoke puff (built-in smoke texture, flat emitter on the ground)
    - after DeathFadeDelay, LocalTransparencyModifier tweens to 1

  DEATH ANIMATION (3DModel/mob_animations.py, death_roll(drop, legs)):
    Body rolls +90 degrees around Z (onto its left side) and sinks by `drop` so the side
    rests on the ground; legs stiffen. Keyframe "Landed" at 0.45s, held pose at 0.6s.
    drop = ground under the rolled body, measured on the Studio rig:
      Cow -1.375 | Sheep -1.125 | Chicken -1.0
    A new mob: measure its drop (lowest point of the rolled parts vs the CollidePart
    bottom, in the Body joint frame) and add <Mob>_Death.

================================================================================
7. DROPS
================================================================================

  MobData.<Mob>.drops = { { itemName, quantity = n | { min, max } }, ... }
    Cow     Steak 1-2, CowSkin 1
    Sheep   Wool 1-2, SheepMeat 1
    Chicken Feather 1-2, RawChicken 1
  Given with InventoryService:AddItem to the killer (Player only); when the inventory
  is full the rest is tossed in front of them (DroppedItemService:DropItem).
  Uses: every drop is in the shop (ShopData, "Drops" tab, buy and sell like any item;
  their entries set an explicit sellPrice instead of buy / 10).
  The meats cook in the Furnace (6s, 1 tier-1 fuel) into Food items, worth twice as much:
    Steak -> CookedSteak | SheepMeat -> CookedMutton | RawChicken -> CookedChicken
  The dev panel "Hit nearest" also counts as a player kill (gives drops).

================================================================================
8. ADDING A WEAPON / A MOB DROP
================================================================================

  WEAPON: item with isCombatTool, damage, attackSpeed + a held model (see section 3).
    CombatController and CombatService pick it up with no code change.
  DROP: item in Items/MobDrops.lua + image in Images/MobDrops.lua + model in
    Assets.Items, then add it to the mob's MobData drops.

================================================================================
END OF DOCUMENT
================================================================================
