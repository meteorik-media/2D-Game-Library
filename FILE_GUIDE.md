# File Guide

A file-by-file companion to [SYSTEMS.md](SYSTEMS.md). SYSTEMS.md answers
"what exists and where do I start" grouped by FEATURE; this answers "I'm
looking at `this_file.gd`, what does it actually do" grouped the same way,
one entry per script. Existing tests (`tests/*_test.gd`) are still the
executable, always-up-to-date usage examples — read this for orientation,
then the tests for exact call shapes.

This is a reference doc, not code — writing it added zero comments to the
actual scripts. The Library is meant for other people to pick apart and
reuse pieces of, so a newcomer being able to find "what does this file do"
without reading every implementation top to bottom matters more here than
in a typical solo project; a doc like this one is the tradeoff picked over
papering every file with inline comments (most files already carry a class-
level doc comment explaining the non-obvious parts — this doc doesn't
repeat those, it indexes them).

Format per entry: **`path`** (`ClassName` extends `Base`, or the extends
alone when the file has no `class_name`) — what it's for, its main public
surface (methods/signals worth knowing), and any gotcha worth flagging.
Autoloads are called out as such (their `class_name` is blank on purpose —
see SYSTEMS.md's "Using it in your own project").

## UI / flow

- **`scenes/screens/screen_base.gd`** (`ScreenBase` extends `Control`) —
  chrome for any overlay screen: `ScreenBase.open(instance)` adds it to the
  tree root (always on top, blocks input behind it); `build_panel(size,
  title)` builds the dimmed backdrop + centered fixed-size panel and
  returns the body `VBoxContainer` for the caller to fill (it lives in a
  `ScrollContainer` capped to the viewport by `_fit_scroll()`, so a tall panel
  scrolls at a bigger GUI scale); emits `closed`.
- **`scenes/screens/ui_kit.gd`** (`UiKit`, no `extends` — pure static
  helpers) — the shared palette (`BG`/`PANEL_BG`/`ACCENT`/`TEXT`/`LOCKED`)
  and builders (`label()`/`body_text()`/`button()`/`spacer()`) every
  screen uses instead of hand-rolling `Label`/`Button` styling; each
  routes text through `Loc.bind()` automatically, so most screens
  translate for free just by building through these. `THEMES` holds the 9
  selectable UI themes' palette/shape data (see `OptionsStore.THEMES`).
- **`scenes/screens/theme_fx.gd`** (`ThemeFx`, no `extends` — pure static
  helpers) — the per-theme texture/gradient finish drawn over themed panels
  and primary buttons (see SYSTEMS.md "UI themes"). `install()` is called once
  by `OptionsStore._ready()`; per-theme finish recipes live in `_spec()`.
- **`scenes/screens/tab_strip.gd`** (`TabStrip` extends `HBoxContainer`) —
  generic exclusive-select tab row from a list of `(id, label)` pairs,
  emits `tab_selected(id)`. Named `TabStrip`, not `TabBar`, specifically to
  avoid colliding with Godot's own built-in `TabBar` class in the shared
  global-class-name namespace (see its own doc comment for the confusing
  runtime error that caused). Only owns the strip; swapping visible
  content per tab is the caller's job.
- **`scenes/screens/pause_menu.gd`** (`PauseMenu` extends `CanvasLayer`) —
  the resident Pausa/Inventario/Social/Minimapa/Keybinds/Opciones menu, toggled via
  `visible` rather than spawned/freed. `toggle_pause` (ESC) opens on Pausa,
  `toggle_stats` (E) opens on Inventario, `toggle_devtools` (Q, Dev edition
  only) opens on a Devtools tab. Opening it is a REAL pause
  (`get_tree().paused = true`) — it's the one node under `WorldChrome` set
  to `PROCESS_MODE_ALWAYS`, so everything else freezes for free.
  `_fit_inventario_row_to_tabs()` grows the gap between Inventario's grid and
  side column to match whatever width the current tab count needs (each
  `UiKit.tab_button()` is a fixed 140px regardless of label/language), so
  adding/removing a tab never leaves Inventario with dead space — see its
  own doc comment. A 7th tab ("Skills"/"About") is expected later
  but not built yet; this mechanism should absorb it without further tuning.
  Social tab: one row (name left, `HeartsRow` right) per `FAVOR_CHARACTER_IDS`
  entry + one for the player ("Jugador") — `_show_character_panel(character_id)`
  (`""` = the player) is the single entry point that opens a full-window
  `CharacterScreen`; the Inventario tab's own player-info button (filling what
  used to be an empty reserved box) calls the exact same method.
- **`scenes/screens/choose_world_type_screen.gd`** (`ChooseWorldTypeScreen`
  extends `ScreenBase`) — the Top-Down/Isometric picker card screen from
  the Main Menu's Jugar button; emits `world_chosen(scene_path)`.
- **`scenes/screens/options_screen.gd`** (`OptionsScreen` extends
  `ScreenBase`) — Volumen (master)/Música/Efectos/fullscreen controls,
  reading/writing through `OptionsStore`. `build_controls(parent)` is
  `static` so `PauseMenu`'s own Opciones tab can reuse the exact same
  controls without instancing a whole second `OptionsScreen`.
- **`scenes/inventory/seated_state.gd`** (`SeatedState` extends `Node`) — the
  player sitting on a chair: `SeatedState.sit(player, seat_pos)` snaps them
  to the seat, locks movement and shows a "Muévete para levantarte" hint; a
  move key/Interact calls `stand_up()` (back to the pre-sit position).
- **`scenes/screens/save_slots_screen.gd`** (`SaveSlotsScreen` extends
  `ScreenBase`) — the SAVE/LOAD slot picker (`SaveStore.SLOT_COUNT` rows),
  `open_screen(mode)`. Lives in its own high `CanvasLayer` set to
  `PROCESS_MODE_ALWAYS` (the pause menu it's opened from is a `CanvasLayer`
  too and the tree is paused while open).
- **`scenes/common/loc_label.gd`** — a `Label` whose Spanish text is authored in the `.tscn`;
  binds it through `Loc` in `_ready()` so it follows the language (Coliseo hint).
- **`scenes/screens/loc.gd`** (`Loc`, no `extends`) — the ES->EN static-UI
  translator: `Loc.t(spanish_source_string)` returns the English string
  when `OptionsStore.language == "en"`, else a no-op. NOT for Dialogic
  dialogue (that goes through Godot's own `TranslationServer`, see
  `OptionsStore.set_language()`). `UiKit`'s builders already call this.
- **`scenes/launch_screen/launch_screen.gd`** (no `class_name`, extends
  `Control`) — the splash screen; auto-advances to Main Menu after
  `DISPLAY_DURATION` seconds, no skip-on-input.
- **`scenes/main_menu/main_menu.gd`** (no `class_name`, extends `Control`)
  — Jugar / Cargar partida / Logros / Opciones / Salir. Button text is
  authored directly on the `.tscn` (not built through `UiKit.button()`), so
  it explicitly calls `Loc.bind()` on each one itself. Logros opens
  `AchievementsScreen.open_global()` (the account-wide list, not any one
  save's own progress). Also calls `Audio.play_main_theme()` once (a no-op
  today, see `autoload/audio.gd`).
