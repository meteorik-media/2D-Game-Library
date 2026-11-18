# Systems in The Library

A running catalog of the reusable, generic game mechanics built in this
repo. The Library exists to prototype systems as a standalone, free-to-use
catalog — this file tracks what exists, where it lives, and its status.
Everything is placeholder-art on purpose: the systems are the product.

For a file-by-file breakdown of what each individual script actually does
(class name, public API, gotchas), see [FILE_GUIDE.md](FILE_GUIDE.md) — this
file groups by FEATURE ("I want NPCs, schedules, pathfinding..."),
FILE_GUIDE groups the same way but one entry per script ("I'm looking at
`grid_actor.gd`, what is this").

## Using it in your own project

Copy what you need; most systems are a folder plus, sometimes, an autoload.

- **Autoloads** (Project Settings > Globals, names matter — code refers to
  them): `Dialogic` (addon), `DevTools`, `GridRef`, `Keybinds`, `OptionsStore`,
  `GameClock`, `Inventory`, `Gold`, `SaveStore`, all in `autoload/`. They are
  independent unless the table below says otherwise. `Build` (`autoload/build.gd`)
  is a plain `class_name`, not an autoload.
- **Input actions** live in `project.godot` (`[input]`): movement, `interact`,
  `attack`, `sprint`, `drop_item`, `hotbar_1..12`, `toggle_pause`,
  `toggle_stats`, `toggle_devtools`. Systems that read them fail quietly if
  they're missing, so copy the ones you use. Rebinding is `Keybinds`.
- **Worlds** are just scenes that instance `WorldChrome` and implement the
  world grid API (below); start from `topdown_world.tscn` or
  `isometric_world.tscn`.
- **Tests** in `tests/` double as usage examples for every system below
  (`<godot> --headless --path . res://tests/<name>_test.tscn`; the two smoke
  tests need a real window).
- **Editions**: Dev / Release from one codebase (feature tags + `Build`);
  see [README.md](README.md) and `export.bat`.

## Where to find things

| I want... | Look at |
|---|---|
| Menus, overlay screens, tabs, the pause menu | `scenes/screens/` (`ScreenBase`, `UiKit`, `TabStrip`, `PauseMenu`) |
| ES/EN text switching | `scenes/screens/loc.gd` (`Loc`), `autoload/options_store.gd` |
| A player + free-roam movement, sprint | `scenes/player/`, `scenes/common/sprint_detector.gd`, `scenes/worlds/isometric_world/iso_player_mover.gd` |
| Health, attack arc, defeat | `scenes/common/` (`Health`, `PlayerCombat`, `HealthHud`) |
| Items, inventory, hotbar, equipment | `autoload/inventory.gd`, `scenes/inventory/` |
| Placing / breaking objects | `scenes/inventory/` (`ItemUse`, `PlacedObject`, `PlacementGhost`) |
| Pickups, drops, loot tables | `scenes/inventory/` (`ItemPickup`, `ItemDrops`, `NorthRoomLoot`) |
| Money | `autoload/gold.gd`, `scenes/world_chrome/gold_hud.gd` |
| Saving / loading | `autoload/save_store.gd`, `scenes/screens/save_slots_screen.gd` |
| Rooms and the world grid | `scenes/worlds/` (`RoomLayout`, both worlds) |
| NPCs, schedules, pathfinding, a shop vendor | `scenes/npc/` (`NPC`, `GridActor`, `NpcSchedule`, `WorldNpcs`), `scenes/screens/shop_screen.gd` |
| The arcade room, its 6 minigames, and the Coliseo | `scenes/inventory/arcade_machines.gd`, `scenes/screens/minigame_launcher.gd`, `scenes/screens/arcade_*.gd`, `scenes/worlds/coliseo/`, `autoload/teleport.gd` -- see "Arcade room, Coliseo & minigames" below |
| Shared minigame board/combat math | `scenes/screens/grid_skin.gd` (`GridSkin`), `scenes/common/battler.gd` (`Battler`), `scenes/screens/arcade_track.gd` (`ArcadeTrack`) |
| Day/night clock and lighting | `autoload/game_clock.gd`, `scenes/world_chrome/` |
| Debug tools (grid, hitboxes, clock controls) | `autoload/dev_tools.gd`, `scenes/world_chrome/` |
| Camera zoom buttons | `scenes/world_chrome/zoom_controls.gd` |
| Rebindable keys | `autoload/keybinds.gd`, `scenes/world_chrome/keybinds_panel.gd` |
| Dialogue | `addons/dialogic/`, `dialogic/`, `NPC.interact()` |
| Character sprites | `scenes/common/character_sprite.gd`, `assets/characters/CHARACTER_SPRITES.md` |

## UI / flow

- **Launch screen** — `scenes/launch_screen/` — splash with the project name;
  auto-advances after ~2s, no skip-on-input.
- **Main menu** — `scenes/main_menu/` — Jugar / Opciones / Salir.
- **Overlay screen system** — `scenes/screens/screen_base.gd` (`ScreenBase`) +
  `scenes/screens/ui_kit.gd` (`UiKit`) — generic dimmed-backdrop + centered
  panel chrome for any secondary screen. `ScreenBase.open()` adds a screen on
  top of whatever's current; screens emit `closed` (or their own signal) when
  done. `UiKit.add_hover_scale()` wires a reusable hover-in feedback (subtle
  scale-up + glow) onto any `Control` — used by Main Menu's buttons.
- **Choose World Type screen** — `scenes/screens/choose_world_type_screen.gd`
  — card-picker pattern (locked vs. selectable cards). Currently offers
  Top-Down and Isometric.
- **Options screen** — `scenes/screens/options_screen.gd` — master volume +
  fullscreen toggle, plus an ES/EN language toggle (see Language system
  below). Reads/writes through `autoload/options_store.gd` (`OptionsStore`),
  which applies changes live and persists them to `user://options.cfg`,
  applying the saved settings at boot regardless of whether Options is ever
  opened.
- **Language system** (placeholder, ES/EN only) — `scenes/screens/loc.gd`
  (`Loc`) + `OptionsStore.language`/`set_language()`. Two tracks, since the
  project mixes hardcoded menu chrome with (eventually) real Dialogic
  content:
  - Static UI chrome (menu/screen titles, button labels) is a hand-rolled
    `Loc.t(text)` dictionary lookup, keyed by the Spanish source string as
    authored in code (Spanish is the project's current default/majority
    language) — returns the English translation when
    `OptionsStore.language == "en"`, otherwise a no-op. `UiKit.label()`/
    `body_text()`/`button()`/`tab_button()` already call `Loc.t()`
    internally, so most screens translate for free just by building through
    those helpers; anywhere text is set another way (raw `Label`/`Button`,
    or text read straight off a `.tscn`) calls `Loc.t()` explicitly — see
    `main_menu.gd` and `keybinds_panel.gd`.
  - `set_language()` also calls `TranslationServer.set_locale()`, so
    Dialogic dialogue (and anything else using Godot's own Translation
    system) picks up the language automatically once real translation
    catalogs exist — Dialogic ships its own CSV/PO translation workflow for
    this (Project Settings > Dialogic > Translation), not yet set up for
    the placeholder timeline.
  - `PauseMenu` and `KeybindsPanel` live resident (built once, toggled via
    `visible`), so they listen for `OptionsStore.language_changed` and
    re-translate their already-built labels in place; every other screen is
    freshly instantiated via `ScreenBase.open()` on each open and just picks
    up the current language next time it's built.
- **Shared Pausa/Inventario/Social/Minimapa/Keybinds/Opciones menu** —
  `scenes/screens/tab_strip.gd` (`TabStrip`, a generic reusable tab strip —
  named to avoid colliding with Godot's own built-in `TabBar` control) +
  `scenes/screens/pause_menu.gd` (`PauseMenu`) — lives resident inside
  `scenes/world_chrome/world_chrome.tscn`, toggled by `visible` rather than
  spawned/freed like `ScreenBase` screens. ESC opens it on the Pausa tab, E
  (`toggle_stats`) opens it on the Inventario tab; once open, every tab is
  reachable by clicking regardless of entry point. Opening it is a **real
  pause** (`get_tree().paused = true`) — `PauseMenu` is the only node under
  `WorldChrome` set to `PROCESS_MODE_ALWAYS`, so everything else (NPCs,
  `GameClock`/day-night, etc.) freezes for free with no per-node opt-out
  needed. The Keybinds panel (`scenes/world_chrome/keybinds_panel.gd`) now
  lives as the Keybinds tab instead of its own E-toggled overlay. Inventario
  is a slot grid backed by the Inventory autoload (see Items below), the 8 equipment slots and a character preview
  panel playing the `Rotate` sheet (see Character sprites
  below): ◀/⏸/▶ buttons under it — while playing, ◀/▶ flip which way the
  loop spins (`CharacterSprite.speed_scale` ±1); while paused (`speed_scale`
  0), ◀/▶ instead step it one frame at a time via `sprite.frame` directly,
  for manually posing it. Also has its own "Ver info de jugador" button
  (filling what used to be an empty reserved box) opening the player's
  Info panel -- see Social tab below, same component reused for the player.
- **Social tab** — Stardew-style: one row per known Favor character_id
  (`PauseMenu.FAVOR_CHARACTER_IDS`) plus one for the player ("Jugador"): the
  name on the left and (NPCs) a `HeartsRow` on the right -- one heart per Favor
  level (`Favor.MAX_LEVEL` = 5), filled hearts in the theme's main color
  (`UiKit.ACCENT`), empty ones dark -- refreshed live on `Favor.favor_changed`.
  Clicking a row opens a full-window `CharacterScreen`
  (`scenes/screens/character_screen.gd`, on its own CanvasLayer above the
  pause menu): a portrait stand-in (the spinning sprite in the NPC's tint),
  the name, big hearts (the next heart is shaded partway by the points toward
  it) and the level/points, with `CharacterInfoPanel`
  (`scenes/screens/character_info_panel.gd`) filling the right. Esc (or Volver)
  returns to the pause menu still open underneath; a second Esc is the pause
  menu's own. The panel has: an Info tab (an NPC's bio + Favor level/points, or -- player mode,
  `character_id == ""` -- HP/Gold/equipped defense) and, NPCs only, a Gustos
  tab (the `GiftScreen.TAG_MULTIPLIERS` legend plus the NPC's reaction to
  every item ALREADY given them, grouped loved/liked/neutral/disliked/hated;
  the rest stays hidden) and a Horario tab (the NPC's `NpcSchedule` as
  "05:00  Tienda" lines, locked until Favor level
  `NpcProfiles.SCHEDULE_UNLOCK_LEVEL` = 3). Per-NPC data (bio, item
  reactions, which schedule) lives in `scenes/npc/npc_profiles.gd`
  (`NpcProfiles`); discovered reactions are stored per character by
  `Favor.record_gift()`/`known_gifts()` and saved with the rest of Favor. `PauseMenu._show_character_panel(character_id)` is the single
  entry point both the Social list AND the Inventario tab's own player
  button call.

## Player, combat & movement

- **Shared player controller** — `scenes/player/player.gd`/`.tscn` — free-roam
  `CharacterBody2D` with corner-assist movement (softens tight-corner turns
  so they don't need pixel-precise alignment), driven by the
  `move_left/right/up/down` input actions. Used by Top-Down. Only the player
  moves this way (vector-summed, free-roam) — NPCs are always grid-only, see
  below. Speed 165 px/s (`Player.SPEED`).
- **Isometric player movement** — `scenes/worlds/isometric_world/iso_player_mover.gd`
  (`IsoPlayerMover`) — the same free movement, except WASD is projected onto
  the room's own screen-diagonal axes instead of straight up/down/left/right,
  so it still reads as N/S/E/W on the diamond while keeping vector-summed
  blending. The world script derives which grid delta lands in which screen
  quadrant from the TileSet's actual projection (`_classify_axes()`), rather
  than assuming Godot's `tile_layout` sign convention. W = north = screen
  top-left, S = bottom-right, A = west = bottom-left, D = east = top-right.
- **Sprint** — `scenes/common/sprint_detector.gd` (`SprintDetector`) — hold
  `sprint` (Left Shift, rebindable) or double-tap a movement key (latched until
  movement stops) for `SPRINT_MULTIPLIER` (1.6x) speed and the `Run` sheet.
  Shared by both movers. NPC steps are timed as distance / `Player.SPEED`, so
  patrols always match the player's walk.
- **Health & combat** — `scenes/common/health.gd` (`Health`, reusable HP
  component with `changed`/`died`), `player_combat.gd` (`PlayerCombat`, shared
  by both movers: player HP, damage, defeat flow, Attack arc), `health_hud.gd`
  (top-right bar + defeat overlay), `world_health_bar.gd` (bar above damaged
  hostiles). Attack = directional arc (72px, +-60 degrees around facing, one
  swing per Attack animation) for 25 damage plus the selected tool's
  `damage_bonus`; a tool with `can_break` also breaks placed objects in the arc.
  Movement drops to 10% while the Attack animation plays. Worn equipment's
  `defense` is subtracted from damage taken (never below 1). HOSTILE NPCs (100
  HP) hit back by contact (10 dmg / 1.2s) and fade out on death; INTERACTABLE
  NPCs ignore damage. Player at 0 HP shows the defeat overlay (Reintentar
  reloads the scene).
- **Click-to-attack / click-to-interact** — left click plays `Attack`, right
  click plays `Interact`, facing `CharacterSprite.get_current_direction()`, for
  one playthrough (timed by `get_animation_duration()`) before Idle/Walk resume.
  Clicks route to a target: each NPC's `ProximityArea` doubles as its interact
  hitbox — `NPC.player_range_changed` is wired (by the world / `WorldNpcs`) to
  the player's `set_nearby_npc()`, which tracks NPCs in range; Interact calls
  `interact()` on whichever entered range most recently. With no NPC in range,
  interact does whatever the selected item does (see Items below). Movers also
  have `set_movement_locked()`, used while a dialogue or the shop is open.

## Items, inventory & money

- **Inventory** — `autoload/inventory.gd` (`Inventory`: 42 slots (6x7) of Item +
  count + origin TAG, `add`/`place_at` (both take an optional trailing
  `tag`) with stacking/overflow, `move` = move/merge/swap, `remove_at`,
  `use_slot`, `changed`; 8 equipment slots, `equip_from_slot` /
  `unequip` / `equip_cursor_item` / `take_equipped` / `equipped_defense()`;
  `active_slot` for the hotbar), `scenes/inventory/` (`Item` resource, `ItemDb`
  registry — add new items to its preload list, item `.tres` files in
  `items/`). `max_stack()` is per CATEGORY, not per item (`Item.
  default_max_stack()`): CONSUMABLE caps at 25, PLACEABLE/MATERIAL at 99
  (Stardew-style, fixtures like the Workbench included — stacking in the BAG
  is harmless since placing one still spawns its own standalone
  `PlacedObject`), TOOL/CLOTHES/CONSUMABLE_RARE/UNTAGGED stay at 1 (worn/
  wielded/unique one at a time). Origin tags (`Inventory.TAG_CRAFTED`/`TAG_LOOTED`/`TAG_MOB_DROP`,
  `""` = bought/starting/unknown, `get_tag(slot)`, `tag_label(tag)`) mark
  WHERE a stack came from -- set by `CraftingScreen` (crafted output),
  `NorthRoomLoot`/`ItemPickup.spawn()` (world loot), and `NPC._drop_loot()`
  (mob drops); carried through drops/re-pickup (`ItemDrops`, `ItemPickup`'s
  own `tag` field) and save/load (`Inventory.to_data()`/`from_data()`). Two
  stacks of the SAME item but DIFFERENT tags never merge (`add`/`place_at`/
  `move` all check both) — GiftScreen is what actually reads a stack's tag
  for Favor purposes (see Gifts below); `InventorySlot` shows it too, a
  small corner badge (`Inventory.tag_color(tag)`) plus a tooltip line
  (`Item.tooltip(tag)`), skipped entirely for an untagged ("") stack.
  The Inventario tab (`InventorySlot`/`EquipmentSlot`, driven by
  `InventoryPanel`) uses the SAME Minecraft cursor-carry click model as
  `CraftingScreen` (see Crafting below) — left click moves a whole stack,
  right click half/one, holding a button while crossing slots paints them,
  double left-click gathers matching stacks onto the cursor; clicking outside
  the whole window throws the held stack away. Replaced the old native-Godot
  drag-and-drop, which can't coexist with drag-paint and had gone flaky for
  reorganizing. Shows the 8 equipment slots either side of a rotating
  character preview.
- **Item categories & using items** — `Item.Category` (TOOL, CONSUMABLE, CLOTHES,
  PLACEABLE, UNTAGGED) decides what an item does; `ItemUse.interact_with_active()`
  is what the interact button does with the SELECTED hotbar item (consumable: use
  one; clothes: wear; placeable: place on the mouse's grid cell) once no NPC/
  fixture takes the click. `Player`/`IsoPlayerMover`'s `_current_target_npc()`
  decides that: an in-range NPC or interact-hooked `PlacedObject` (Workbench,
  arcade machines) always wins over using/placing the held item, checked BOTH
  via the enter/exit-tracked proximity list AND a fresh distance scan every
  press — the fresh scan matters because a fixture/NPC that's existed since
  `world._ready()` can take several physics frames to register overlap with a
  body that just arrived in a busy scene, and a quick Interact press in that
  window used to lose the race and fall through to placing a block instead
  (a real bug). Tools act on the attack button (`PlayerCombat.attack`).
  Clothes go in the equipment slots. Untagged does nothing. Add an item: a
  `.tres` in `scenes/inventory/items/` (an `Item` resource), then list it in
  `ItemDb`.
- **Placeables** — `PlacedObject` (solid StaticBody2D on the world's cell
  footprint: one flat tile in Top-Down, a one-cell-tall cube in Isometric) and
  `PlacementGhost` (green/red cell preview). `ItemUse.can_place` needs floor, a
  free cell, reach, no NPC on/near/heading to it, and no overlap with the player.
  Each placed object blocks its cell for NPC pathfinding (see NPCs) and is saved
  (item + cell). A tool with `can_break` takes it back as a pickup.
- **Hotbar** — `scenes/inventory/hotbar_hud.gd` (`HotbarHud` in WorldChrome):
  inventory slots 1-12 as a bottom row, `hotbar_1..12` actions on the number
  row by physical key position (Minus/Equal = ' and ¿ on Latin American),
  labeled with what's printed on the player's own layout. A key press — or a
  click on the slot — SELECTS it (`Inventory.active_slot`, thick white border);
  it doesn't use the item, that's what interact/attack do with it.
- **Pickups, drops & loot** — `ItemPickup` is an Area2D item on the floor (walk
  over = collect, retries while the inventory is full, "+N Name" toast).
  `NorthRoomLoot` is the shared loot table and the mobs' drop tables, in room
  coordinates each world converts to its own grid. `ItemDrops.drop_from_slot`:
  Q on the active slot, Ctrl+Q the whole stack, or (Inventario tab) picking a
  stack up and clicking outside the whole window (see `InventoryPanel`); a
  drop at the player's feet needs the player to step off before it can be
  collected. Dropped items are flagged `dropped` and saved by
  position. `NPC.drop_table` = [[item id, min, max, chance], ...] rolled on
  defeat. The north room's mobs are `NorthRoomLoot.MOBS`.
- **Gold** — `autoload/gold.gd` (`Gold`: `value`, `add`, `spend` (refuses when
  short), `can_afford`, `changed` signal). `GoldHud` (top-right, under the health
  bar) shows it; saved by SaveStore. Vendors build on `spend`/`add`.
- **Favor** — `autoload/favor.gd` (`Favor`), per-`character_id`
  relationship meter, tiered 1..`MAX_LEVEL` at `POINTS_PER_LEVEL` points/tier.
  `add_favor(character_id, amount)` (amount can be negative — points clamp
  at 0, no auto-delevel), `add_level()` (devtool-only whole-tier jump),
  `get_level`/`get_points`, `favor_changed` signal; saved by SaveStore. No
  Social-skill multiplier or portrait-tier gating here (the-hub has neither
  a skills system nor real portrait art) — just the level/points core.
  `talking_to` (set by `NPC.interact()`, cleared when the timeline ends) +
  `add_favor_to_talker()` / `add_favor_once_per_day_to_talker()` let ONE shared
  timeline reward whichever NPC is speaking; `has_met()` / `mark_met()` keep
  the one-shot intro flag in the saved per-NPC entry. Driven from Dialogic
  timelines via a `do Favor.add_favor_to_talker(...)` Call event
  on a choice branch (see `dialogic/timelines/npc_intro_placeholder.dtl`'s 3
  answers — friendly/rude/neutral — for the pattern). Shown in `PauseMenu`'s
  own Social tab (live via `favor_changed`) and, devtool-gated (`show_favor`
  flag), a flat-number readout just above the Dialogic textbox for whoever's
  currently speaking (`scenes/world_chrome/favor_dialogue_overlay.gd`) —
  deliberately a bare number, no bar/icon, so a single choice's effect is
  legible while testing.
- **Gifts** — `NPC.favor_id` (default `""`, opted in per-NPC — Orange/
  "Wanderer" and YellowNPC/"Passerby" so far) + `can_receive_gifts()` gate a
  new `gift` input action (G by default): pressing it opens
  `scenes/screens/gift_screen.gd` (`GiftScreen`) for EVERY nearby giftable
  NPC, not just the closest — `Player`/`IsoPlayerMover`'s
  `_nearby_giftable_npcs()` (closest first) collects them all. If more than
  one is in range, a selector row of tab buttons (one per candidate's
  `favor_id`) lets the player pick who the gift actually goes to, defaulting
  to the closest. The list is one row per (item, origin tag) combination
  actually owned (see Inventory's origin tags below — the SAME item from two
  origins is two separate rows, since Inventory itself never merges them),
  built via `scenes/screens/gift_stock_row.gd` (`GiftStockRow`, a
  `ShopStockRow` sibling — icon/name/owned count/origin label, but a "+N"
  favor amount instead of a coin+price, since a gift isn't a purchase).
  Giving one away removes 1 from that specific stack and calls
  `Favor.add_favor(current_npc.favor_id, favor)`, where `favor` is
  `GiftScreen.GIFT_FAVOR` scaled by `TAG_MULTIPLIERS[the stack's tag]` — a
  self-found/crafted/hard-won item is worth more Favor than one just bought
  (`""`/baseline ×1.0, crafted ×1.5, looted ×1.25, mob-drop ×2.0) — same
  and then by the NPC's reaction to that item (`NpcProfiles.REACTION_MULTIPLIERS`:
  loved x2, liked x1.5, neutral x1, disliked x-0.5, hated x-1 -- negative docks
  Favor). The row's "+N" shows the tag-only baseline, so a reaction stays a
  surprise until the gift is given.
- **Repeatable chat** — `NPC.chat_timeline_path` (only set on YellowNPC so
  far) + `_has_met`: the FIRST Interact still plays `timeline_path`'s
  one-shot intro; every Interact after that plays `chat_timeline_path`
  instead if one's set (short, non-branching, repeatable —
  `dialogic/timelines/npc_chat_placeholder.dtl`), else `timeline_path` just
  keeps playing every time like before. Grants a small trickle via
  `Favor.add_favor_once_per_day(character_id, amount)`, which piggybacks a
  `"last_chat_day"` key onto the same per-`character_id` entry
  `add_favor()` already uses (saved by SaveStore for free) and no-ops if
  that character already got the trickle this `GameClock.current_day` — no
  farming it by re-chatting back to back.
- **Crafting** — a Workbench fixture (`Item.opens_crafting`, standing in the
  shop room via `scenes/inventory/shop_fixtures.gd`'s `ShopFixtures`, both
  worlds) opens `scenes/crafting/crafting_screen.gd` (`CraftingScreen`) on
  Interact: a 4x4 SHAPED grid, Minecraft rules —
  `scenes/crafting/craft_recipe.gd`/`craft_db.gd` (`CraftRecipe`/`CraftDb`,
  same declarative-resource registry shape as `ItemDb`/`CardDb`) match a
  recipe at ANY translation offset inside the grid, but every other cell must
  be empty (translate-only, no rotation/mirroring). 3 demo recipes: 2x2
  `stone_block`/`wood_block` squares and an asymmetric 3x3 `wooden_pickaxe`.
  Interaction is a click model (`scenes/crafting/crafting_slot.gd`) shared
  with the Inventario tab (`InventoryPanel`, see Inventory above), NOT native
  Godot drag-and-drop: left click moves a WHOLE stack on/off a floating
  cursor; right click moves HALF a stack (empty cursor) or exactly ONE (held
  cursor). Holding a button and DRAGGING across several slots paints all of
  them at once: right-drag places one per slot as the mouse crosses it;
  left-drag splits the held stack into equal parts across every slot crossed,
  on release. Doesn't close on right-click like Shop/Gift do (right-click IS
  the split/paint gesture here — see `CraftingScreen._input()`'s own doc
  comment for the bug that caught). `Inventory.place_at(slot, item, count)`
  backs placing into one specific slot (unlike `add()`'s first-empty-slot
  search). Every ingredient leaves Inventory the moment it's picked up onto
  the cursor or dropped in a cell; `close_screen()` returns the whole grid +
  cursor to Inventory (or drops in the world if it doesn't fit) — nothing is
  ever silently lost. Locks player movement like Shop/Gift; doesn't pause the
  tree like a `MinigameLauncher`.
- **Save/load** — `autoload/save_store.gd` (`SaveStore`, 3 JSON slots in
  `user://saves/`, format `VERSION` 2) + `scenes/screens/save_slots_screen.gd`
  (`SaveSlotsScreen`, SAVE/LOAD modes; in its own high CanvasLayer set to
  PROCESS_MODE_ALWAYS so it works above the pause menu). Loading =
  `load_slot()` stashes `pending` and changes scene; the world's `WorldChrome`
  then calls `apply_pending()` deferred (after the room's own `_ready`). Saved:
  world, clock, gold, favor, player pos + hp, inventory, active hotbar slot,
  equipment, placed objects, collected pickups, dropped items, hostile NPC
  hp/defeated (by node name). To save something new: add it to
  `save_to_slot()` and restore it in `apply_pending()`.
- **Achievements** — `autoload/achievements.gd` (`Achievements`), BOTH scopes
  at once (Stardew per-save stats feeding a Steam-style global list): the
  GLOBAL list (`_state`, `is_unlocked()`) is account-wide, persisted to its
  own `storage_path` JSON file entirely separate from `SaveStore` — once
  `report(id)` unlocks one there it stays unlocked forever, independent of
  save slot or a new game. The SAVE-scoped list (`_save_state`,
  `is_unlocked_for_save()`) tracks only the CURRENT save's own history,
  round-tripped through `SaveStore.snapshot()`/`apply_pending()` the same way
  as Gold/Favor, reset on a brand new game — it can legitimately lag behind
  the global list. `report(id)` always updates the save-scoped state; it only
  additionally persists + fires the `unlocked` signal (the toast) the first
  time that id is EVER unlocked globally, so catching a save up to an
  already-globally-unlocked achievement doesn't re-pop the toast. The trigger
  CONDITIONS themselves always read live per-save state either way — most of
  the 15 starter achievements (`ACHIEVEMENTS`) wire up straight from existing
  signals in `_ready()` (`Gold.changed`, `Favor.favor_changed`,
  `GameClock.day_started`, `Inventory.equipment_changed`); the rest get a
  one-line `report()` call at the moment they happen (`MinigameLauncher.win()`,
  crafting/shop/combat/Coliseo-survival). `clear_all_minigames` auto-derives
  once the last of the 6 individual minigame-clear achievements lands, no
  minigame needing to know about the other 5. `progress(id, for_save)` gives a live
  (current, target) for the handful with a meaningful partial state
  (`for_save` makes the boolean/"cleared all" cases read this save's own state). Fronted
  by two entry points into `scenes/screens/achievements_screen.gd`
  (`AchievementsScreen`, a `Scope` enum): the south room's achievements
  pedestal (`Item.opens_achievements`, same `PlacedObject` pattern as
  `opens_crafting`/`sleeps`) opens it in SAVE scope; the main menu's "Logros"
  button opens it in GLOBAL scope (`open_global()`, no player to
  movement-lock). Either way it's a grid of flat-color squares (locked =
  faint outline, unlocked = its own color, no icon art yet) each with a thin
  progress bar along its bottom edge (GLOBAL scope just shows full/empty, no
  live per-save metric to read from the main menu), an overall counter, and
  click-for-detail. Every GLOBAL-first unlock also spawns
  `scenes/common/achievement_toast.gd` (`AchievementToast`) — a brief
  "¡Logro desbloqueado!" popup with a synthesized ding (a tone built in code,
  no audio asset), stacking downward if several land close together (routine
  for `clear_all_minigames`) instead of overlapping.
- **Minimap** — a south room pedestal (`Item.opens_minimap`, same
  `PlacedObject` pattern as the others) opens
  `scenes/screens/minimap_screen.gd` (`MinimapScreen`) +
  `scenes/screens/minimap_view.gd` (`MinimapView`, the actual drawing —
  same "screen hosts a custom-draw Control" split as ArcadeShooter/
  ArcadeShooterBoard). Always a flat top-down view built straight from
  `RoomLayout.floor_cells(thick)` (room coordinates, shared by both world
  variants) regardless of which world is actually live — `thick` is read
  once at open time from the live world's `grid_is_isometric()`, since the
  two variants' room offsets genuinely differ. Each floor tile is a flat-color
  `TILE_PX` (10px) block colored from the live UI theme; every `PlacedObject`
  is drawn on it in its own `Item.color`; the player is an arrow pointing
  the way they face; a "Mostrar NPCs" toggle draws a small dot per
  `npcs`-group node, all tracking
  live positions every frame it's open (the player is movement-LOCKED while
  open, same as Achievements/Gift/Shop/SleepConfirm, but that doesn't stop
  the world's own NPCs patrolling in the background — this isn't a real
  `get_tree().paused`). New shared "world grid API" method,
  `grid_cell_to_uv(cell)` (both `topdown_world.gd`/`isometric_world.gd`
  implement it) — the inverse of each world's own `room_cell()`, plus its
  own inverse `grid_uv_to_cell(uv)`.
  **Fast travel** lives only on this pedestal's screen: hover highlights a
  room (`RoomLayout.area_of()`), click moves the player to the nearest free
  floor cell around that room's central spot and closes the screen (free,
  instant, the hub's 5 rooms only). The pause menu's **Minimapa** tab shows the
  same map view-only.
- **Audio** — `autoload/audio.gd` (`Audio`): background music + SFX
  plumbing. Two
  buses ("Music", "SFX", both sending to "Master") created at runtime, no
  `default_bus_layout.tres` needed. `play_main_theme()` is idempotent and a
  safe no-op today (no asset exists at `MAIN_THEME_PATH` yet); `play_sfx()`
  is the hook for any future one-shot effect. Volumes live on `OptionsStore`
  (`music_volume`/`sfx_volume`, persisted, "Música"/"Efectos" sliders in
  `OptionsScreen` beside the existing master one) — `Audio` just applies
  them to its own buses.
- **South Room** — a menu room (`RoomLayout`'s `"south"` case) reached
  through the hub's south doorway, fixtures spawned by
  `scenes/inventory/south_room_furniture.gd` (`SouthRoomFurniture`, mirrors
  `ShopFixtures`/`ArcadeMachines`): the bed (`Item.sleeps`, opens
  `SleepConfirmScreen`, skips to the next day and autosaves — also the
  project's first non-1x1 placeable, `Item.size` (1, 2)), the achievements
  pedestal and the minimap pedestal (see Achievements/Minimap above), and a
  sittable chair (`chair.tres`, `Item.sittable`) beside the bed: Interact sits the
  player on it (`SeatedState`, movement locked); a move key or Interact stands
  them back up where they were.

## Worlds, rooms & the grid

- **Shared layout** — `scenes/worlds/room_layout.gd` (`RoomLayout`) is the one
  layout both worlds build from, in room coordinates (u east, v north): a 10x10
  main room, a loot room to the north, an empty room to the east (the shop), and
  doorways. Walls are derived (the solid mass around the floors). The worlds
  differ on purpose (`thick` argument): Top-Down has Stardew walls (north = 1 roof
  + 3 face cells, sides/south = 2, rooms further apart); Isometric has simple
  one-cell walls. `RoomLayout.room_uv(area, across, up)` turns "east room, 2
  across, 3 up" into room coordinates, which is how shared content (loot,
  schedules) is written once.
- **World grid API** — implemented by both worlds; placeables, the ghost, the
  devtools grid and NPCs use it: `grid_cell_at(pos)`, `grid_cell_center(cell)`,
  `grid_cell_polygon(cell)`, `grid_cell_is_floor(cell)`, `grid_is_isometric()`,
  `room_cell(area, across, up)`, `set_cell_blocked(cell, blocked)` and the shared
  `nav_grid` (an `AStarGrid2D`).
- **Top-Down world** — `scenes/worlds/topdown_world/` — flat-color rooms (no
  tiles/textures) in a 3/4 "Stardew" view: 32px cells, a checkered floor, walls
  drawn by `TopdownFloor` as a roof strip over a 3-cell face (north side) or plain
  2-cell roof (sides/south), with merged `StaticBody2D` wall collision. Free-roam
  movement. Its `Background/Void` full-rect `ColorRect` needs `mouse_filter =
  MOUSE_FILTER_IGNORE` explicitly — a `Control`'s default filter is `STOP`, so a
  full-screen decorative `ColorRect` silently swallows every click in the game
  (found while wiring click-to-attack: nothing errored, clicks did nothing).
  Same fix applies to Isometric's `Background/Void`.
- **Isometric world** — `scenes/worlds/isometric_world/` — the same rooms, built
  procedurally on an isometric `TileSet` (`assets/tiles/iso_tileset.tres`, 64x32
  diamond floor, walls 64x96 pillars standing on their cell). Two `TileMapLayer`s
  (floor at `z_index` -1 — the root is y-sorted, so without it anything north of
  y = 0 draws under the floor — and y-sorted walls). Walls are one cell wide and
  two cube-heights tall; a placed block is one cube-height.
- **North room & east room** — the north room is the collection room (loot
  pickups + two mobs with drop tables); the east room is the shop, with the
  vendor and the orange NPC's shop spot. Cameras and the isometric devtools grid
  cover every room.

## NPCs

- **Grid-stepped actor base** — `scenes/npc/grid_actor.gd` (`GridActor`) —
  one-cell-at-a-time tweened movement, room-shape-agnostic: takes a
  `cell_to_world: Callable` so the same class drives NPCs on the isometric
  diamond grid (`TileMapLayer.map_to_local`) and Top-Down's square grid
  (cell centres). NPCs are **always** grid-only — never free-roam.
- **Generic NPC** — `scenes/npc/npc.gd`/`.tscn` — extends `GridActor`. Default
  behavior patrols between two cells (`configure_at_cells()`), pausing at each
  end; with an `NpcSchedule` (`set_schedule()`) it follows a time-of-day plan
  instead. Reacts to the player entering its `ProximityArea` with a squash
  tween — that Area is also the interact hitbox. Three types (`NPCType`):
  - **INTERACTABLE** (default) — Interact opens Dialogic on `timeline_path`
    (a placeholder timeline, see Dialogic below), freezing the NPC and the
    player's movement until `Dialogic.timeline_ended`.
  - **HOSTILE** (red tint) — never opens dialogue; has HP, takes damage from the
    Attack arc, hits by contact, may carry a `drop_table`.
  - **VENDOR** — `stationary`; Interact opens `ShopScreen`
    (`scenes/screens/shop_screen.gd`): a Comprar/Vender toggle over a
    scrollable stock list (icon, name, coin + price, action button), plus a
    column of category-filter tabs (`ShopCategoryTab`) sticking out of the
    panel's left edge, Minecraft-creative-inventory style (a representative
    item's swatch/icon per tab, no text, category name as the tooltip).
    Stock is per-vendor now: `vendor.vendor_stock` if the NPC set one, else
    every `ItemDb` item with `price > 0` (the fallback, so a plain VENDOR
    needs no config); the header shows `vendor.shop_name` ("Tienda" by
    default). See Schedules above for the two vendors this backs (Vendor:
    fallback/everything; Blacksmith: its own curated `vendor_stock`). Buying
    spends `Gold` and calls `Inventory.add()`; selling reverses that at half
    price (rounded down, min 1), removed from whichever slot holds the item.
    Feedback text (can't-afford / inventory-full / bought / sold) shows
    under the list for 2s. Closes with Close, Interact or Esc; locks the
    player while open.

  Independent of type, an NPC with a non-empty `favor_id` (see Gifts above)
  can also receive the `gift` action regardless of INTERACTABLE/VENDOR/HOSTILE
  — `can_receive_gifts()` is the actual gate, not `npc_type`.
- **Pathfinding** — every NPC in a world shares one `AStarGrid2D` (`nav_grid`,
  built by `WorldNpcs.build_nav_grid()` over all rooms: walls and the void are
  solid). `PlacedObject` calls the world's `set_cell_blocked()` on spawn/break,
  so NPCs walk around whatever the player builds; a blocked target is approached
  as far as possible (`allow_partial_path`) and NPCs re-plan when a step turns
  out blocked.
- **Schedules** — `scenes/npc/npc_schedule.gd` (`NpcSchedule`): a list of
  `[start hour, action]` on `GameClock.get_clock_hour()` (the action in effect is
  the latest whose start passed; the small hours carry the last one over).
  Actions: `NpcSchedule.spot(area, across, up)` (walk to and wait at a room spot)
  and `NpcSchedule.follow()` (keep pathing to the player, re-planned every step,
  stopping next to them). `scenes/npc/world_npcs.gd` (`WorldNpcs`) holds the
  four placeholder NPCs both worlds share and `setup()`s them:
  - **Orange** (the scene's `NPC`) — shop <-> main room, changing at 7, 10, 13,
    16, 19 and 22h. `favor_id` "Wanderer" -- giftable, a 2nd real NPC (besides
    Yellow) to test Favor/Gift-multiplier differences against.
  - **Yellow** (`YellowNPC`) — stands at its home spot, follows the player
    9:00-10:00, then goes home. `favor_id` "Passerby".
  - **Vendor** (`VendorNPC`, teal) — stands in the shop, sells every `ItemDb`
    item with a price (no `vendor_stock` set — the fallback, see Shop below).
  - **Blacksmith** (`BlacksmithNPC`, brown, its own spot in the shop) — sells
    only its own `vendor_stock` (tools + clothes, `WorldNpcs.blacksmith_stock()`)
    under its own `shop_name` ("Herrería") — proves `ShopScreen`'s stock is
    per-vendor, not one shared list (was a deferred item, now done).
  An NPC starts where its plan says it should be right now. To add one: write a
  schedule, `_spawn` + `_schedule` it in `WorldNpcs.setup()`. NPC positions
  aren't saved; the plan puts them back.
- **Character sprites** — `scenes/common/character_sprite.gd`
  (`CharacterSprite`) + `scenes/common/directional_facing.gd`
  (`DirectionalFacing`) — directional `AnimatedSprite2D` driven by the
  `Template-<AnimationType>-Sheet.png` naming convention, with a tint
  (`modulate`) so one sheet can cover many recolors. `DirectionalFacing`
  picks which movement key "wins" for the player's facing/animation when
  several are held. **Full spec (row layout, per-world direction mapping,
  naming rules) is in
  [assets/characters/CHARACTER_SPRITES.md](assets/characters/CHARACTER_SPRITES.md)
  — read that before touching this system.** Tints: Player blue, NPC orange,
  hostile red, yellow follower, teal vendor, and two colored mobs.
- **Placeholder iso tile generator** — `tools/gen_iso_placeholder_tiles.gd` —
  `@tool` `EditorScript` that (re)draws the flat-colour 64x32 diamond floor and
  64x96 pillar wall tiles (File > Run in the editor). Swap for real art later.

## World chrome (day/night, devtools, HUD, keybinds)

`scenes/world_chrome/world_chrome.tscn` bundles the systems below into one
instanceable scene — both worlds include it as a child (it also restores a
pending save, see Save/load):

- **Day/night ambient lighting** — `day_night_lighting.gd` on a
  `CanvasModulate`, driven by `GameClock`. Samples `day_night_gradient.tres`
  (offset 0..1 = 00:00..24:00) every frame for a continuous colour fade;
  also eases a screen-edge vignette (`atmosphere_vignette.gdshader`) and
  fades any `PointLight2D`s down during the day. Ships with a built-in
  fallback gradient if none is assigned. Rooms start at 5:00 AM (dawn-ish,
  intentionally a bit dark) — use the devtools hour/day controls below to
  jump forward.
- **GameClock** (`autoload/game_clock.gd`) — continuous real-time day clock
  in in-game hours (20h/day, 5:00 AM to 1:00 AM, 40 real seconds per game
  hour), pauses automatically while a Dialogic timeline is running.
  `get_clock_hour()` is what NPC schedules read. Devtool hooks: `add_hours()`,
  `add_days()`, `cycle_speed()` (1x/2x/4x/0.5x); `get_state()`/`set_state()` for
  saving.
- **Clock HUD** — `clock_hud.gd`, always-visible "Day N (weekday) / HH:MM
  (day|night)" readout, top-left. Hour/day/speed control buttons only show
  while the Devtools tab's "Mostrar controles del reloj" is checked.
- **Gold HUD** — `gold_hud.gd`, the `Gold` amount with a placeholder coin,
  top-right under the health bar.
- **Zoom controls** — `zoom_controls.gd`: "-"/"+" buttons (bottom-right,
  0.4x-2.0x in 0.2 steps) move `OptionsStore.world_zoom` (`zoom_by()`), which
  the current `Camera2D` follows; hidden during Dialogic dialogue.
- **GUI scale & world zoom** — two separate persisted options in Opciones
  (`options.cfg`). "Escala de interfaz" (`OptionsStore.ui_scale`, steps 75/
  100/125/150%) drives `Window.content_scale_factor`; "Zoom del mundo"
  (`world_zoom`, the same value the "-"/"+" buttons move) is the camera zoom.
  `content_scale_factor` also scales the world, so every `Camera2D` (the live
  one and any entering the tree, via `node_added`) gets `world_zoom /
  ui_scale` (`OptionsStore.camera_zoom()`): the GUI grows, the world keeps its
  size. A bigger GUI scale shrinks the logical viewport, so tall panels
  scroll instead of overflowing: `ScreenBase.build_panel()` (body in a
  `ScrollContainer`, height capped by `_fit_scroll()`), the pause menu's
  Opciones tab, and every minigame (`MinigameLauncher` wraps its content);
  High Value Target's palette is an `HFlowContainer` that wraps.
- **Hotbar HUD & placement ghost** — `scenes/inventory/hotbar_hud.gd` and
  `placement_ghost.gd` live here too (see Items).
- **DevTools** (`autoload/dev_tools.gd`) — named debug flags (`FLAGS`:
  show_grid, show_hitboxes, show_clock_controls) with `get_flag()`/
  `set_flag()`/`changed`. Dev edition only (see `Build`): F1
  (`toggle_devtools`) opens the pause menu on its **Devtools tab**, one
  checkbox per flag (add a flag by appending to `FLAGS`) plus buttons: give test
  items, clear inventory, give 100 gold.
- **Devtools grid overlay** — `devtools_overlay.gd`, spreadsheet-style world
  grid (labels via `GridRef`). Square by default (`GridRef.TILE_SIZE` = 32, the
  Top-Down cell); a world can provide `devtools_grid_cells()`/
  `devtools_cell_polygon(cell)` to draw its own cell shape (the isometric room
  does, so the grid is diamonds matching its tiles).
- **Hitbox overlay** — `hitbox_overlay.gd`, every collision shape and tile/
  polygon collider color-coded (player green, NPCs orange, Area2Ds cyan, placed
  objects purple, walls red) plus fading flashes for the Attack arc (yellow) and
  hostile contact hits, fed by `DevTools.report_arc()`/`report_circle()`.
  (Known: some shapes look off, see TODOs.txt.)
- **GridRef** (`autoload/grid_ref.gd`) — spreadsheet-style coordinate helper
  (`cell_to_label`, `ref_to_cell`, `ref_to_world`, `rect_from_refs`). `0 0` is
  the origin; columns run `A, B, C...` one way and `-A, -B...` the other, rows
  are signed numbers (`A5`, `-A-1`, `0 3`).
- **Keybinds** (`autoload/keybinds.gd`) + **Keybinds panel**
  (`keybinds_panel.gd`) — live rebindable action list (movement, sprint, attack/
  interact mouse buttons, hotbar 1-12, drop item, pause, inventory, devtools,
  dialogue), conflict highlighting, save/reset to `user://keybinds.cfg`. Add an
  entry to `Keybinds.REBINDABLE_BINDINGS` (+ a label in `keybinds_panel.gd`) and
  it shows up automatically. Physical-position bindings (the hotbar) are labeled
  with the player's own keyboard layout.

## Arcade room, Coliseo & minigames

The west room (`RoomLayout.west_start()`, a `"west"` case in `room_uv()`/
`area_of()`) is the arcade: a walk-up-and-interact hub for 6 self-contained
minigames, plus a back door to a separate wave-survival side room. All of
it is built and playable now (see CHANGELOG's 1.3.2 through 1.4.1).

- **Arcade machines** — `scenes/inventory/arcade_machines.gd`
  (`ArcadeMachines.spawn_all()`) places one `PlacedObject` fixture per
  minigame (3 a side flanking the room's walkway) in both worlds, from one
  shared `[item id, across, up]` layout list. Each machine is an ordinary
  `Item` (`scenes/inventory/items/arcade_*.tres`: `unbreakable = true` +
  a `minigame_id`) — `PlacedObject.spawn()` wires an interact
  `ProximityArea` for it automatically whenever `Item.minigame_id` isn't
  empty, the same "nearest interactable" tracking NPCs use (see NPCs
  above); Interact opens `MinigameLauncher.open(minigame_id, player,
  isometric)`.
- **MinigameLauncher** — `scenes/screens/minigame_launcher.gd` — a
  `CanvasLayer` (same shape as `PauseMenu`/`ShopScreen`) that really pauses
  the world, shows a per-`minigame_id` `Control` (`_build_content()`, one
  `match` arm per minigame — an unimplemented id falls through to a
  "coming soon" placeholder with a fake win button), and `win(amount)`
  adds `Gold` + shows feedback text on close. `MINIGAMES` is the id ->
  display-name map — a minigame's shown title can differ completely from
  its `minigame_id`/class/file names (e.g. `clash`'s machine shows as
  "High Value Target"; that's a purely cosmetic rename, cheaper than
  renaming every file for a display-only ask).
- **Shared board/combat helpers**, reused by every minigame below instead
  of each reinventing its own:
  - `GridSkin` (`scenes/screens/grid_skin.gd`) — draws a board's cells as
    diamonds (Isometric, 2:1, matching the hub's own 64x32 tiles) or
    squares (Top-Down): `cell_center()`/`cell_polygon()` (both take
    FLOATS, for mid-animation fractional positions), `draw_cell()`/
    `draw_block()` (a flat cell vs. a real 3D-looking cube/bevel, with an
    optional `height`), `board_size()`/`origin_offset()` (so a board
    Control sizes/centers itself before drawing anything), and
    `facing_from_delta()` (a moving unit's screen-space compass direction
    for `CharacterSprite`, isometric-diagonal-aware — mirrors
    `isometric_world.gd`'s own `_classify_axes()`).
  - `Battler` (`scenes/common/battler.gd`) — minigame-side HP/attack/
    defense (`setup()`, `take_damage()` always deals >= 1 regardless of
    defense, `heal()`, `is_dead()`) — distinct from `Health` (the
    OVERWORLD's own hit-point node, no attack/defense math at all).
  - `ArcadeTrack` (`scenes/screens/arcade_track.gd`) — an ordered list of
    board "layers" (whole rows/columns) to visit, VERTICAL/HORIZONTAL
    (there-and-back along 2 opposite edges) or LOOP_CW/LOOP_CCW (one full
    lap of the border). Built for Color Shooter's travelling marker but
    generic — anything that wants "a unit walks a fixed route, acting on
    each step" can reuse it.
- **The 6 minigames** (`scenes/screens/arcade_*.gd` — one Board-owns-
  mechanics `*_board.gd` class plus one Game-owns-bookkeeping (energy/
  turns/win-lose) outer class per minigame, the same split throughout):
  - **Color Shooter** (`shooter`, `ArcadeShooter`/`ArcadeShooterBoard`/
    `ArcadeShooterUnit`) — a half-tiled 15x15, 6-color board; the
    dispenser is 4 MIXED-color columns of ammo tokens (5..40, a multiple
    of 5, EXCEPT each color's own first-dealt token -- topmost row,
    leftmost column tie-break -- which absorbs whatever's left so that
    color's total lands EXACTLY on its tile count, no leftover pile of
    unspent ammo once the board clears), only the front of a column ever
    launchable; an emptied column still renders a placeholder slot so it
    never collapses and shoves the rest of the row over. Returning
    shooters join a single SHARED waiting pool (`WAITING_CAPACITY`,
    unordered, any free spot -- not tied to any particular column;
    deploying one compacts the rest, and a returnee only loses if the
    whole pool is full). A launched shooter is a real tinted
    `CharacterSprite` NPC (`ArcadeShooterUnit`, same pattern as
    `ArcadeTowerDefenseTower`, ammo count floating live above its head)
    sliding a shared route (`_track_type`, an `ArcadeTrack.Type` -- only
    changeable while no shooter is travelling, since it applies to
    everyone at once), always facing the board's center, popping the
    OUTERMOST still-standing tile of its own color at each layer (costing
    1 ammo) and playing a real Attack swing plus a flying projectile dot
    on every hit. Any number of shooters can be out at once, throttled
    only by a small shared launch cooldown. Running out of ammo mid-lap
    despawns a shooter; surviving a full lap with ammo left tries to join
    the waiting pool. 2 levels to win: level 2 is a "double stack" whose
    bottom board stays completely inert until the top board's
    `remaining() == 0` -- but it's actually pre-generated the moment the
    top phase starts, purely so the top board can draw it as a GRAYSCALE
    preview peeking out beneath its own tiles
    (`ArcadeShooterBoard.show_stack_beneath`/`stack_beneath_grid`), reading
    as 2 physically layered boards without giving away which color is
    which -- that exact pre-generated layout then becomes the real bottom
    board once the top phase clears, so the preview is never a lie.
  - **Match-3** (`match3`, `ArcadeMatch3`/`ArcadeMatch3Board`) — classic
    swap-adjacent-for-a-3+-run on an 8x8 board; the board owns generation/
    match-finding/gravity-and-refill (with a real slide animation via
    `tween_method`), the outer class owns move count/score/win-lose.
  - **Tower Defense** (`tower_defense`, `ArcadeTowerDefense`/
    `ArcadeTowerDefenseBoard`/`ArcadeTowerDefenseTower`/`-Enemy`) —
    real-time (`tick(delta)`), a fixed U-shaped enemy path; 3 tower types
    (melee/ranged/AOE, each a real `CharacterSprite` "walking NPC", not a
    flat shape) target whichever enemy is furthest along the path,
    upgradeable on 2 independent tracks (Speed/Power) once placed.
  - **Runner** (`runner`, `ArcadeRunner`/`ArcadeRunnerBoard`/
    `ArcadeRunnerPlayer`) — real-time, 3 lanes scrolling toward a
    fixed-row player; switch lanes or jump over LOW hazards (HIGH ones
    always hit regardless), score accrues over time plus per coin, one
    unhandled hit ends the run.
  - **Card Battler** (`card_battler`, `ArcadeCardBattler`/
    `ArcadeCardBattlerBoard`/`ArcadeCardBattlerUnit`, `Card`/`CardDb` +
    `scenes/screens/cards/*.tres`) — turn-based, genuinely alternating
    single-side turns (a coin flip decides who starts) on a 5-lane x
    3-deep-per-side board; melee/ranged attack the other side's frontmost
    unit in their own lane (or life directly once that lane's empty), a
    healer heals its own lane instead of attacking.
  - **High Value Target** (`clash` internally — see MinigameLauncher's own
    note above on the display-name-only rename; `ArcadeClash`/
    `ArcadeClashBoard`/`ArcadeClashUnit`, `Troop`/`TroopDb` +
    `scenes/screens/troops/*.tres`) — real-time, an open 6x16 battlefield
    (not lanes) with a water strip down the middle and a safe zone at each
    end holding that side's own real, movable TOWER; a deployed troop/
    building may go anywhere in its own HALF of the board as long as the
    terrain matches its own `domain` (land/water/amphibious/flying — a
    hand-rolled BFS per domain, since Godot's own `AStarGrid2D` bakes one
    fixed solid-set per grid instance rather than per query, and different
    domains need different passable terrain on the SAME board at once); an
    `&"artillery"` card is a one-shot AOE spell instead of a deployed
    unit. Destroying the opponent's tower wins. A **"Guardia"** toggle arms
    the next deployed troop to hold its cell and only fight what enters its
    range (`ArcadeClashUnit.guarding`), giving either side a real defensive
    play; the AI posts up to `AI_GUARDS_WANTED` guards near its own tower
    before buying attackers.
- **Coliseo** (wave-survival side room) — a separate scene per world shape
  (`scenes/worlds/coliseo/coliseo_topdown.tscn` / `coliseo_isometric.tscn`),
  NOT folded into the hub's own `RoomLayout` (it keeps its own camera
  bounds/`AStarGrid2D`, so no exclusion logic is needed on the hub side):
  `ColiseoLayout` (its own (0,0)-based room coordinates, one walled 16x16
  arena) + `ColiseoSpawner` (endless waves reusing the EXISTING `HOSTILE`
  `NPC` type and drop tables — no new combat/AI, just more of what the
  hub's own north room already has, plus a chase range so mobs go after
  the player once close instead of just patrolling). A `TeleportDoor`
  (`scenes/common/teleport_door.gd`, a generic walk-into-trigger, reusable
  anywhere a scene-to-scene jump should feel like a doorway rather than a
  menu) sits at the back of the arcade room and at the Coliseo's own south
  wall; the `Teleport` autoload (`autoload/teleport.gd`) round-trips the
  player through `SaveStore.snapshot()`/`SaveStore.pending` — the SAME
  restore path save/load already uses, so gold/clock/inventory/equipment
  are always re-read live (never a stale rollback) and the LEFT scene's
  own placed objects/drops/defeated mobs/pickups come back exactly as
  they were left.

## Dev tooling

- **Test suites** — `tests/*_test.tscn`, one per area: `items`, `rooms`, `drops`,
  `inventory`, `save`, `npc`, `combat`, `devtools`, `movement`, `language`,
  `arcade` (machine infra/MinigameLauncher/GridSkin), `coliseo`, and one per
  minigame (`shooter`, `match3`, `tower_defense`, `runner`, `card_battler`,
  `clash`) — all run headless: `<godot> --headless --path . res://tests/<name>_test.tscn`,
  they print PASS/FAIL lines and exit non-zero on failure) plus the two windowed
  smoke tests below. Run them with `timeout` — a script parse error hangs Godot.
- **Screenshot/smoke-test harness** — `tests/screens_smoke_test.*` (UI
  screens) and `tests/worlds_smoke_test.*` (world scenes — real movement,
  wall-collision, iso screen-direction, NPC-autopilot, and devtools/keybinds
  toggle checks, not just a screenshot) — each test script is headed with a
  `<godot> res://tests/x.tscn (windowed; renders)` comment documenting how to
  invoke it (needs a real window to capture `get_viewport().get_texture()`;
  `--headless` won't render). Screenshots land in `tests/screenshots/`.
  Note: `Input.action_press()` only sets polling state and won't reach
  `_unhandled_input()`-based code (DevTools, Keybinds) — use a real
  `InputEventAction` round-trip via `Input.parse_input_event()` instead (see
  `_fire_action()` in `worlds_smoke_test.gd`).
- **GIF recorder** — `tests/record_gif.gd`/`.tscn` — records any scene in
  motion to an animated GIF, for bugs a static screenshot can't catch (the
  first frame of the NPC-shrinks-while-patrolling bug looked completely
  correct — only visible over time). Takes the target scene path (and
  optional seconds/fps) as CLI args after `--`:
  ```
  godot --path . res://tests/record_gif.tscn -- res://scenes/worlds/isometric_world/isometric_world.tscn 1.5 12
  ```
  Captures scratch frames to `user://gif_frames/`, then shells out to
  **ffmpeg** (must be on PATH) for a two-pass palettegen/paletteuse encode —
  a single-pass GIF encode looks noticeably muddier. Saves to
  `tests/gifs/<scene_name>.gif` (e.g. `tests/gifs/isometric_world.gif`) —
  gitignored, these are ad-hoc debug recordings, not curated like
  `tests/screenshots/`. Defaults: 1.5s at 12fps.

## Typography & theme

- **Pixelify Sans** — `assets/typography/` — variable + static weights,
  [SIL Open Font License](assets/typography/OFL.txt), applied as the
  project's default `Theme` (`assets/typography/ui_theme.tres`).
- **UI themes** — 9 selectable in Opciones' "Tema" row (`OptionsStore.THEMES`,
  palette/shape data in `UiKit.THEMES`): cozy (default), arcade, pixel, retro,
  cute, velvet, parchment (fantasy-map scroll), web_light and web_dark (flat
  website-GUI pair, same shapes, light vs. neutral-gray palette). Adding one
  is just a new `UiKit.THEMES` entry + `OptionsStore.THEMES`/`THEME_LABELS`.
  Each theme also has a subtle texture/gradient finish (togglable in Opciones'
  "Texturas", `OptionsStore.textures`) (`ThemeFx`,
  `scenes/screens/theme_fx.gd`) drawn over themed panels (and a faint gloss
  over primary buttons for some themes) through the Control's `draw` signal;
  opt-in via `UiKit.panel_stylebox()`'s `uikit_fx` meta / a UiKit-built
  Button's `uikit_role`. Adding a theme's finish = a new `match` arm in
  `ThemeFx._spec()`.
- **Instant tooltips** — `project.godot`'s `gui/timers/tooltip_delay_sec` is
  `0.0` (Godot's own default is 0.5s) — every `tooltip_text` in the project
  (item slots, etc.) shows the moment you hover, no wait.

## Third-party

- **[Dialogic](https://github.com/dialogic-godot/dialogic)**
  (`addons/dialogic/`, v2.0-Alpha-20, MIT license) — installed and enabled,
  autoloaded as `Dialogic`. Now wired into one real flow: `NPCType.INTERACTABLE`'s
  `interact()` (see NPCs above) calls `Dialogic.start()` on
  `dialogic/timelines/npc_intro_placeholder.dtl`, a placeholder branching
  timeline for `dialogic/characters/Passerby.dch` ("Passerby") —
  deliberately no portrait art yet (no licensed asset for it), name-only
  dialogue box; swap for real character art/identity in a later pass. Its 3
  answers also demo Dialogic's `do <autoload>.<method>(...)` Call event,
  each one calling `Favor.add_favor("Passerby", ...)` (see Favor above) with
  a different sign/amount (friendly/rude/neutral) — the pattern any future
  real timeline should copy for its own favor-affecting choices.
  **Resolved false alarm (see TODOs.txt DEBUG):** an earlier check reported
  the dialogue *text* never rendering (`RichTextLabel.get_total_character_count()
  == 0`) while the name label did — actually just the "join Passerby" event's
  own textbox-show + character-join-slide-in animations (~0.5s) running
  before the first Text event calls `reveal_text()`; the check had simply
  been made too soon after `Dialogic.start()`. A real interact() resolves in
  well under a second (verified via wall-clock timing, not frame count).
  Covered by `tests/dialogic_test.gd`.
- **[Character Templates Pack](https://erisesra.itch.io/character-templates-pack)**
  by Eris Esra (`assets/characters/Template-*-Sheet.png`) — the placeholder
  character art used by Player/NPC (see Character sprites above). Its
  license only covers finished work built with it: the templates themselves
  may not be resold/redistributed as a standalone pack. See
  [LICENSE](LICENSE) for the full terms and required credit.

## Deliberately deferred

The live backlog is [TODOs.txt](TODOs.txt); the short version:

- Real pixel art (isometric floor/walls, pickups, items); everything is
  placeholder on purpose.
- Clothes don't change the character sprite; only tools break placed objects.
- Gifting: Favor gained scales by a gifted stack's ORIGIN tag (bought/
  crafted/looted/mob-drop), not yet by WHICH item or WHO you give it to --
  real per-item/per-NPC preferences are still to do.
- Save/load: no overwrite confirmation or delete-slot button; NPC positions
  aren't saved (schedules put them back); starting a NEW game doesn't reset
  inventory/clock/gold.
- The devtools hitbox overlay looks off in places.
- Menu aesthetics: the screens are functional but visually plain beyond the Main
  Menu's hover feedback; a real styling pass is still to do.
- High Value Target's player/rival troops aren't visually distinguishable
  enough (a `Troop.color` tints per TROOP TYPE, not per side) — idea floated,
  not built: tie the health bar's fill color to side instead of HP ratio.