- **`autoload/options_store.gd`** (autoload `OptionsStore`, extends `Node`)
  — persisted audio/video/language options (`user://options.cfg`); applies
  changes live (`AudioServer`/`DisplayServer`/`TranslationServer`) the
  instant they're set, not just on save, and applies the saved-or-default
  settings once at boot regardless of whether Options is ever opened. Also
  owns the GUI scale (`ui_scale` -> `content_scale_factor`) and the world zoom
  (`world_zoom`), and `camera_zoom()`/`_on_node_added()` keep every
  `Camera2D` at `world_zoom / ui_scale`.
  `master_volume`/`music_volume`/`sfx_volume` are separate (Master bus vs
  `Audio`'s own Music/SFX buses, see `autoload/audio.gd`). Emits
  `language_changed` for the two resident screens (`PauseMenu`,
  `KeybindsPanel`) that need to re-translate already-built labels in place.
  Also holds `theme` and the `textures` (ThemeFx finish) on/off flag.
- **`autoload/shutdown_cleanup.gd`** (autoload `ShutdownCleanup`, extends
  `Node`) — on `_exit_tree()` drops runtime-registered (non-path) entries from
  Dialogic's character/timeline directories so a speaker with no `.dch` file
  can't segfault the process at quit. Every speaker should still have a `.dch`
  under `dialogic/characters/` named exactly like the name used in timelines.
- **`autoload/audio.gd`** (autoload `Audio`, extends `Node`) — background
  music + SFX bus plumbing (`MUSIC_BUS`/`SFX_BUS`, both created at runtime,
  send to Master).
  `play_main_theme()` (idempotent, a no-op until an asset exists at
  `MAIN_THEME_PATH`) / `play_sfx(stream)` (one-shot, self-frees) /
  `apply_volumes()` (re-reads `OptionsStore.music_volume`/`sfx_volume` onto
  the buses).

## Player, combat & movement

- **`scenes/player/player.gd`** (`Player` extends `CharacterBody2D`) —
  Top-Down's free-roam mover: continuous WASD movement with corner assist,
  facing/animating via `CharacterSprite` + `DirectionalFacing`, Attack/
  Interact one-shots on click. Jump (Space) also lets it climb onto a
  placed block specifically (never a wall) by temporarily dropping
  `BLOCK_MASK` from its own `collision_mask` — see its own doc comment for
  the full collision-bit reasoning (shared verbatim by `IsoPlayerMover`).
  `_current_target_npc()` (nearest in-range NPC/fixture, wins Interact over
  using/placing the held item) checks BOTH the enter/exit-tracked
  `_nearby_npcs` list AND a fresh distance scan every press — the fresh scan
  closes a real race where a fixture/NPC that's existed since
  `world._ready()` can take several physics frames to register overlap with
  a body that just arrived in a busy scene, which used to let a quick
  Interact press lose that race and fall through to placing/using the held
  item instead (a real bug).
- **`scenes/worlds/isometric_world/iso_player_mover.gd`** (`IsoPlayerMover`
  extends `CharacterBody2D`) — the isometric equivalent of `Player`: same
  free-roam/corner-assist/jump-climb logic, except WASD is projected onto
  the room's own screen-diagonal axes (`set_iso_axes()`, fed by
  `isometric_world.gd`'s `_compute_screen_axes()`) instead of straight
  up/down/left/right.
- **`scenes/common/sprint_detector.gd`** (`SprintDetector` extends
  `RefCounted`) — shared sprint logic for both movers: the `sprint` action
  held, OR a movement key double-tapped within `DOUBLE_TAP_WINDOW_MSEC`
  (latches until every movement key releases). Feed it events via
  `handle_event()`, read `is_sprinting()` once per physics frame.
- **`scenes/common/health.gd`** (`Health` extends `Node`) — generic hit
  points: `setup(max)`, `set_hp(value)` (clamped, for loading a save),
  `changed(hp, max_hp)`/`died` signals. Knows nothing about what dying
  MEANS — the owner (`PlayerCombat`, `NPC`) decides.
- **`scenes/common/player_combat.gd`** (`PlayerCombat` extends `Node`) —
  shared between `Player`/`IsoPlayerMover`: owns a `Health`, the `HealthHud`,
  and the Attack hitbox — a directional ARC (`ATTACK_RANGE`,
  `ATTACK_HALF_ANGLE_DEG` either side of facing), not "whichever NPC is
  closest". `setup(body, sprite, facing_vector_fn)`.
- **`scenes/common/health_hud.gd`** (`HealthHud` extends `CanvasLayer`) —
  the player's top-right HP bar plus the defeat overlay (only built once
  actually defeated, so it isn't a stray full-rect `Control` swallowing
  clicks the rest of the time).
- **`scenes/common/world_health_bar.gd`** (`WorldHealthBar` extends
  `Node2D`) — a thin bar drawn above a damaged actor, hidden while at full
  HP. `bind(health)` wires it to a `Health` node's `changed` signal;
  position it as a child (e.g. `y = -44`).
- **`scenes/common/directional_facing.gd`** (`DirectionalFacing` extends
  `RefCounted`) — for a free-roam mover with several movement keys held at
  once, picks which one is "most intentional" (greatest input strength,
  ties broken by whichever was pressed first and is still held). Grid-
  stepped actors (NPCs) don't need this — their facing is just their step
  direction.
- **`scenes/common/character_sprite.gd`** (`CharacterSprite` extends
  `AnimatedSprite2D`) — the directional sprite every Player/NPC/minigame
  unit uses, driven by the `Template-<AnimationType>-Sheet.png` naming
  convention. `play_moving(direction)`/`play_idle()`/`play_animation(type,
  direction)` take a semantic direction name, not a row/flip — this class
  maps that per world shape. **Full spec (row layout, per-world direction
  mapping, naming rules) lives in
  [assets/characters/CHARACTER_SPRITES.md](assets/characters/CHARACTER_SPRITES.md)
  — read that, not this summary, before touching sprite-facing logic.**

## Items, inventory & money

- **`scenes/inventory/item.gd`** (`Item` extends `Resource`) — one item
  DEFINITION (not an instance — `Inventory` holds item + count per slot).
  `Category` (TOOL/CONSUMABLE/CONSUMABLE_RARE/CLOTHES/PLACEABLE/MATERIAL/
  UNTAGGED) decides what interact/attack do with it; `EquipSlot` for CLOTHES.
  `minigame_id`/`opens_crafting`/`sleeps`/`opens_achievements`/
  `opens_minimap` make a PLACEABLE interactable (opens `MinigameLauncher`/
  `CraftingScreen`/`SleepConfirmScreen`/`AchievementsScreen`/`MinimapScreen`
  respectively — see `PlacedObject`; at most one of these per item). `max_stack()` is
  per-CATEGORY (`default_max_stack()`), not per item: 1 for TOOL/CLOTHES/
  CONSUMABLE_RARE/UNTAGGED, 25 for CONSUMABLE, 99 for PLACEABLE/MATERIAL. New
  items are `.tres` files in `scenes/inventory/items/`, registered in
  `ItemDb`.
- **`scenes/inventory/item_db.gd`** (`ItemDb` extends `RefCounted`) —
  registry of every `Item`: an explicit `preload()` list on purpose (a
  runtime `DirAccess` folder scan doesn't see `.tres` files once exported).
- **`scenes/inventory/item_use.gd`** (`ItemUse` extends `RefCounted`) —
  what the interact button does with the SELECTED hotbar item, by
  category (consumable: use one; clothes: wear; placeable: place under the
  mouse). `interact_with_active(player)`; `can_place()`/placement-reach
  constants back `PlacementGhost`'s green/red preview too.
- **`scenes/inventory/item_pickup.gd`** (`ItemPickup` extends `Area2D`) —
  an item lying on the floor: walk over it to collect (retries while the
  inventory is full), a floating "+N Name" toast. `dropped` flags a thrown/
  mob-dropped one (saved by position instead of by node name). `tag` (see
  `Inventory.TAG_*`) carries a stack's origin through the floor and into
  `Inventory.add()` on collection — `spawn()`/`spawn_dropped()` both take an
  optional trailing tag.
- **`scenes/inventory/item_drops.gd`** (`ItemDrops` extends `RefCounted`) —
  `drop_from_slot(slot, whole_stack)`: Q / Ctrl+Q. Lands a little ahead of
  the player, or at their feet if that spot is inside a wall (uncollectable
  until they step off it either way — a drop can't jump straight back into
  the bag). Reads the slot's `Inventory.get_tag()` before removing it so the
  dropped stack's origin survives being re-collected.
- **`scenes/inventory/north_room_loot.gd`** (`NorthRoomLoot` extends
  `RefCounted`) — the north room's floor loot + the two mobs' drop tables,
  in ROOM coordinates so both worlds place the same content. Includes
  `wood`, a raw UNTAGGED material mirroring `stone` (added for the
  `wooden_pickaxe` crafting recipe). Its pickups are tagged
  `Inventory.TAG_LOOTED` on spawn.
- **`scenes/inventory/shop_fixtures.gd`** (`ShopFixtures` extends
  `RefCounted`) — fixtures in the shop (east room), shared by both worlds
  like `ArcadeMachines` is for the west room. Currently just the Workbench
  (see Crafting below); `spawn_all(parent, room_cell)`.
- **`scenes/inventory/placed_object.gd`** (`PlacedObject` extends
  `StaticBody2D`) — a placed item standing on one cell: solid, saved by
  item + cell, taken back by a `can_break` tool unless `Item.unbreakable`.
  `spawn(world, item, cell, as_fixture)`; `fixture = true` (arcade
  machines, world-spawned NPCs' furniture) is skipped by
  `SaveStore.snapshot()` since the world's own `_ready()` recreates it
  every time. When `Item.minigame_id` isn't empty (or `opens_crafting` is
  true), `spawn()` also wires an interact `ProximityArea` automatically —
  see `interact()` and `MinigameLauncher`/`CraftingScreen`.
- **`scenes/inventory/placement_ghost.gd`** (`PlacementGhost` extends
  `Node2D`) — the green/red cell-preview outline shown while a PLACEABLE
  is selected; lives in `WorldChrome` so it pauses with everything else.
- **`scenes/inventory/hotbar_hud.gd`** (`HotbarHud` extends `CanvasLayer`)
  — the bottom hotbar row: `Inventory`'s first `HOTBAR_SLOTS` slots,
  `hotbar_1..12` (physical key position) or a click selects the active
  slot; doesn't USE the item, that's interact/attack.
- **`scenes/inventory/inventory_panel.gd`** (`InventoryPanel` extends
  `Node`) — owns the Inventario tab's Minecraft-style cursor-carry state
  (same click/right-click/drag-paint/double-click-collect rules as
  `CraftingScreen`'s cursor, see its doc comment), shared by the
  `InventorySlot` grid (`build_grid()`) and the `EquipmentSlot` columns
  (`build_equipment_column()`) — equipping is just placing into a
  different kind of slot. The cursor carries an origin tag too (see
  `Inventory.TAG_*`) alongside its item/count — equipment slots don't track
  origin, so it's always cleared going in or out of one. Built once by
  `PauseMenu`. `drop_cursor_to_world()`
  (wired to `PauseMenu`'s backdrop click — outside the whole window throws
  the held stack, like Minecraft) and `return_cursor_to_inventory()`
  (menu close / tab switch) are how a held stack never gets silently lost.
  Replaced the old native Godot Control drag-and-drop entirely — it can't
  coexist with drag-paint (Godot's own drag machinery swallows the hover
  events painting depends on), and reorganizing via it had gone flaky.
- **`scenes/inventory/inventory_slot.gd`** (`InventorySlot` extends
  `PanelContainer`) — one slot: shows item + count, hover tooltip (includes
  the stack's origin, `item.tooltip(tag)`, when it has one), a small corner
  badge (`Inventory.tag_color(tag)`) for a tagged stack — untagged shows
  neither. Two modes: `select_only` (in-world hotbar: click-to-select only,
  unchanged) or interactive-not-select_only (Inventario tab: emits
  `pressed`/`hovered` for `InventoryPanel` to act on, no logic of its own).
- **`scenes/inventory/equipment_slot.gd`** (`EquipmentSlot` extends
  `PanelContainer`) — one worn-equipment slot beside the character preview.
  Right-click always takes it off directly (`Inventory.unequip()`, doesn't
  touch the cursor); left click emits `pressed` for `InventoryPanel`.
- **`autoload/inventory.gd`** (autoload `Inventory`, extends `Node`) — the
  player's whole inventory: `SLOT_COUNT` slots (item + count + origin TAG),
  8 equipment slots, `active_slot`. `add()`/`place_at(slot, item, count,
  tag)` (both take an optional trailing tag; `place_at` lands in one
  SPECIFIC slot rather than the first empty one `add()` finds — backs the
  cursor-carry screens' cursor) with stacking/overflow, `move()` (move/
  merge/swap), `remove_at()`, `use_slot()`, `equip_from_slot()`/`unequip()`/
  `equipped_defense()`, plus `equip_cursor_item()`/`take_equipped()` (the
  cursor-carry equivalents `InventoryPanel` uses instead). `get_tag(slot)` +
  `TAG_CRAFTED`/`TAG_LOOTED`/`TAG_MOB_DROP` consts (`""` = bought/starting/
  unknown) mark a stack's origin — two stacks of the SAME item but
  DIFFERENT tags never merge (`add`/`place_at`/`move` all check both).
  `tag_label(tag)`/`tag_color(tag)` are the human string / corner-badge
  color `GiftScreen`/`InventorySlot` show it with. Signals: `changed`/
  `active_changed`/`equipment_changed`. Saved by `SaveStore`.
- **`autoload/gold.gd`** (autoload `Gold`, extends `Node`) — one number.
  `add()`, `spend()` (refuses if short — a vendor calls `can_afford()`
  first), `changed(new_value)`. Saved by `SaveStore`.
- **`autoload/favor.gd`** (autoload `Favor`, extends `Node`) — per-character
  relationship meter: tiered 1..`MAX_LEVEL`, `POINTS_PER_LEVEL`
  points per tier. `add_favor(character_id, amount)` (amount can be negative —
  points clamp at 0, no auto-delevel), `add_favor_once_per_day(character_id,
  amount)` (same, but no-ops/returns `false` if that character_id already got
  one today — `GameClock.current_day`, tracked via a `"last_chat_day"` key
  riding along in the same per-`character_id` entry, so it's saved for free
  too — used by the repeatable chat timeline, see the NPC entry below),
  `talking_to` + `add_favor_to_talker()` / `add_favor_once_per_day_to_talker()`
  (credit whichever NPC is speaking, so shared timelines work for every NPC),
  `has_met()` / `mark_met()` (the one-shot intro flag, saved per NPC),
  `add_level()` (devtool-only whole-tier jump), `get_level()`/`get_points()`,
  `favor_changed(character_id, new_level)`. Saved by `SaveStore`. Driven live
  from Dialogic timelines via `do
  Favor.add_favor(...)` calls (see the Dialogic entry below); shown in
  `PauseMenu`'s own Social tab and, devtool-gated (`show_favor`), a
  flat-number overlay above the textbox
  (`scenes/world_chrome/favor_dialogue_overlay.gd`) while someone's talking.
- **`autoload/save_store.gd`** (autoload `SaveStore`, extends `Node`) —
  `SLOT_COUNT` JSON save slots in `user://saves/`. `snapshot(world)`
  captures a world's own content (placed objects, drops — each with its
  `ItemPickup.tag`, see Inventory's own entry above — defeated NPCs,
  collected pickups) without touching global state; `save_to_slot()`/
  `load_slot()` add gold/favor/clock/inventory/equipment/player pos+hp/
  this save's own achievement progress (`Achievements.get_save_state_list()`/
  `set_save_state()`) on top (`Inventory.to_data()` already includes each
  slot's tag). Loading is two steps: `load_slot()` stashes `pending` and
  changes scene, then that world's `WorldChrome` calls `apply_pending()`
  once its own `_ready()` has fully finished -- a brand new game (no
  `pending`) also calls `Achievements.reset_save_state()` there. `Teleport`
  reuses this exact same snapshot/pending path for scene-to-scene jumps
  that aren't a real save.
- **`autoload/achievements.gd`** (autoload `Achievements`, extends `Node`)
  — BOTH an account-wide (Steam-style, `_state`/`storage_path`, its own
  JSON file entirely separate from `SaveStore`, a var like
  `SaveStore.save_dir` so tests can redirect it) AND a per-save
  (`_save_state`, round-tripped through `SaveStore`, see above) unlock
  list at once. 15 starter achievements (`ACHIEVEMENTS`, id/name/
  description/color -- no icon art yet). `report(id)` always updates
  `_save_state` (idempotent); it additionally persists + emits
  `unlocked(id)` only the first time `id` is EVER globally unlocked, so
  catching a save up to an already-global unlock doesn't re-fire the
  toast. `is_unlocked()`/`unlocked_count()` (global) vs
  `is_unlocked_for_save()`/`unlocked_count_for_save()` (this save);
  `progress(id, for_save)` (a live (current, target) Vector2i for the handful with a
  meaningful partial state -- everything else is 0/1 or 1/1) always reads
  live per-save systems regardless of scope. `_ready()` connects straight
  to `Gold.changed`/`Favor.favor_changed`/`GameClock.day_started`/
  `Inventory.equipment_changed` for most of them; the rest are one-line
  `report()` calls from `MinigameLauncher.win()` (via
  `MINIGAME_ACHIEVEMENTS`, minigame_id -> achievement id),
  `CraftingScreen._take_output()`, `NPC._die()`,
  `ShopScreen._on_buy_pressed()`, and the Coliseo world scripts' own
  periodic `report_coliseo_seconds()`. `_on_unlocked()` auto-derives
  `clear_all_minigames` once the last of the 6 individual ones lands, and
  spawns an `AchievementToast` for every GLOBAL-first unlock.
- **`scenes/screens/achievements_screen.gd`** (`AchievementsScreen` extends
  `CanvasLayer`) — two entry points sharing one `Scope` enum (`SAVE`/
  `GLOBAL`): `open(player)`, opened by the achievements pedestal
  (`Item.opens_achievements`), Scope.SAVE; `open_global(tree)`, opened by
  the main menu's "Logros" button (no player to movement-lock), Scope.GLOBAL.
  A `GridContainer` of one flat-color square per `Achievements.ACHIEVEMENTS`
  entry (locked = faint outline, unlocked = its own color, read from
  whichever scope) each paired with a `ProgressBar` along its bottom edge
  (`_squares`/`_bars`, parallel arrays, not child-index lookups; GLOBAL
  scope just shows full/empty, no live per-save metric to read from the
  main menu); `_refresh()` repaints both from `Achievements`' current
  state, called once at build time and again on every live
  `Achievements.unlocked` (connected via a named method, not a lambda —
  see the project's own lambda-leak lesson for a scene-local screen on a
  persistent autoload's signal). Clicking a square shows its name/
  description below the grid.
- **`scenes/screens/minimap_screen.gd`** (`MinimapScreen` extends
  `CanvasLayer`) — opened by the minimap pedestal (`Item.opens_minimap`),
  same dim-backdrop/panel/movement-lock shape as `AchievementsScreen`.
  Hosts an interactive `MinimapView`, a hover hint line and a "Mostrar NPCs"
  `CheckButton`; owns fast travel (`_travel_cell()`/`_on_room_clicked()`).
- **`scenes/screens/minimap_view.gd`** (`MinimapView` extends `Control`) —
  the actual drawing (same "screen hosts a dedicated custom-draw Control"
  split as `ArcadeShooter`/`ArcadeShooterBoard`): a flat top-down grid
  built from `RoomLayout.floor_cells(thick)` (room coordinates, shared by
  both world variants -- `thick` must match whichever world is live, see
  `setup()`'s own doc comment), each floor tile a tiny flat-color block.
  Redraws every frame (`_process()` -> `queue_redraw()`) so the always-shown
  player marker and the `show_npcs`-gated NPC circles track live positions;
  entity world positions go through `world`'s own `grid_cell_at()` +
  `grid_cell_to_uv()` (the new shared "world grid API" method, see
  `topdown_world.gd`/`isometric_world.gd`) to land in the same room-space
  the floor plan is drawn in. Also draws `PlacedObject`s, the player's facing
  arrow, and (when `interactive`) picks rooms by hover/click, emitting
  `room_hovered`/`room_clicked`. `PauseMenu`'s Minimapa tab reuses it
  view-only with a bigger `tile_px`.
- **`scenes/common/achievement_toast.gd`** (`AchievementToast` extends
  `CanvasLayer`) — the brief "¡Logro desbloqueado!" popup, spawned by
  `Achievements._show_toast()`. Whole spawn+add+setup is one
  `call_deferred()`'d unit (`_spawn_toast()`) — a direct synchronous
  `add_child()` onto `get_tree().root` from inside `report()`'s call stack
  could hit Godot's "Parent node is busy setting up children" guard if that
  happened while some OTHER node was mid-`_ready()`. `_build_ding()`
  synthesizes a short two-note chime as a plain in-memory `AudioStreamWAV`
  (PCM16, no audio asset needed). `_stack_index()` offsets a new toast
  below any already showing (siblings on `root`) so several unlocks landing
  close together (routine for `clear_all_minigames`) stack instead of
  overlapping.
- **`scenes/inventory/south_room_furniture.gd`** (`SouthRoomFurniture`
  extends `RefCounted`) — mirrors `ShopFixtures`/`ArcadeMachines`'
  `spawn_all(parent, room_cell)` shape. `LAYOUT`: the bed (`[&"bed", 2, 2]`,
  `Item.size` (1, 2) — the project's first non-1x1 placeable), the
  achievements pedestal (`[&"achievements_pedestal", 1, 2]`) and minimap
  pedestal (`[&"minimap_pedestal", 8, 2]`), the 2 pedestals at the bed's own
  depth, symmetric across the doorway, and a sittable chair
  (`[&"chair", 3, 2]`, see `SeatedState`) beside the bed.

## Gifts

- **`scenes/screens/gift_screen.gd`** (`GiftScreen` extends `CanvasLayer`)
  — opened by the `gift` action for every nearby giftable NPC at once (a
  selector row if more than one); lists one row per (item, origin tag)
  actually owned (`ItemDb.ALL` × `TAG_ORDER`, see `_count_of_tagged()`),
  each with its own Favor amount: `GIFT_FAVOR * TAG_MULTIPLIERS[tag]`
  (`""`/bought ×1.0, crafted ×1.5, looted ×1.25, mob-drop ×2.0 — flat
  regardless of WHICH item/NPC, real preferences still TODO).
  `_on_gift_pressed(item, tag)` removes 1 from that SPECIFIC (item, tag)
  stack and grants its own multiplied Favor.
- **`scenes/screens/gift_stock_row.gd`** (`GiftStockRow` extends
  `PanelContainer`) — one row: icon/name/owned count/origin label
  (`Inventory.tag_label()`) + a "+N" Favor amount + Regalar button.
  Emits `action_pressed(item, tag)`; a public `tag` field lets the SAME
  item's two different-origin rows be told apart without parsing the
  origin label back out (tests do exactly this).
- **`scenes/screens/character_screen.gd`** (`CharacterScreen` extends
  `ScreenBase`) — the full-window profile opened from the Social tab: portrait
  stand-in + name + `HeartsRow` on the left, a `CharacterInfoPanel` on the
  right. Own `CanvasLayer` (layer 25, `PROCESS_MODE_ALWAYS`) via
  `open_screen(id)`; Esc/Volver closes back to the pause menu.
- **`scenes/screens/hearts_row.gd`** (`HeartsRow` extends `Control`) — N hearts
  drawn as polygons: `filled` in `UiKit.ACCENT`, the rest dark, optional
  `progress` shading the next one. Used by the Social list and `CharacterScreen`.
- **`scenes/screens/character_info_panel.gd`** (`CharacterInfoPanel`
  extends `PanelContainer`) — the tabbed content of `CharacterScreen`
  (Stardew-style profile): an Info sub-tab (an NPC's Favor level/
  points, or -- `character_id == ""` -- the player's HP/Gold/equipped
  defense) and, NPCs only, a Gustos sub-tab (`GiftScreen`'s
  `TAG_MULTIPLIERS` + the reactions already discovered by gifting) and a
  Horario sub-tab (the NPC's schedule, unlocked at Favor level 3). Reused for both
  `PauseMenu`'s Social tab AND its Inventario tab's own player button --
  see `PauseMenu._show_character_panel()`.

## Worlds, rooms & the grid

- **`scenes/worlds/room_layout.gd`** (`RoomLayout` extends `RefCounted`) —
  the ROOM-coordinate layout both worlds build from: a 10x10 main room, a
  north loot room, an east shop room, a west arcade room, doorways between
  them, and `arcade_door_cells()` — a cosmetic notch through the arcade
  room's OWN back wall where its `TeleportDoor` to the Coliseo stands (see
  Arcade section below). `floor_cells()`/`wall_cells()` are Dictionaries
  keyed by `Vector2i`; `room_uv(area, across, up)` turns "east room, 2
  across, 3 up" into room coordinates so shared content (loot, NPC
  schedules) is written once for both world shapes. Every function takes
  `thick` (Top-Down's walls are thicker than Isometric's).
- **`scenes/worlds/topdown_world/topdown_world.gd`** (no `class_name`,
  extends `Node2D`) — the Top-Down world root: implements the world grid
  API (`grid_cell_at`/`grid_cell_center`/`grid_cell_polygon`/
  `grid_cell_is_floor`/`grid_is_isometric`/`grid_cell_to_uv`/`room_cell`/
  `set_cell_blocked`), owns the shared `nav_grid` (`AStarGrid2D`), and
  spawns the arcade room's `TeleportDoor` to the Coliseo. `grid_cell_to_uv`
  (used by `MinimapScreen`) just wraps `RoomLayout.topdown_uv()`.
- **`scenes/worlds/topdown_world/topdown_floor.gd`** (`TopdownFloor`
  extends `Node2D`) — draws/collides Top-Down's rooms from `RoomLayout` in
  the "Stardew" 3/4 look: checkered floor, a roof strip over a wall FACE
  on the north side, plain thicker roof elsewhere, merged wall collision.
- **`scenes/worlds/isometric_world/isometric_world.gd`** (no
  `class_name`, extends `Node2D`) — the isometric equivalent: same world
  grid API, same rooms (from `RoomLayout`, `thick = false`), built on a
  real `TileSet` (two `TileMapLayer`s: floor, y-sorted walls) instead of
  flat rectangles. `_compute_screen_axes()`/`_classify_axes()` derive
  which grid delta is screen north/east/south/west from the TileSet's own
  projection, rather than assuming Godot's `tile_layout` sign convention —
  every other isometric-aware system (`IsoPlayerMover`, `GridSkin.
  facing_from_delta()`) mirrors this same classification. `grid_cell_to_uv`
  (used by `MinimapScreen`) is the inverse of its own `_uv_to_cell()`: dots
  the offset from `_sw_cell` against `_east_delta`/`_north_delta`, always
  orthogonal grid-aligned unit vectors.

## NPCs

- **`scenes/npc/grid_actor.gd`** (`GridActor` extends `CharacterBody2D`) —
  base for anything that steps cell-by-cell: one full cell at a time,
  tweened smoothly, timed from `distance / Player.SPEED` so a patrol
  always matches the player's own walking pace regardless of grid shape.
  Takes a `cell_to_world: Callable` so the same class drives both worlds'
  grids. `setup(start_cell, cell_to_world_fn, walkable_check)`.
- **`scenes/npc/npc.gd`** (`NPC` extends `GridActor`) — the generic
  placeholder NPC. `NPCType`: INTERACTABLE (opens Dialogic on
  `timeline_path`), HOSTILE (has `Health`, hits by contact, may carry a
  `drop_table`, can `set_chase()` within a sight range), VENDOR
  (`stationary`, opens `ShopScreen` on `vendor_stock` -- empty falls back to
  every priced `ItemDb` item -- with `shop_name` as its header).
  `configure_at_cells()` (fixed two-
  anchor patrol) or `set_schedule()` (an `NpcSchedule` instead). Emits
  `player_range_changed` — the world wires this to the player's
  `set_nearby_npc()`, the same "nearest interactable" tracking `PlacedObject`
  reuses for arcade machines. `favor_id` (default `""`) + `can_receive_gifts()`
  independently gate the `gift` action opening `GiftScreen` (see the Gifts
  entry above), regardless of `npc_type` — YellowNPC ("Passerby", matching
  `npc_intro_placeholder.dtl`'s character) and Orange ("Wanderer", cosmetic
  only -- still voiced as "Passerby" in dialogue, shares the one placeholder
  Dialogic character) both have one set.
  `chat_timeline_path` (also only set on YellowNPC,
  `npc_chat_placeholder.dtl`) + `_has_met`: the first Interact still plays
  `timeline_path`'s one-shot intro, every one after plays
  `chat_timeline_path` instead if it's set (see `interact()`).
- **`scenes/npc/npc_profiles.gd`** (`NpcProfiles` extends `RefCounted`) —
  per-`favor_id` profile data for the Social tab: bio, item reactions
  (loved/liked/disliked/hated, with `REACTION_MULTIPLIERS` applied by
  `GiftScreen`), and which `NpcSchedule` to show in Horario
  (`schedule_lines()`). Pure data; one `PROFILES` entry per NPC.
- **`scenes/npc/npc_schedule.gd`** (`NpcSchedule` extends `RefCounted`) —
  a day plan: `[start hour, action]` pairs on `GameClock.get_clock_hour()`.
  `NpcSchedule.spot(area, across, up)` (walk to and wait at a room spot) or
  `NpcSchedule.follow()` (keep pathing to the player). `action_at(hour)`
  picks whichever entry's start hour has most recently passed.
  Data-only — a new NPC's plan needs no new code, just a new schedule.
- **`scenes/npc/world_npcs.gd`** (`WorldNpcs` extends `RefCounted`) — the
  4 placeholder scheduled NPCs both worlds share (Orange: shop<->main,
  `favor_id` "Wanderer"; Yellow: follows the player 9-10h, `favor_id`
  "Passerby"; Vendor: stands in the shop, sells every priced item;
  Blacksmith: stands in the shop too, its OWN separate spot and stock —
  `blacksmith_stock()`, tools + clothes only — proving `ShopScreen`'s stock
  is per-vendor, not one shared list) plus
  `build_nav_grid()`, the one `AStarGrid2D` every NPC in a world paths on
  (walls + placed objects solid). `setup()` spawns+schedules all four.
- **`tools/gen_iso_placeholder_tiles.gd`** (no `class_name`, `@tool`
  extends `EditorScript`) — File > Run in the editor to (re)generate the
  flat-color placeholder floor/wall PNGs for the isometric `TileSet`. Not
  part of runtime code at all — a one-shot art generator.
- **`tools/run_tests.py`** — runs every `tests/*_test.tscn` headless (one
  process each) and reports one verdict; `--only SUBSTR` picks tests.
- **`tools/check_export.py`** — checks an exported `.exe` / `.pck` has no
  `tests/` or `tools/` inside (used by `export.bat`).
- **`tools/make_source_zip.py`** — packs the git-tracked files into a source
  zip (`export.bat zip`).

## World chrome (day/night, devtools, HUD, keybinds)

- **`scenes/world_chrome/world_chrome.gd`** (no `class_name`, extends
  `Node2D`) — the bundle both worlds instance as a child: day/night
  lighting, the devtools grid, the clock HUD, the shared pause menu. Its
  `_ready()` calls `SaveStore.apply_pending.call_deferred(get_parent())`
  once the whole room has finished setting itself up.
- **`scenes/world_chrome/day_night_lighting.gd`** (no `class_name`, extends
  `CanvasModulate`) — samples `ambient_gradient` (offset 0..1 =
  00:00..24:00) every frame off `GameClock` for a continuous color fade;
  also eases a vignette shader and fades `PointLight2D`s down by day.
- **`scenes/world_chrome/clock_hud.gd`** (no `class_name`, extends
  `CanvasLayer`) — the always-visible "Day N / HH:MM" readout, top-left;
  its hour/day/speed buttons only show while `DevTools`'s clock-controls
  flag is on.
- **`scenes/world_chrome/gold_hud.gd`** (no `class_name`, extends
  `CanvasLayer`) — the `Gold` amount + placeholder coin, top-right under
  the health bar.
- **`scenes/world_chrome/zoom_controls.gd`** (no `class_name`, extends
  `CanvasLayer`) — bottom-right "-"/"+" buttons moving
  `OptionsStore.world_zoom` (the current `Camera2D` follows); hidden during
  Dialogic dialogue.
- **`scenes/world_chrome/favor_dialogue_overlay.gd`** (no `class_name`,
  extends `CanvasLayer`) — devtool-only flat-number readout ("Favor X: N pts
  (Lv N)") just above the Dialogic textbox for whichever character is
  currently speaking (`Dialogic.Text.text_started`'s `character` info),
  refreshed live on `Favor.favor_changed`. Gated by `DevTools`'s
  `show_favor` flag AND a conversation actually being open.
- **`autoload/dev_tools.gd`** (autoload `DevTools`, extends `Node`) —
  named debug flags (`FLAGS`: `show_grid`/`show_hitboxes`/
  `show_clock_controls`/`show_favor`), `get_flag()`/`set_flag()`/`changed`.
  Add a flag by appending to `FLAGS` — the Devtools tab builds its
  checkboxes from that list automatically. Also the drop point for
  `report_arc()`/`report_circle()`, which `HitboxOverlay` uses for
  transient hit flashes.
- **`scenes/world_chrome/devtools_overlay.gd`** (no `class_name`, extends
  `Node2D`) — the spreadsheet-style world grid overlay (`GridRef` labels),
  shown by `show_grid`. Draws a fixed generous range once rather than
  recomputing "what's visible" from the camera every frame (the camera-
  tracking approach only ever reflected a zoom-1.0-sized patch regardless
  of actual zoom). A world can override `devtools_grid_cells()`/
  `devtools_cell_polygon(cell)` to draw its own cell shape (Isometric does).
- **`scenes/world_chrome/hitbox_overlay.gd`** (no `class_name`, extends
  `Node2D`) — `show_hitboxes`: every `CollisionShape2D`/tile collider,
  color-coded by kind, plus fading flashes for the Attack arc and hostile
  contact hits. Godot's own "visible collision shapes" only works in
  editor/debug runs, so a Dev export needs this to see anything.
- **`autoload/grid_ref.gd`** (autoload `GridRef`, extends `Node`) — the
  spreadsheet-style coordinate helper (`cell_to_label`/`ref_to_cell`/
  `ref_to_world`/`rect_from_refs`) behind the devtools grid's own labels
  and any code that wants to talk about a world position the same way
  ("K24") instead of raw pixels.
- **`autoload/keybinds.gd`** (autoload `Keybinds`, extends `Node`) — the
  central rebind system: `(action, kind)` pairs (`kind` "key" or "mouse"),
  `REBINDABLE_BINDINGS` is the master list (add an entry and it shows up
  in the panel automatically). Rebinding applies to `InputMap` live but
  only persists to `user://keybinds.cfg` on `save()`; `reset_to_defaults()`
  reverts to `project.godot`'s own shipped bindings.
- **`scenes/world_chrome/keybinds_panel.gd`** (no `class_name`, extends
  `Control`) — builds the rebind row list from `Keybinds.
  REBINDABLE_BINDINGS`; a row turns red when two bindings of the same kind
  collide. Lives as the Keybinds tab (not its own E-toggled overlay).
- **`autoload/game_clock.gd`** (autoload `GameClock`, extends `Node`) —
  the continuous real-time day clock (`DAY_START_HOUR` 5:00 to
  `DAY_END_HOUR` 1:00, `seconds_per_game_hour` real seconds per game hour),
  pauses automatically while a Dialogic timeline runs. `get_clock_hour()`
  is what `NpcSchedule` reads. Devtool hooks: `add_hours()`/`add_days()`/
  `cycle_speed()`. Signals: `day_started`/`day_ended`/`hour_changed`/
  `phase_changed`/`clock_paused`/`clock_resumed`/`speed_changed`.

## Shop

- **`scenes/screens/shop_screen.gd`** (`ShopScreen` extends `CanvasLayer`)
  — the vendor's Comprar/Vender window: a scrollable stock list, filtered by
  a column of `ShopCategoryTab`s. Stock is per-vendor: `open(vendor, player)`
  keeps `vendor`, and `_ready()` uses `vendor.vendor_stock` if it set one,
  else falls back to every `ItemDb` item with `price > 0` (the old shared
  list, still the default for a VENDOR with nothing configured); the header
  shows `vendor.shop_name` too. Buying spends `Gold`/adds to `Inventory`;
  selling reverses at half price (rounded down, min 1). Built fresh each
  open (`open()`/`close_shop()`), locks player movement while open.
- **`scenes/screens/shop_category_tab.gd`** (`ShopCategoryTab` extends
  `PanelContainer`) — one square filter tab sticking out of the shop
  panel's left edge (Minecraft-creative-inventory style, icon only, no
  text). Emits `pressed(category)`.
- **`scenes/screens/shop_stock_row.gd`** (`ShopStockRow` extends
  `PanelContainer`) — one row of the stock list (icon, name, owned-count
  badge in sell mode, price, action button). Stateless — `ShopScreen`
  rebuilds the whole list on any change rather than rows self-refreshing.
  Emits `action_pressed(item)`.

## Crafting

- **`scenes/crafting/craft_recipe.gd`** (`CraftRecipe` extends `Resource`) —
  one shaped recipe: `output_id`/`output_count` (looked up through `ItemDb`,
  like everything else references items by id) and a `rows`x`columns`
  pattern (row-major `Array[StringName]` of ingredient ids, `""` = empty
  cell within the pattern's own bounding box). New recipes are `.tres` files
  in `scenes/crafting/recipes/`, registered in `CraftDb`.
- **`scenes/crafting/craft_db.gd`** (`CraftDb` extends `RefCounted`) —
  registry of every `CraftRecipe` (explicit `preload()` list, mirrors
  `ItemDb`/`CardDb`) plus the actual shaped-match logic:
  `find_match(grid, grid_size)` checks a recipe at every valid translation
  offset inside the grid, requiring every OTHER cell to be empty too
  (Minecraft's own rule) — no rotation/mirroring. Returns
  `{"recipe": CraftRecipe, "offset": Vector2i}` or `{}`.
- **`scenes/crafting/crafting_screen.gd`** (`CraftingScreen` extends
  `CanvasLayer`) — the Workbench's window: a 4x4 grid of `CraftingSlot`s, an
  output preview slot, and a scrollable mirror of the player's own
  `Inventory`. Owns a floating "cursor" (item + count + origin tag, see
  `Inventory.TAG_*`) and every rule for moving stacks on/off it — left click
  whole stack, right click half/one;
  holding a button and dragging across several slots paints all of them
  (right = one per slot as it's crossed, left = the held stack split evenly
  on release) via `_on_slot_pressed()`/`_on_slot_hovered()`/`_end_drag()`
  (see `CraftingSlot`). Deliberately does NOT close on right-click like
  Shop/Gift do — right-click is the split/paint gesture here instead (see
  its own `_input()` doc comment for the bug that caught). `open(player)`/
  `close_screen()` (returns the grid + cursor to `Inventory`, tag included,
  dropping in the world if it doesn't fit); locks player movement but
  doesn't pause the tree. Crafted output is always tagged
  `Inventory.TAG_CRAFTED`; an ingredient picked up FROM Inventory keeps
  whatever tag it already had (a grid cell carries a tag too, so putting one
  back without crafting doesn't lose it).
- **`scenes/crafting/crafting_slot.gd`** (`CraftingSlot` extends
  `PanelContainer`) — one clickable slot (an inventory row, a grid cell, or
  the output preview — `kind` + `index` say which). Stateless display +
  input surface: `CraftingScreen` pushes what to show via `set_display()`
  and reacts to `pressed(kind, index, button)` (a mouse button went down)
  and `hovered(kind, index)` (`mouse_entered`, for drag-painting); all the
  actual stack-moving rules live in `CraftingScreen`.

## Arcade room, Coliseo & minigames

See SYSTEMS.md's own "Arcade room, Coliseo & minigames" section first for
how these fit together; this section goes one level deeper, file by file.

- **`scenes/inventory/arcade_machines.gd`** (`ArcadeMachines` extends
  `RefCounted`) — `LAYOUT` (id, across, up per machine) + `spawn_all()`,
  placing all 6 machines as fixtures in the west room, shared by both
  worlds (mirrors `NorthRoomLoot`'s own shape).
- **`scenes/screens/minigame_launcher.gd`** (`MinigameLauncher` extends
  `CanvasLayer`) — opens via the static `open(id, player, isometric)`;
  real-pauses the world, builds a per-`minigame_id` `Control`
  (`_build_content()`, wrapped in a `ScrollContainer`), and `win(amount)` adds `Gold` + shows feedback on
  close. `MINIGAMES` is the id -> shown-title map (can differ completely
  from the `minigame_id`/class names — see `clash`/"High Value Target").
- **`scenes/screens/grid_skin.gd`** (`GridSkin` extends `RefCounted`) —
  every minigame board's shared cell-drawing/geometry math; see SYSTEMS.md
  for the full rundown of `cell_center()`/`cell_polygon()`/`draw_cell()`/
  `draw_block()`/`block_top_polygon()`/`board_size()`/`origin_offset()`/
  `facing_from_delta()`. Read this file's own doc comments directly before
  building a new minigame board — they cover several sharp edges (the
  Top-Down bevel's height ceiling, `block_top_polygon()` vs `cell_polygon()`
  for hit-testing, isometric painter's-algorithm draw order) that have each
  already caused a real bug once in an existing minigame.
- **`scenes/common/battler.gd`** (`Battler` extends `RefCounted`) — see
  SYSTEMS.md; the one thing every minigame combat system leans on. Its
  `take_damage()` always dealing >= 1 regardless of `defense` is the thing
  to remember when giving something 0 `attack` on purpose (a pure shield/
  decoy) — guard the call site (`if attacker.attack <= 0: return`) rather
  than relying on `take_damage()` itself to no-op.
- **`scenes/screens/arcade_track.gd`** (`ArcadeTrack` extends
  `RefCounted`) — `steps(type, cols, rows)` returns the ordered list of
  board layers a unit visits for `VERTICAL`/`HORIZONTAL`/`LOOP_CW`/
  `LOOP_CCW`. Pure data, no state — built for Color Shooter, generic
  enough for anything else that wants a fixed-route walker.

**Color Shooter** (`shooter`)
- **`scenes/screens/arcade_shooter.gd`** (`ArcadeShooter` extends
  `HBoxContainer`) — the outer game: the 4-mixed-column dispenser (ammo
  tokens), `_generate_dispenser()` (ammo per color lands EXACTLY on that
  color's tile count -- round 5s plus one non-round "exact" token per
  color, swapped into that color's own first-dealt slot), the shared
  `_waiting` pool (unordered, up to `WAITING_CAPACITY`, compacts on
  deploy -- `_deploy_from_column()`/`_deploy_from_waiting()`), a placeholder
  slot for any dispenser column that's been emptied out (so it keeps its
  width instead of collapsing and shifting the rest of the row --
  `_refresh_dispenser_ui()`), `_run_unit()` (concurrent per-shooter
  coroutines along the shared `_track_type` route -- `_select_track()`
  only takes effect while `_active_units` is empty -- with a shared launch
  cooldown, `outermost_in_row/col()`-aimed projectile dot per hit, and
  return-to-waiting-pool-or-lose), `_generate_pending_bottom()` (pre-builds
  the REAL bottom board's grid the moment level 2's top phase starts,
  purely to feed the top board's grayscale preview), and the level1 ->
  level2-top -> level2-bottom double-stack state machine
  (`_on_board_cleared()`, which flips `_board.show_stack_beneath` on only
  for level 2's top phase, and later hands the pre-generated grid back in
  as `forced_grid` so the real bottom board matches its own preview).
- **`scenes/screens/arcade_shooter_board.gd`** (`ArcadeShooterBoard`
  extends `Control`) — the half-tiled board: `_generate()` (construction
  order), `pop_row()`/`pop_col()` (outermost-standing-tile-only, from the
  entering side, mutating), `outermost_in_row()`/`outermost_in_col()`
  (same scan, non-mutating -- lets a caller aim a projectile visual at the
  real target BEFORE popping it), `edge_point()` (travel position, offset
  past the board's own edge via `GridSkin`'s affine cell math),
  `show_stack_beneath`/`stack_beneath_grid`/`stack_beneath_colors` (draws
  another board's real grid+palette, desaturated to grayscale, offset
  below this board's own tiles -- selling level 2's top phase as 2
  physically stacked boards without giving away which color is which).
  Otherwise unchanged by the columns/ammo/2-level rewrite above -- level
  2's "double stack" is just two of these, only one ever live at a time.
- **`scenes/screens/arcade_shooter_unit.gd`** (`ArcadeShooterUnit` extends
  `Node2D`) — a deployed shooter's visual: a tinted `CharacterSprite`
  (`identifier = "Template"`, same generic NPC every tower/enemy uses)
  plus a floating ammo-count `Label` (`set_ammo()`, positioned off
  `sprite.ground_offset_y` once the sprite's own `_ready()` has run),
  `play_slide()` (Walk, facing the board's center) and `play_attack()`
  (same call `ArcadeTowerDefenseTower` makes) on every hit.

**Match-3** (`match3`)
- **`scenes/screens/arcade_match3.gd`** (`ArcadeMatch3` extends
  `VBoxContainer`) — forwards clicks (select, then swap-attempt on an
  adjacent cell) and owns move count/score/win-lose; the board resolves
  everything else.
- **`scenes/screens/arcade_match3_board.gd`** (`ArcadeMatch3Board` extends
  `Control`) — owns generation (no pre-existing matches), match-finding,
  and the full pop -> gravity -> refill -> re-check cascade, with real
  slide animation (`_offset`, decayed by `Tween.tween_method`, so
  everything still renders through one `_draw()` call rather than one
  node per tile). `try_swap()`/`_resolve()` are coroutines.

**Tower Defense** (`tower_defense`)
- **`scenes/screens/arcade_tower_defense.gd`** (`ArcadeTowerDefense`
  extends `HBoxContainer`) — energy (earned by kills + clearing waves),
  tower-type selection + placement, wave/lives bookkeeping, win-lose.
- **`scenes/screens/arcade_tower_defense_board.gd`**
  (`ArcadeTowerDefenseBoard` extends `Control`) — the fixed U-shaped path
  (`_build_u_path()`), real-time `tick()`, all 3 tower types' targeting
  (furthest-along-path-first) + cooldowns, the 2-track upgrade system
  (`UpgradeTrack`, `upgrade_tower()`/`effective_cooldown()`/
  `effective_attack()`). Emits `enemy_killed`/`enemy_leaked`; knows
  nothing about currency or win/lose.
- **`scenes/screens/arcade_tower_defense_tower.gd`**
  (`ArcadeTowerDefenseTower` extends `Node2D`) — one placed tower: a
  stationary tinted `CharacterSprite` that plays a real Attack (melee/
  ranged) or Jump (AOE) animation when it fires.
- **`scenes/screens/arcade_tower_defense_enemy.gd`**
  (`ArcadeTowerDefenseEnemy` extends `Node2D`) — one enemy: a `Battler`-
  backed `CharacterSprite` walking the board's fixed path, `progress` (a
  float index into `path`) as its single source of truth — no
  `GridActor`/physics, the board drives `.position` from `progress` itself
  every `tick()`.

**Runner** (`runner`)
- **`scenes/screens/arcade_runner.gd`** (`ArcadeRunner` extends
  `HBoxContainer`) — lane/jump input forwarding, score/speed/spawn-
  interval ramp bookkeeping, win-lose.
- **`scenes/screens/arcade_runner_board.gd`** (`ArcadeRunnerBoard` extends
  `Control`) — lane math (`LANES` x `VISIBLE_ROWS`), obstacle spawn/scroll/
  resolve (`height`-aware — LOW clears with a jump, HIGH never does),
  isometric-correct draw order (sorted by `lane + row`, since plain spawn
  order is backwards for painter's-algorithm occlusion on this board).
- **`scenes/screens/arcade_runner_player.gd`** (`ArcadeRunnerPlayer`
  extends `Node2D`) — the player avatar: a tinted `CharacterSprite` at the
  board's front row, `_visual_lane` slides toward the authoritative `lane`
  for a run-not-teleport lane change, a real parabolic jump arc off
  `CharacterSprite.ground_offset_y` plus a shrinking ground shadow.

**Card Battler** (`card_battler`)
- **`scenes/screens/arcade_card_battler.gd`** (`ArcadeCardBattler` extends
  `HBoxContainer`) — the coin flip + alternating single-side turns
  (`_start_player_turn()`/`_start_enemy_turn()`), each side's own energy-
  per-turn schedule + one-time catch-up bonus, hand/placement, hover
  tooltip text, win-lose.
- **`scenes/screens/arcade_card_battler_board.gd`**
  (`ArcadeCardBattlerBoard` extends `Control`) — the 5-lane x 3-deep-per-
  side grid, `resolve_side(is_player)` (front-to-back, each occupied slot
  acts once: melee/ranged hit the other side's current frontmost unit in
  that lane or its life directly once empty, a healer heals its own
  lane), `unit_hovered()` for the tooltip.
- **`scenes/screens/arcade_card_battler_unit.gd`**
  (`ArcadeCardBattlerUnit` extends `Node2D`) — one unit: a `Battler`-
  backed `CharacterSprite` that only ever idles or plays a one-shot
  Attack/Jump swing, timed off `CharacterSprite.get_animation_duration()`
  so it snaps back to Idle exactly when the swing finishes.
- **`scenes/screens/card.gd`** (`Card` extends `Resource`) — one card's
  stats (`unit_type`: `&"melee"`/`&"ranged"`/`&"healer"`), `.tres` files in
  `scenes/screens/cards/`.
- **`scenes/screens/card_db.gd`** (`CardDb` extends `RefCounted`) —
  explicit preload registry of every `Card`.

**High Value Target** (`clash` internally)
- **`scenes/screens/arcade_clash.gd`** (`ArcadeClash` extends
  `HBoxContainer`) — real-time energy regen, the deploy palette
  (`TroopDb.deployable()`: troops, then buildings, then artillery spells),
  the "Mover Torre" and "Guardia" (next troop holds its cell) actions, AI
  guard posting then buying (troop-first, then domain-matched
  cells — see `_ai_tick()`'s own doc for why that order matters), win-lose.
- **`scenes/screens/arcade_clash_board.gd`** (`ArcadeClashBoard` extends
  `Control`) — the open 6x16 battlefield: terrain helpers (`is_water()`/
  `is_player_safe_zone()`/`is_player_half()`/etc.), `is_valid_deploy_cell()`
  (own half + domain-matched terrain) vs `is_valid_tower_cell()` (safe
  zone only), the per-domain BFS (`_find_path()`/`_is_passable()`),
  combat (`_nearest_enemy_in_range()`/`_fight()`), building lifespans, and
  `cast_artillery()` (instant AOE, never touches a tower).
- **`scenes/screens/arcade_clash_unit.gd`** (`ArcadeClashUnit` extends
  `Node2D`) — one troop/building/tower: a `Battler`-backed `CharacterSprite`
  with a floating HP bar, `cell_pos`/`cell`/`path` for open-2D movement
  (not lane-bound like Card Battler's units), and the `guarding` stance flag.
- **`scenes/screens/troop.gd`** (`Troop` extends `Resource`) — one troop/
  building/tower/artillery-card's stats across 4 `kind`s; `.tres` files in
  `scenes/screens/troops/`.
- **`scenes/screens/troop_db.gd`** (`TroopDb` extends `RefCounted`) —
  explicit preload registry; `deployable()` excludes the tower entry only,
  `TOWER_TROOP_ID` names it directly for `ArcadeClashBoard.setup()`.

**Coliseo** (wave-survival side room)
- **`scenes/worlds/coliseo/coliseo_layout.gd`** (`ColiseoLayout` extends
  `RefCounted`) — its own (0,0)-based room coordinates: one walled `SIZE`
  x `SIZE` arena, `door_cells()`/`entrance_cell()`/`spawn_cells()`.
- **`scenes/worlds/coliseo/coliseo_spawner.gd`** (`ColiseoSpawner` extends
  `Node`) — endless waves of the existing `HOSTILE` `NPC` type (no new
  combat/AI): a `Timer`-driven `_spawn_one()`, `wave_changed` signal, a
  `sight_range` so mobs chase once the player's close instead of just
  patrolling their spawn cell.
- **`scenes/worlds/coliseo/coliseo_topdown.gd`** (no `class_name`, extends
  `Node2D`) / **`coliseo_isometric.gd`** (same) — the two world-shape
  builds of the arena, same world grid API as the hub worlds so
  `WorldChrome`'s pieces don't need to know they're not in the hub.
- **`scenes/worlds/coliseo/coliseo_arena_topdown.gd`**
  (`ColiseoArenaTopdown` extends `Node2D`) — draws/collides the Top-Down
  arena: plain checkered floor + solid one-cell walls, no roof/face
  distinction (unlike the hub's Stardew-style rooms) since it's just an
  empty arena.
- **`autoload/teleport.gd`** (autoload `Teleport`, extends `Node`) —
  `go(world, target_scene, return_spawn)` / `return_from()`: round-trips
  the player between two scenes via `SaveStore.snapshot()`/`pending`
  (the same restore path save/load uses) without the visible save/load UI.
  `_live_globals()` always re-reads gold/clock/inventory/equipment fresh
  at each hop so neither leg is ever a stale rollback.
- **`scenes/common/teleport_door.gd`** (`TeleportDoor` extends `Area2D`)
  — a generic walk-into-trigger: `spawn(parent, world_pos, callback)`,
  calls `callback` once per crossing (re-arms on exit). Not Coliseo-
  specific — reusable anywhere a scene jump should read as a doorway.

## Dev tooling & misc

- **`tests/*_test.gd`/`.tscn`** — one suite per system; run each headless
  (`<godot> --headless --path . res://tests/<name>_test.tscn`) or the two
  windowed smoke tests without `--headless`. See SYSTEMS.md's own Dev
  tooling section for the full list and the GIF recorder
  (`tests/record_gif.gd`).
- **`autoload/build.gd`** (autoload-callable `Build`, no `extends` —
  static-only) — `Build.edition()` (`DEV`/`RELEASE`), from a custom
  feature tag per export preset; the editor always reads as `DEV`.

## Dialogue portraits

- `scenes/portrait/` (view, looks, maker, textbox layer), `assets/portraits/` (layers; see its README and LICENSE.md),
  `dialogic/portrait_style.tres`, `scenes/common/palette_ramp.gd` + `assets/palettes/`, `assets/shaders/palette_ramp.gdshader`.
