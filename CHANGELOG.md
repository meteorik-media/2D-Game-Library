# Changelog

Not strict semver — versioning here tracks how The Library grows:
**+0.1** per new system added, **+0.0.1** per bugfix or small step within an
existing system. There was never a formal release before this, so the
current, already-substantial state starts at **1.0.0** rather than 0.1.0.

## [1.6.5] - 2026-11-18 (free edition build)

The 1.6 feature set plus the bug fixes found since, and the public licensing
documents. This build keeps the 1.6.5 label even though it includes these
backports.

### Added

- **Dialogue portraits** (backport of the 1.11.0 / 1.12.1 work): `scenes/portrait/` (animated `PortraitView`, `PortraitLooks`,
  `PortraitMaker`, the wooden `portrait_textbox` Dialogic layer), `assets/portraits/` (own stickman art, 12 moods) and
  `dialogic/portrait_style.tres`. Timeline lines take a mood: `Passerby (happy): ...`. A "Retrato" button on the profile
  screen opens the maker. `PaletteRamp` and its shader come along for the skin / hair tint. `tests/portrait_test.gd`.

### Fixed

- **Unreadable text on light themes.** The shop's price tag and gold counter and the shop / crafting /
  gift / minigame feedback lines were plain engine labels (light font) and vanished on the light cozy
  panel. They now follow the theme's text color (`UiKit.tag_text()`, re-tinted live on a theme change).
  The "saved" status line uses `UiKit.good_color()`, dark green on a light panel. Eleven palette pairs
  under the contrast floor were tuned (cozy, cute and web_dark button text; cute accent; the dim
  "locked" text of cute, retro, parchment and velvet). New `tests/contrast_test.gd` guards the floor.
- **English mode was half Spanish.** About 75 strings (achievements, card battler / clash /
  match-3 / runner / tower defense / color shooter hints and messages, character info, gift,
  sleep and options screens, item hover hints) had no entry in `Loc.EN`. They do now, and the
  controls hint and the Coliseo hint (text authored in the `.tscn`) bind through `Loc` via the new
  `scenes/common/loc_label.gd`, so they follow the language live.
- **Favor went to the wrong NPC.** The shared intro and chat timelines hardcoded
  `"Passerby"`, so every NPC using them changed Passerby's Favor.
  `Favor.talking_to` (set by `NPC.interact()`, cleared when the timeline ends)
  plus `add_favor_to_talker()` / `add_favor_once_per_day_to_talker()` now credit
  whoever is speaking.
- **The first conversation replayed after every scene reload.**
  `Favor.has_met()` / `mark_met()` keep the flag in the saved per-NPC entry.
- **A right-click closed a running minigame** (`interact` is the right mouse
  button). Only Esc/pause or the Cerrar button close `MinigameLauncher` now.
- The player's collision box went from 32x32 to 24x24 so it fits through a
  one-cell gap without snagging.
- The Devtools tab had no container and spilled out of the panel: its controls
  now sit in a ScrollContainer (`PauseMenu.devtools_list`).

### Changed

- Removed the unused part of Dialogic's `Example Assets/` (sample portraits, backgrounds, fonts, text
  transitions); the stock layout still needs the "next" indicator and two typing sounds, which stay.
- `LICENSE` spells out the terms (use freely, credit when selling a game made
  with it, no reselling the library, no selling addons for it); new
  `THIRD_PARTY.md`; README has a free-edition section.
- New `Web` export preset (no threads, `tests/*` and `tools/*` excluded) and
  `export.bat web` / `zip` targets; `tools/make_source_zip.py` packs the
  tracked files into a distributable source zip.
- `export.bat` takes the engine from the `GODOT` environment variable (or
  `godot` on PATH) instead of a hardcoded path.
- Comments and docs no longer point at other repositories; `TODOs.txt` lists
  only what applies to this edition.

## [1.6.5] - 2026-10-12

Chair seating fix.

### Fixed

- Sitting on the chair: the player was pushed off the seat by the chair's own
  collision (still resolved while movement is locked), so they sat off-centre,
  and they kept whatever direction they had. `SeatedState` now drops the
  player's collision mask while seated and turns them to face the way the
  chair's arrow points (`PlacedObject.facing` -> `SeatedState._direction_name()`,
  Top-Down dominant axis / Isometric screen diagonals).

### Changed

- Renamed `topdown_rooms.gd` / `TopdownRooms` to `topdown_floor.gd` /
  `TopdownFloor` (the Top-Down counterpart of the Isometric world's
  `floor_layer`), so it is no longer confused with `topdown_world.gd`, the
  world's root script. The `Rooms` node and `rooms` variable keep their names.

## [1.6.4] - 2026-10-12

Social tab profiles (per-NPC gift tastes, schedules, birthdays), the rest of
the save-system follow-ups, and a sittable chair.

### Added

- **Social tab: Gustos / Horario / richer Info**, driven by
  `scenes/npc/npc_profiles.gd` (`NpcProfiles`, one `PROFILES` entry per NPC).
  - Gustos lists the NPC's reaction (loved/liked/neutral/disliked/hated) to
    every item the player has ALREADY given them (`Favor.record_gift()`/
    `known_gifts()`, saved with Favor), with a "descubiertos N / M" counter, a
    star on the Social button once all are found, and (Favor 4) a hint at one
    loved item still undiscovered.
  - Horario shows the NPC's `NpcSchedule` from Favor 3 and a live "Ahora: ..."
    line from Favor 4.
  - Info gets tiered bio lines (Favor 1/2/4) and a birthday (Favor 2; every
    `BIRTHDAY_CYCLE` = 28 game days).
- **Gift reactions**: `GiftScreen` scales Favor by the NPC's reaction (x2 /
  x1.5 / x1 / x-0.5 / x-1; negative docks Favor) and x2 on their birthday.
- **Borrar** button on every save slot (asks "¿Borrar?" first).
- **Sittable chair**: `Item.sittable` + `SeatedState`; Interact sits the
  player, a move key stands them up. The chair block now shows its letter as
  part of the top texture, rotated to the way it faces, with a small arrow on
  the seating side (`PlacedObject.facing`, skewed onto the top diamond in
  Isometric; `SouthRoomFurniture.LAYOUT` takes an optional facing per entry).
- **Social screen**: clicking a character in the Social tab opens a full-window
  `CharacterScreen` (portrait stand-in, name, big hearts with progress toward
  the next one, tabs Info/Gustos/Horario) instead of a small panel below the
  list; Esc returns to the pause menu. The Social list rows are now name on
  the left + 5 `HeartsRow` hearts on the right (filled = theme main color,
  empty = dark) instead of "name (Lv N)".

### Fixed

- Isometric: the seated player was drawn BEHIND the chair's cube (same-Y depth
  tie); `SeatedState` now bumps the player's `z_index` while seated.

### Changed

- Starting a new game (`SaveStore.start_new_game()`, from the Main Menu) now
  resets inventory, equipment, gold, Favor and the clock instead of carrying a
  previous run over.
- Scheduled NPC positions are intentionally not saved (derived from the
  restored clock), documented in `SaveStore`.
- The CharacterInfoPanel body scrolls.
- **Fixed the exit-time segfault (exit code 139) in npc/favor/chat/dialogic
  tests.** Root cause: Dialogic registers a runtime `DialogicCharacter` in
  the character directory (shared with Engine metadata + ProjectSettings,
  which outlive the scripting server) whenever a Text event names a speaker
  with no matching `.dch` -- the timelines said `Passerby:` but the file was
  `npc_placeholder.dch`. Renamed it to `dialogic/characters/Passerby.dch`
  (project.godot's directory entry too), and added the `ShutdownCleanup`
  autoload (`autoload/shutdown_cleanup.gd`) as a safety net that drops any
  runtime-registered entries on quit.
- **Fixed the "ObjectDB instances leaked at exit" noise** after
  `screens_smoke_test`: `main_menu.gd` `preload()`ed two screens, forming a
  script reference cycle Godot never frees; they are `load()`ed on demand now.
- `tests/rooms_test.gd` flake: `_walk_until()` already waits on a 6 s wall-clock
  deadline; 37 consecutive headless runs passed, so the TODO was retired.

## [1.6.3] - 2026-10-11

Backlog pass: bugfixes, High Value Target's "Guardia" stance, a south-room
chair, and a GUI scale option with its own separate world zoom.

### Added

- **GUI scale**: "Escala de interfaz" in Opciones (75/100/125/150%,
  `OptionsStore.ui_scale`, persisted) scales the whole GUI via
  `content_scale_factor`. The world does NOT change size: every `Camera2D`
  is set to `world_zoom / ui_scale` (`OptionsStore.camera_zoom()`), including
  cameras that enter the tree later.
- **World zoom**: a "Zoom del mundo" slider in Opciones
  (`OptionsStore.world_zoom`, persisted, default 1.6 = what the player scenes
  hardcoded before). The bottom-right "-"/"+" buttons now move this same
  value, so it survives reloads and stays in sync.
- **"Guardia" stance** in High Value Target: a sidebar toggle (exclusive with
  "Mover Torre", orthogonal to the troop selection) arms the NEXT troop
  deployed to hold its cell instead of marching on the enemy tower. A guard
  (`ArcadeClashUnit.guarding`) fights whatever enters its own range like a
  building does, but permanently (no lifespan). Ignored for buildings/
  artillery; disarms after one use. The AI posts up to
  `ArcadeClash.AI_GUARDS_WANTED` (2) guarding troops on the free cells
  nearest its own tower (never water units) before its random purchases.
  `ArcadeClashBoard.count_guards_near()`.
- **Silla** (`chair.tres`, id `chair`): a decorative-only 1x1 fixture beside
  the south room's bed (`SouthRoomFurniture.LAYOUT`, across 3 / up 2),
  unbreakable, solid for the player and NPC pathing, no interaction. Shows up
  in both worlds and on the minimap. `ItemDb.ALL` is now 27 items.
- `tests/view_scale_test.gd`, plus Guardia and chair cases in
  `tests/clash_test.gd`/`tests/rooms_test.gd`.

### Changed

- `ScreenBase.build_panel()` grows its panel in both directions (it stays
  centered at its real content height) and puts its body in a
  `ScrollContainer` capped to the viewport, so tall panels (Opciones) scroll
  instead of overflowing when the logical viewport shrinks at a bigger GUI
  scale.
- The pause menu's Opciones tab scrolls too, and every minigame is wrapped
  in a `ScrollContainer` by `MinigameLauncher`. High Value Target's troop
  palette is an `HFlowContainer` (wraps instead of pushing the sidebar off
  screen).

### Fixed

- Achievements' per-save progress bar no longer reads global state:
  `Achievements.progress(id, for_save)` now has a scope-aware mode (used by
  `AchievementsScreen` in SAVE scope), so an achievement unlocked in another
  save shows an empty bar here, matching its gray square.
- The standalone Options screen is no longer off-center with "Volver" at the
  screen edge (its hand-picked 920 height is gone).
- Isometric multi-cell furniture (the bed) reads as separate cells:
  `PlacedObject._draw()` paints the cubes back to front (by south-corner y)
  instead of in `cells` order, and each cube draws its 3 visible vertical
  edges. Top-down is unchanged.
- Removed the last 3 `UiKit.label(Loc.t(...))` double-wraps
  (`MinigameLauncher`, `AchievementToast`, `AchievementsScreen`).
- Test fixes: `items_test.gd`'s iso-placeable check reads `_footprints` (was
  the removed `_footprint`); `bed_test.gd`'s Esc check sends press+release
  and waits (bounded) for the event to land (was flaky); `rooms_test.gd`'s
  pickup check had an and/or precedence bug that called a freed node and now
  clears the inventory first; `inventory_test.gd` restores the world zoom it
  changes.

## [1.6.2] - 2026-10-06

Minimap upgrades (including **fast travel** from the minimap pedestal) and a
"Texturas" toggle for the theme finish.

### Added

- Opciones has a "Texturas" toggle (on by default, persisted in
  `options.cfg`) that turns `ThemeFx`'s per-theme texture/gradient finish on
  or off live (`OptionsStore.textures`/`set_textures()`). Options panel
  grown to 560x920 to fit the extra row.
- **Fast travel**, exclusive to the minimap pedestal's screen: hovering a room
  on the map highlights it (with its name in a hint line), clicking it moves
  the player to the nearest free floor cell around that room's central spot
  (never onto furniture), snaps the camera instead of letting it glide, and
  closes the screen. Free and instant, only the hub's 5 rooms (the Coliseo
  stays behind its own door). `MinimapScreen._travel_cell()`/
  `_on_room_clicked()`.
- **Minimapa tab** in the pause menu (between Social and Keybinds): the same
  map, view-only (no room picking, no travel), drawn bigger (13px tiles).
  Rebuilt on every open from whichever world the player is in; zones without
  the world grid API (the Coliseo) show "No hay mapa en esta zona".
- The minimap now draws every `PlacedObject` (beds, pedestals, workbench,
  arcade machines, anything player-placed) as a block in its own
  `Item.color`, and the player marker is an **arrow** pointing the way they
  face (`MinimapView.facing_dir()`, computed through the world's own grid so
  it's right in Isometric too).
- New shared world grid API method `grid_uv_to_cell(uv)` (both worlds), the
  inverse of `grid_cell_to_uv()`.

### Changed

- The minimap's floor, NPC dots and player arrow now follow the live UI theme
  (`MinimapView.floor_color()` + `UiKit` colors) instead of fixed colors.
- `MinimapScreen`/the Minimapa tab find the world as the player's parent
  rather than `current_scene`, so they work wherever the world is mounted.
- Added the minimap's strings to `Loc` (they were untranslated before).

## [1.6.1] - 2026-10-06

3 new UI themes, a subtle per-theme texture/gradient finish for all 9, and
the Minimap legibility fix.

### Added

- 3 new UI themes in Opciones' "Tema" row, bringing the total to 9:
  **Parchment** (aged fantasy-map scroll: tan paper, chunky sepia-ink
  borders, near-square corners, cartographer's-red accent), **Web Light**
  (flat website-GUI look: white panel, 1px gray borders, violet accent)
  and **Web Dark** (its neutral-gray equivalent -- same shapes, palette
  flipped). All three are plain `UiKit.THEMES` entries, no per-call-site
  changes needed.
- **`scenes/screens/theme_fx.gd`** (`ThemeFx`): a subtle per-theme finish
  drawn over every themed panel (anything built with `UiKit.panel_stylebox()`)
  and, for some themes, a faint gloss over primary buttons -- Cozy linen +
  warm light, Arcade neon grid + glow, Pixel dither, Retro CRT scanlines +
  vignette, Cute polka dots, Velvet sheen + pile, Parchment paper grain +
  burnt edges, Web Light/Dark a near-flat gradient (no texture). Draws via
  the Control's own `draw` signal (after its stylebox, before its children),
  so no nodes are added and the flat StyleBoxFlat stays untouched. Wired in
  once by `OptionsStore._ready()`; follows live theme switches. New
  `UiKit.THEME_ID` tracks the current theme id. Covered by
  `tests/theme_fx_test.gd`.

### Changed

- Minimap is now legible at 1920x1080: `MinimapView.TILE_PX` 4 -> 10 (the
  whole floor plan renders at roughly 260x300px instead of ~104x120), player/
  NPC marker radii scaled to match, and the frame's inner padding trimmed
  (8 -> 2px) so the map isn't surrounded by dead space.
- Options panel is wider/taller (480x460 -> 560x860) to fit the 9-button
  Tema row; the old size left the panel's content overflowing past its
  bottom edge.

### Fixed

- `MinimapScreen`'s "Minimapa" header no longer double-wraps its text in
  `Loc.t()` before handing it to `UiKit.label()` (which already binds it).

## [1.6.0.1] - 2026-09-29

File rewrite -- doc-comment and CHANGELOG pass across the repo, no logic
changes.

## [1.6.0] - 2026-09-29

Three new top-level systems (+0.1 each, bundled into one version, since 1.6
wasn't considered done until the minimap landed too): **Achievements**,
**Minimap**, and the **Audio** bus piping.

**Achievements** -- BOTH a per-save AND an account-wide list at once
(Stardew-style per-save stats layered under a Steam-style global list):
the GLOBAL list is Steam-style (once unlocked, stays
unlocked forever, independent of save slot or a new game), the SAVE-scoped
list tracks only THIS save's own history (can legitimately lag behind the
global list -- a fresh save starts every achievement back at 0/locked even
if a past save already unlocked it forever). The trigger CONDITIONS
themselves always read live per-save state either way. Fronted by two south
room pedestals: the achievements one (SAVE scope) and a new "Logros" main
menu button (GLOBAL scope).

**Minimap** -- a south room pedestal opens a small always-top-down view
(regardless of which world variant, Top-Down or Isometric, is actually live)
built straight from `RoomLayout`'s own room-coordinate floor plan, with a
"Mostrar NPCs" toggle.

**Audio** -- no music/SFX assets exist yet, but the bus piping (Music/SFX,
both -> Master) is wired end to end, ready for whenever assets land.

### Added

- **`autoload/achievements.gd`** (new autoload, `Achievements`): 15 starter
  achievements (`ACHIEVEMENTS`) picked to exercise a spread of different
  systems rather than to be a final curated list -- 100 gold,
  max favor with any character, surviving 5 minutes in the Coliseo,
  crafting/equipping/buying/sleeping for the first time, defeating your
  first hostile, clearing each of the 6 minigames individually plus a
  `clear_all_minigames` that auto-derives once the last of those 6 lands
  (no minigame needs to know about the other 5 -- `_on_unlocked()` checks
  this itself). Most wire up entirely from existing signals right in
  `_ready()` (`Gold.changed`, `Favor.favor_changed`, `GameClock.day_started`,
  `Inventory.equipment_changed`); the rest get one `report()` call at the
  exact moment they happen -- `MinigameLauncher.win()`,
  `CraftingScreen._take_output()`, `NPC._die()`,
  `ShopScreen._on_buy_pressed()`, and a new periodic survival timer in both
  Coliseo world scripts (`report_coliseo_seconds()`). `progress(id)` gives a
  live (current, target) for the handful of achievements with a meaningful
  partial state (gold/favor/coliseo-time/minigames-cleared) -- everything
  else just reads 0/1 until the instant it pops to 1/1. Storage
  (`storage_path`, a var like `SaveStore.save_dir` so tests can redirect it)
  is a single JSON file entirely separate from `SaveStore`'s per-slot saves.
- **`scenes/screens/achievements_screen.gd`** (`AchievementsScreen`, opened
  by the new pedestal): a grid of one flat-color square per achievement
  (locked = faint gray outline, unlocked = its own color, same placeholder
  convention as everywhere else in this project -- no icon art yet) with a
  thin progress bar along each square's bottom edge (`UiKit.style_progress_bar()`)
  so partial progress reads before the unlock itself lands, an overall
  "X/Y" counter, and a click-for-detail (name + description) panel below.
  Live-refreshes on `Achievements.unlocked` (connected via a named method,
  not a lambda -- a scene-local screen connecting to a persistent autoload's
  signal, see the project's own past lambda-leak lesson).
- **`scenes/common/achievement_toast.gd`** (`AchievementToast`): a brief
  "¡Logro desbloqueado! <name>" popup, same fade-after-a-few-seconds
  treatment as this project's other onboarding popup (the "WASD para
  moverte..." movement hint), plus a short synthesized two-note
  "ding" -- a tone generated in code (`_build_ding()`, a plain in-memory
  `AudioStreamWAV`), not an audio asset, since this project has no audio
  pipeline to source a real one from yet. Spawned by `Achievements.gd`
  itself straight onto `get_tree().root` so it shows above ANY screen/world,
  including a paused `MinigameLauncher` (an achievement can unlock
  mid-minigame). Multiple unlocks landing close together (routine for
  `clear_all_minigames`, which always fires right alongside the 6th
  individual minigame achievement) stack downward instead of overlapping at
  the same spot. Found and fixed along the way: spawning it with a direct
  `add_child()` from deep inside `report()`'s call stack could hit Godot's
  "Parent node is busy setting up children" guard if that happened while
  some OTHER node was mid-`_ready()` (e.g. a world spawning its fixtures) --
  the whole spawn+add+setup is now one `call_deferred()`'d unit instead.
- **South room pedestals** (`scenes/inventory/south_room_furniture.gd`):
  the achievements pedestal (`achievements_pedestal.tres`, new
  `Item.opens_achievements` flag mirroring `opens_crafting`/`sleeps`,
  wired the same way through `PlacedObject.interact()`) opens
  `AchievementsScreen` in SAVE scope. The minimap pedestal
  (`minimap_pedestal.tres`, new `Item.opens_minimap`) opens `MinimapScreen`.
  Both sit at the bed's own depth, symmetric across the doorway (west/east
  walls). New coverage in `tests/achievements_test.gd` (the autoload
  itself) and `tests/rooms_test.gd` (the pedestals' spawn + interact
  wiring, mirroring the bed's own coverage there).
- **Per-save achievement state, round-tripped through SaveStore**
  (`Achievements._save_state`/`is_unlocked_for_save()`/`progress()` still
  reading live systems): `report(id)` now always marks `id` unlocked for
  the CURRENT save (idempotent) and only additionally touches the GLOBAL
  list -- persisting + firing `unlocked` (the toast) -- the first time ever,
  so catching a save up to an already-globally-unlocked achievement doesn't
  re-pop the toast. `SaveStore.snapshot()`/`apply_pending()` carry
  `Achievements.get_save_state_list()`/`set_save_state()` the same way they
  already do Gold/Favor; a brand new game (`apply_pending()`'s fresh-start
  branch) calls `reset_save_state()`, mirroring `defeated`/`collected`
  being cleared there too. `AchievementsScreen` grew a `Scope` enum
  (`SAVE`/`GLOBAL`) and a second entry point, `open_global(tree)` (no
  player to movement-lock, called from `MainMenu`'s new "Logros" button) --
  GLOBAL scope reads `is_unlocked()`/`unlocked_count()` and shows a plain
  full/empty bar (no live per-save metric to read from the main menu, no
  save is even loaded there yet); SAVE scope is unchanged from before,
  just renamed onto the explicit per-save getters. New coverage in
  `tests/achievements_test.gd` (report()'s dual-state behavior, round-trip,
  reset, and the "save lags behind an already-global unlock doesn't re-fire
  the signal" case) and `tests/save_test.gd` (achievements survive a
  save/load round trip, and reset on a brand new game).
- **`scenes/screens/minimap_screen.gd`** (`MinimapScreen`, opened by the
  minimap pedestal) **+ `scenes/screens/minimap_view.gd`** (`MinimapView`,
  the actual drawing, same "screen hosts a dedicated custom-draw Control"
  split as ArcadeShooter/ArcadeShooterBoard): always a flat top-down view
  built from `RoomLayout.floor_cells(thick)` (room coordinates, the SAME
  layout data both world variants already share) regardless of which world
  is actually live, each floor tile a tiny flat-color block. `thick` is
  read once at open time from the live world's own `grid_is_isometric()`,
  since the two world variants' room offsets genuinely differ (see
  `RoomLayout`'s own class doc comment) and floor cells + entity markers
  have to agree on the same (u, v) space. A "Mostrar NPCs" toggle draws a
  small circle per `npcs`-group node on top of the always-shown player
  marker; both track live positions every frame this screen is open, since
  the player being movement-LOCKED while open (same convention as
  Achievements/Gift/Shop/SleepConfirm) doesn't stop the world's own NPCs
  from patrolling in the background -- unlike PauseMenu, this isn't a real
  `get_tree().paused`. New shared "world grid API" method,
  `grid_cell_to_uv(cell)`, implemented by both `topdown_world.gd` (wraps
  `RoomLayout.topdown_uv()`) and `isometric_world.gd` (dots the offset from
  `_sw_cell` against `_east_delta`/`_north_delta`, which are always
  orthogonal grid-aligned unit vectors -- see that method's own doc
  comment) -- the inverse of each world's existing `room_cell()`. New
  coverage in `tests/rooms_test.gd` (the pedestal's interact wiring,
  `grid_cell_to_uv()` round-tripping `room_cell()` for both world variants,
  and `MinimapView`'s own bounds/toggle behavior).
- **`autoload/audio.gd`** (new autoload, `Audio`): background music + SFX
  plumbing -- two buses
  ("Music", "SFX", both sending to "Master") created at runtime, so no
  `default_bus_layout.tres` is needed. `play_main_theme()` is idempotent
  and a no-op today (no asset exists at `MAIN_THEME_PATH` yet -- a
  `push_warning()` says so once at boot, via `ResourceLoader.exists()`
  first so a missing asset doesn't spam a load error on every run) and
  `play_sfx(stream)` is the hook for any future one-shot effect. Volumes
  live on `OptionsStore` (`music_volume`/`sfx_volume`, linear 0..1,
  persisted, new "Música"/"Efectos" sliders in `OptionsScreen` beside the
  existing "Volumen"/master one) -- `Audio` just applies them to its own
  buses (`apply_volumes()`), called once at its own boot and again from
  each new setter. Called once, today a no-op, from `MainMenu._ready()`.

## [1.5.4] - 2026-09-29

Color Shooter (`shooter`) follow-ups from 1.5.3 -- a balance fix, a visual
gap, and a layout bug, all a +0.0.1 step within the existing minigame.

### Changed

- **Exact ammo-to-tile-count dispenser generation, still spread across
  several tokens** (`scenes/screens/arcade_shooter.gd`'s
  `_generate_dispenser()`): each color's total dispensed ammo now lands
  EXACTLY on that color's tile count (not just "at least", which could
  overshoot by up to `AMMO_MAX - 1`, or even the tighter "next multiple of
  5" this went through as an intermediate step). Every color's tokens are
  still random 5..40-multiples-of-5 chunks, EXCEPT the first one dealt for
  that color (topmost row, leftmost column tie-break -- the one the player
  sees first), which absorbs whatever exact amount is left over, any value
  in `[AMMO_STEP, AMMO_MAX]` -- so a full clear never leaves so much as one
  point of ammo sitting unspent in the waiting pool. Splitting is now also
  FORCED up to a `MIN_TOKENS_PER_COLOR` floor (3) whenever a color has
  enough tiles to support it, not just "while there's more than `AMMO_MAX`
  left" -- that alone made most colors (whose whole need usually already
  fits under `AMMO_MAX`) come out as one single giant token once made exact,
  which trivialized the dispenser into "one shot per color" (caught
  immediately after the exact-match fix shipped, caught in playtesting; the
  floor itself went 1 -> 2 -> 3 tokens across a couple of follow-up
  playtests before landing here). A color's need now normally comes out as
  3+ tokens (e.g. 36 as 15+10+5+6), degrading gracefully to fewer only when
  the color truly doesn't have enough tiles to support the floor. `tests/
  shooter_test.gd`'s dispenser test asserts the exact match, that only
  each color's first-dealt token is ever off the multiples-of-5 grid, and
  that any color with enough tiles hits the `MIN_TOKENS_PER_COLOR` floor.
- **Level 2's "double stack" now actually looks stacked, in grayscale**
  (`scenes/screens/arcade_shooter_board.gd`'s new `show_stack_beneath`
  + `stack_beneath_grid`/`stack_beneath_colors`): the REAL bottom board is
  now pre-generated the instant level 2's top phase starts
  (`ArcadeShooter._generate_pending_bottom()`), purely so the top board
  can draw it, desaturated to grayscale (same luma-weighted formula per
  cell, so brightness differences still read but hue doesn't), peeking out
  from beneath its own tiles and showing through its own ~30%-empty gaps
  -- reads as "there's a second, real board physically stacked under this
  one" instead of the old instant top-to-bottom swap or the flat-gray
  placeholder this first went through, without giving away exactly which
  color is which. That exact same pre-generated layout then becomes the
  real bottom board once the top phase actually clears (passed through as
  `forced_grid`/`forced_order`), so the preview is never a lie.
- **Draining a dispenser column no longer shoves the rest of the row left**
  (`ArcadeShooter._refresh_dispenser_ui()`): an emptied column used to
  render zero children and collapse to 0 width, visibly shifting every
  column after it over -- it now renders one faint placeholder slot (the
  same look the waiting pool already uses for a free spot) so it keeps its
  own button-width footprint instead.

## [1.5.3] - 2026-09-28

Color Shooter (`shooter`) reworked from a single-shooter puzzle into a real
resource-management arcade game -- a +0.0.1 step within the existing
minigame, no new top-level system.

### Changed

- **Color Shooter rewrite** (`scenes/screens/arcade_shooter.gd` +
  `arcade_shooter_board.gd` + new `arcade_shooter_unit.gd`): the 7x6 board
  and single-color-token side queue are gone. The board is now 15x15
  across 6 colors; the dispenser is 4 MIXED-color columns of ammo tokens
  (5..40, always a multiple of 5, generated so each color's total ammo
  covers its own tile count) -- only the front of a column can ever
  launch. Returning shooters join a single SHARED waiting pool (up to 4,
  unordered -- any free spot, not tied to which column a shooter came
  from; deploying one compacts the rest instead of leaving a gap, and a
  returnee only loses the game if the WHOLE pool is already full, not
  just "its" spot -- an earlier version tied each shooter to its own
  column's single waiting cell, which could lose the game with 3 other
  cells sitting empty; fixed after being reported).
  A launched shooter is a real tinted `CharacterSprite` NPC
  (`ArcadeShooterUnit`, the same pattern `ArcadeTowerDefenseTower` already
  uses, its remaining ammo shown live above its head) that slides a
  SHARED route (Horario/Antihorario/Vertical/Horizontal, one picker for
  every shooter in play at once -- only changeable while none are
  currently travelling, so it can't apply differently to shooters already
  mid-lap) always facing the board's center, popping the outermost
  standing tile of its own color at each layer (costing 1 ammo) and
  firing a real Attack swing plus a small flying projectile dot at the
  exact tile hit on every shot -- any number of shooters can be out at
  once, throttled only by a small shared launch cooldown, the anti-spam
  "trick". Running out of ammo mid-lap despawns a shooter; surviving a
  full lap with ammo left tries to join the waiting pool. 2 levels to win
  instead of 1: level 2 is a "double stack" whose bottom board is provably
  inert (not generated, not drawn, fed by no dispenser) until the top
  board's `remaining() == 0`; losing during level 2 restarts level 2's own
  top phase, not the whole machine.

## [1.5.2] - 2026-09-27

Multi-cell placeables (the first non-1x1 fixture), sleep + autosave, and a
South Room wall-thickness fix, plus 3 new UI themes and a stack-size
refactor already sitting in the tree -- a +0.0.1 step, no new top-level
system.

### Added

- **Multi-cell `PlacedObject`** (`PlacedObject.cells_for()`/`extra_cells`): a
  placeable can now span more than one grid cell -- anchor cell first,
  `Item.size` (default `(1, 1)`) says how many more, each cell gets its own
  collision/render footprint, one shared interact area + label sits at the
  whole footprint's centroid. Zero changes needed at any of the ~20 existing
  single-cell `PlacedObject.spawn()` call sites. Only a fixture SPAWNER that
  resolves `extra_cells` itself actually honors `Item.size` -- `ItemUse`'s
  own player-driven placement still only ever occupies the one cell under
  the cursor.
- **The bed** (`scenes/inventory/items/bed.tres`): South Room's first real
  fixture, and the project's first 1x2 placeable (testing non-1x1 tile
  sizes). Right-click (Interact) opens a
  Sí/Cancelar `SleepConfirmScreen` ("¿Seguro que quieres dormir y pasar al
  día siguiente?"); Sí skips to the next day (`GameClock.add_hours()`, the
  same public hook a normal tick already goes through) and autosaves.
- **Autosave + `SaveStore.active_slot`**: autosave writes to whichever slot
  is "active" -- the slot loaded this session by default, or whichever slot
  got manually saved to instead during the CURRENT session, reset
  back to the default every time MainMenu loads (a session boundary). Every
  save (autosave included) also rolls the slot's previous file into a
  `.old` backup first, Stardew-style, so a corrupt or interrupted write
  doesn't cost the whole slot -- `read_slot()` falls back to the backup if
  the primary is missing/unreadable.
- 3 new UI themes -- **Retro**, **Cute**, **Velvet** -- alongside
  Cozy/Arcade/Pixel (Opciones' "Tema" row), with supporting restyling across
  the health/gold/clock HUD and the Keybinds panel.
- Bigger player sprite preview in the Inventario tab's character panel.
- The "WASD/Flechas..." movement hint now fades out and stays gone after a
  few seconds instead of sitting on screen the whole session.

### Changed

- Top-Down's south wall now gets the same roof+face (1 roof + `FACE_ROWS`
  face, 4 cells thick) treatment the north wall already had, instead of the
  thin 2-cell side-wall treatment -- both are walls the camera looks at
  head-on (north AND south), unlike east/west which are seen edge-on. A
  global `RoomLayout` fix (`wall_cells()`/`south_start()`), not
  main-room-specific -- every room's own south-facing wall reads the same
  way now.
- `Item.max_stack` is now derived per-CATEGORY (`Item.default_max_stack()`)
  instead of a per-item `@export` override -- one fewer knob to keep
  consistent across 20+ item `.tres` files. Two new categories:
  `CONSUMABLE_RARE` (key-item-shaped, never usable via Interact, caps at 1)
  and `MATERIAL` (raw crafting materials, caps at 99 like `PLACEABLE`).

### Known issues

- Isometric multi-cell fixtures (the bed) render correctly and are fully
  solid/interactable, but two same-colored adjacent cells can visually blend
  into what reads as one slightly irregular block instead of two distinct
  tiles -- Top-Down doesn't have this since each cell keeps its own visible
  outline. Cosmetic only; worth a look before a second multi-cell item
  ships.
- `tests/screens_smoke_test.tscn` logs an unexplained "resources still in
  use"/"ObjectDB leaked" warning at headless exit -- the only test in the
  whole suite (28 files) that does, though it still passes. Not chased down
  yet.

## [1.5.1] - 2026-09-26

A UI theme system (3 selectable looks, Cozy the new default) plus a handful
of small fixes/polish items from the backlog -- a +0.0.1 step within the
existing menu/screen system, not a new gameplay system.

### Added

- **UI themes**: Opciones gets a new "Tema" row picking between 3 full
  looks -- **Cozy** (warm wood-brown/parchment, rounded pill buttons, the new
  default), **Arcade** (the project's original dark navy/cyan look, kept as a
  selectable option), and **Pixel** (dark purple/gold, hard corners, chunky
  borders). Every Button/Panel/Tab across the whole project gets a real
  StyleBoxFlat look for the first time (normal/hover/pressed/disabled/focus)
  -- previously every button rendered through the engine's own bland default
  theme regardless of UiKit's own color constants, which only ever colored
  panel backgrounds and label text. `UiKit.apply_theme()` repoints ~20
  static vars every existing call site across the project already reads, so
  switching themes needed zero changes at any of them. Switching Tema with a
  screen already open (PauseMenu especially) restyles it in place instead of
  needing to be reopened, the same real-time bar language-switching already
  meets (`UiKit.retheme_tree()`, mirroring `Loc.retranslate_tree()`).
  Persisted via OptionsStore alongside language/volume/fullscreen. Real
  per-theme fonts are intentionally out of scope for now -- all 3 reuse the
  project's existing bundled Pixelify Sans; differentiation is entirely
  color/shape/border.
- **Save/load: overwrite confirmation**: saving into an already-occupied
  slot now asks "¿Sobrescribir?" (Sí/Cancelar) instead of overwriting the
  instant Guardar is pressed. An empty slot still saves immediately.

### Changed

- **High Value Target (Clash)**: the floating health bar over a unit now
  colors by SIDE (green = yours, red = the rival's) instead of by remaining
  HP fraction, so a mirrored matchup (the same troop type on both sides)
  reads as two different armies at a glance. Bar length still shows
  remaining HP either way.

## [1.5.0] - 2026-09-25

Relationships: Favor, repeatable chat, gifting with an origin-tag Favor
multiplier, a Stardew-style Social tab, and Crafting (Workbench) -- five new
systems plus follow-up fixes from actually playing with them, a +0.1 step.

### Added

- **Favor** (`autoload/favor.gd`): a per-NPC relationship meter -- tiered levels at a fixed
  points-per-level, driven from Dialogic timelines via a `Call` event on a
  choice branch. Saved by SaveStore. A devtool-gated bare-number overlay
  (`favor_dialogue_overlay.gd`) shows live Favor changes above the textbox
  while testing dialogue.
- **Repeatable chat**: an NPC's first Interact plays its one-shot intro
  timeline as before; every Interact after that plays a short, non-branching
  `chat_timeline_path` instead (so far: YellowNPC), granting a small
  once-per-day Favor trickle that can't be farmed by re-chatting back to back.
- **Gifting**: a `gift` input (G by default) opens `GiftScreen` for every
  giftable NPC in range (a tab per candidate if more than one), listing owned
  stacks grouped by item AND origin -- see origin tags below. Giving one away
  grants Favor scaled by the stack's origin (bought ×1.0, crafted ×1.5,
  looted ×1.25, mob-drop ×2.0). WHICH item an NPC actually likes is
  deliberately not built yet (see TODOs.txt) -- this release is the
  multiplier plumbing, working the same regardless of item or NPC.
- **Inventory origin tags** (`Inventory.TAG_CRAFTED`/`TAG_LOOTED`/
  `TAG_MOB_DROP`): every stack now remembers where it came from (crafted,
  looted, a mob drop, or "" for bought/starting), carried through drops,
  re-pickup and save/load. Two stacks of the same item but different tags
  never merge, so a gift list (or any future per-origin logic) always sees
  them as distinct. Shown in the Inventario tab as a small corner badge
  (amber/green/crimson, colored per tag) plus a tooltip "Origen: ..." line,
  both skipped entirely for an untagged stack.
- **Crafting**: a Workbench fixture (in the shop room, both worlds) opens a
  4x4 shaped grid on Interact -- Minecraft rules, a recipe matches at any
  offset inside the grid as long as every other cell is empty. Three demo
  recipes (2x2 stone/wood blocks, a 3x3 wooden pickaxe). Shares the
  Inventario tab's cursor-carry click model (not native Godot drag-and-drop),
  including drag-painting across several slots at once.
- **Social tab redesign** (Stardew-style): instead of a flat label,
  one button per known character (plus "Jugador" for the player) opens a
  panel below the list with an Info sub-tab (Favor level/points, or the
  player's own HP/Gold/equipped defense) and, for NPCs, a Gustos sub-tab
  showing the gift tag multipliers above. The Inventario tab's previously-
  empty "reserved for player info" box is now a real button into the exact
  same panel.
- Orange (the original scene NPC) now has its own `favor_id` alongside
  Yellow's, so there are two real giftable NPCs to test multiplier
  differences against.

### Changed

- Stack size raised to 99 (Stardew-style) for ordinary materials,
  consumables and placeable blocks (potions, apples, wood/stone blocks, the
  crafting table) -- left at 1 on purpose for tools, clothes and unique
  fixtures like the Workbench, which are worn/wielded/placed one at a time.

### Fixed

- Holding a placeable item in hand could make Interact place it instead of
  opening the Workbench (or, same root cause, talking to an NPC) even while
  standing right next to it: a fixture/NPC's proximity Area2D can take a few
  physics frames to register overlap with a body that just arrived, and
  pressing Interact in that window fell through to using/placing the held
  item. Fixed by also scanning for a target by actual distance on every
  Interact press, not just the signal-tracked proximity list.

## [1.4.2] - 2026-09-24

Documentation pass -- a +0.0.1 step, no gameplay code touched.

### Added

- [FILE_GUIDE.md](FILE_GUIDE.md): a new file-by-file companion to
  SYSTEMS.md, covering every script in the project (class name, public
  API, gotchas). SYSTEMS.md groups by feature; this groups the same way
  but one entry per file, so "what does `this_file.gd` do" has a direct
  answer without reading the implementation.
- SYSTEMS.md gained a whole "Arcade room, Coliseo & minigames" section --
  previously undocumented there despite covering 6 shipped minigames plus
  the Coliseo side room; also fixed the test-suite list in both
  SYSTEMS.md and README.md, which was missing `arcade`/`coliseo` and all
  6 per-minigame test files.
- TODOs.txt: two new pending (not yet built) backlog entries --
  a South hub room (achievements pedestal, minimap pedestal, a bed, room
  for cozy/homey furniture tests) and High Value Target tying its health
  bar color to side (always green for the player, red for the rival)
  instead of HP ratio, for troops that look identical on both sides of a
  mirrored matchup.

## [1.4.1] - 2026-09-24

High Value Target follow-up, after actually playing 1.4.0's
redesign -- a +0.0.1 step within the now-complete arcade system, not a new
one.

### Added

- A 4th `Troop` `kind`, `&"artillery"` -- a one-shot spell card (Bombardeo,
  the first of these, "para tenerlo") that never spawns a unit: casting it
  deals instant AOE damage to every troop/building of EITHER side (never a
  tower) within its own radius of wherever you click, anywhere on the
  board at all -- no deploy-zone restriction, unlike placing a real unit.
  The AI's own rotation deliberately skips artillery -- casting it well
  needs real targeting smarts a random-empty-cell heuristic can't provide.

### Changed

- Deploying a troop/building is no longer scoped to just the SAFE_ZONE_ROWS
  safe zone -- it's now valid anywhere across that side's own HALF of the
  board. Moving the TOWER itself (`is_valid_tower_cell()`, split out from
  the old, now-wider `is_valid_deploy_cell()`) stays scoped to just the
  safe zone on purpose -- only deploying got wider.

### Fixed

- A water-exclusive troop (Barcaza) deployed onto dry land just sat there
  stuck forever, since it can never path onto land at all. Deploy validity
  now also checks the troop's own `domain` against the target cell's
  terrain (land refuses water, water refuses anything but water). The AI
  had the identical latent bug (it picked a random empty cell before
  picking a troop, so a water-exclusive pick could still land on dry
  ground) -- reordered to pick the troop first, then scan for cells that
  troop's own domain can actually stand on.

## [1.4.0] - 2026-09-24

High Value Target (the 6th and last of the arcade's planned minigames,
`clash` internally -- the display name is the only thing renamed, so it
doesn't read as a Clash Royale clone) -- the whole arcade
system (all 6 machines) is now done, so this is the +0.1 step 1.3.4's own
note said would be reserved for exactly this.

### Added

**Minigame 6: High Value Target** (`clash`)
- An open COLS(6) x ROWS(16) battlefield (ArcadeClashBoard) instead of
  fixed lanes -- real time throughout (unlike every turn-based minigame
  here), same tick(delta) idea as Tower Defense/Runner. A water strip runs
  down the middle of the contested rows; each side has its own safe zone
  at its own edge where its real, movable TOWER lives and where it alone
  may deploy anything at all.
- `Troop` resource + `TroopDb` mirror Card/CardDb across 3 kinds sharing
  one Battler-ready stat shape: troops (10 in total -- 4 land, 1
  water-exclusive, 1 amphibious, 1 flying), buildings (a turret and a
  0-attack aggro-stealing shield, both self-destructing after their own
  lifespan regardless of HP), and each side's own tower (never deployable,
  spawned automatically).
- A deployed troop paths on its own toward the opposing tower -- a real
  BFS pathfind scoped to its own domain (land never enters water, water
  never leaves it, amphibious crosses both, flying ignores terrain AND
  buildings for a straight line) -- unless something enemy is already
  within its own attack range, in which case it just stops and trades hits
  on cooldown with whatever's nearest instead (same cooldown-driven combat
  every other minigame's own units/towers already use here). A shield
  building parked in a chokepoint "steals aggro" for free this way, simply
  by being the nearest enemy thing once something gets close.
- No turns, no hand/deck: energy (renamed from "elixir") regenerates for
  both sides on its own real-time clock (capped, never spent down to
  nothing forever), and the deploy palette is always fully visible --
  select whichever you can afford and tap an empty cell of your own safe
  zone to drop it there. A dedicated "Mover Torre" action relocates your
  own tower anywhere else in that same safe zone instead. A simple
  opponent AI buys a random affordable deployable into a random empty cell
  of its own safe zone every couple of seconds, same spirit as Card
  Battler's own placement heuristic. Destroying the opponent's tower wins;
  losing your own is a real loss (Reintentar deals a fresh match).

### Fixed

- Selecting a troop from the palette didn't work at all -- the buttons were
  being destroyed and recreated from scratch every single real-time frame
  (`_process()` → `_update_labels()` → a full rebuild), so a click's press
  and release almost never landed on the same button instance. The palette
  now only rebuilds when the roster actually changes (a new match), and
  just flips existing buttons' state every frame instead.

## [1.3.4] - 2026-09-24

Card Battler (the 5th of the arcade's 6 planned minigames) -- still a
+0.0.1 step within the arcade system for the same reason 1.3.2/1.3.3 were,
see below. 1.4.0 stays reserved for when the whole arcade (all 6 minigames)
is done.

### Added

**Minigame 5: Card Battler** (`card_battler`)
- A 5-lane, 6-row board (ArcadeCardBattlerBoard): 3 rows of depth per side
  (front/mid/back), the two sides' front rows facing off on the middle
  line, backs on the board's outer edges -- diamond cells in Isometric /
  squares in Top-Down, same GridSkin convention as every other minigame
  board. Each (lane, depth) slot holds at most one unit
  (ArcadeCardBattlerUnit, a real Battler-backed CharacterSprite, the same
  "walking NPC" treatment as Tower Defense's towers/enemies, just
  stationary here).
- `Card` resource + `CardDb` mirror `Item`/`ItemDb` -- 8 cards (Recluta,
  Arquera, Escudero, Portaescudos, Caballero, Campeón, Ballestera, Médico),
  cheap-and-weak to expensive-and-strong, whose stats plug straight into
  `Battler.setup()`. Each card has a `unit_type` -- melee or ranged (both
  attack the same target, just a different stat shape and AI depth
  preference) or healer (heals its own lane's allies instead of attacking).
- Turn-based, unlike Tower Defense/Runner's real-time loop: placing a card
  picks its exact (lane, depth) slot by clicking that cell directly, so
  where you put your tank is a real choice. Turns genuinely alternate
  between sides -- a coin flip at match start decides who takes turn 1, and
  only the side whose turn it is gains energy, places cards, and attacks;
  the other side sits untouched until its own turn comes back around, so
  the "acts first" edge isn't fixed to the same side every match. Energy
  starts small and grows by MORE each time a side's own turn comes back
  around (3 on its own turn 1, 4 on its own turn 2, 5 on its own turn 3, and
  so on, on top of whatever's left unspent, never capped) -- both sides use
  this identical per-own-turn schedule, and the only asymmetry is a
  one-time +1 "catch-up" the coin flip's loser gets on ITS own turn 1, so
  the gap between the two sides' total energy stays a flat 1 for the whole
  match instead of ever widening. "Terminar turno" resolves the player's
  own units, then hands
  off to a simple opponent AI that places its own cards (preferring each
  card's natural depth when it's free) and resolves its own attacks before
  handing back: front depth to back, a melee/ranged unit attacks the enemy
  lane's current frontmost unit (the "tank") -- if that unit died to an
  earlier, more-forward attack on the SAME side's turn, the next attacker's
  target cascades to whoever's now frontmost instead; a healer instead
  heals every living ally in its own lane; and a unit with nothing left to
  block it in the enemy lane hits that side's life total directly (and
  stays put, a real "siege" unit until something arrives to block it).
  Reducing the opponent's life to 0 wins; losing your own is a real loss
  (Reintentar deals a fresh game, and the life header now correctly shows 0
  the instant that happens instead of freezing on the turn before).
- Isometric now gets a bigger cell than Top-Down, each unit scaled up to
  match 1:1 with it, so the board doesn't read as tiny next to Top-Down's --
  no absolute size boost on top of that ratio, unlike ArcadeRunner's own
  iso scaling (this board packs 3 units per side into one lane, tight
  enough that the extra boost read as way too big). Units also now draw in
  correct front-to-back order in Isometric (y-sorted) instead of by
  placement order; every unit shows a small floating HP bar; and an
  attacking/healing unit's animation now plays exactly one loop and returns
  to Idle on its own, instead of looping until the next round overwrote it.
- Hovering any placed unit (either side) now shows a small floating stat
  tooltip -- name, type, ATK/DEF (or heal power for a healer), current/max
  HP -- that follows the mouse and fades out shortly after it moves away
  instead of vanishing instantly.

## [1.3.3] - 2026-09-24

Runner (the 4th of the arcade's 6 planned minigames) -- still a +0.0.1 step
within the arcade system for the same reason 1.3.2 was, see below.

### Added

**Minigame 4: Runner** (`runner`)
- A small 3-lane board (ArcadeRunnerBoard) -- Top-Down reads as straight
  vertical lanes, Isometric as diagonal lanes along the same screen axes iso
  player movement already uses, entirely for free from GridSkin's own affine
  cell math, no per-shape code needed.
- The player is a real "walking NPC" (a tinted CharacterSprite, same
  Template sheet set as every other minigame unit) fixed at the board's
  front row, either changing lane -- sidebar buttons, the world's own
  move_left/move_right keys, or clicking a lane directly on the board,
  sliding between lanes and facing the way it's actually moving, the same
  idea Tower Defense's enemies already use -- or jumping in place
  (Espacio/W, or a sidebar button; a real Jump animation, same sheet Tower
  Defense's own AOE tower already uses).
- Obstacles scroll toward the player one at a time in a single random lane
  (never a whole row at once, so at least 2 of the 3 lanes always stay
  open) and have a height: a LOW hazard reaching the player's own lane can
  be jumped over harmlessly; a HIGH one always hits regardless -- jumping
  only clears one block's worth of height, not two. A coin always adds
  score if it's in the lane, jumping or not.
- Score accrues automatically the longer a run lasts, plus a flat bonus per
  coin; reaching the target score wins. Both the scroll speed and how often
  obstacles spawn ramp up (capped) the longer a run lasts. No lives -- one
  hazard hit (that jumping didn't clear) ends the run immediately
  (Reintentar deals a fresh run).
- `GridSkin.draw_block()`/`block_top_polygon()` gained an optional `height`
  param (default 1.0, every existing call site unaffected) so a board can
  draw a genuinely taller block -- used for Runner's HIGH hazards. A HIGH
  hazard is also a distinct color (not just taller) in either world shape,
  since height alone read as too subtle to reliably notice.
- `CharacterSprite` gained a per-instance `display_scale_multiplier`
  (default 1.0, unaffected everywhere else) so one specific unit can read
  bigger than the shared default, and a public `ground_offset_y` a caller
  can use as a known "ground level" to lift a sprite away from/back to
  (e.g. a jump) without re-deriving the same feet-anchor math -- both used
  by the Runner's own player: the sprite now visibly lifts along a
  parabolic arc during a jump, with a ground shadow that shrinks at the
  peak, instead of playing the Jump animation flat on the same plane the
  whole time. Isometric also uses a bigger board cell size than Top-Down's
  own -- its diamond footprint reads much shorter than a square board's
  for the same cell size, which made the whole minigame look tiny on the
  fullscreen panel; the player (and its jump height) scales proportionally
  to whichever cell size it's handed, so the size balance stays the same
  either way.
- The overworld's own Player/IsoPlayerMover can now jump too (Space only,
  a new `jump` input action -- deliberately not also bound to move_up/W,
  since W is already real movement out here), same one-shot Attack/
  Interact-style animation -- but with a real effect on top of it: it lets
  the player climb onto (and stand visibly on top of) a placed block
  specifically, never a wall or room boundary. A placed block's own
  collision now sits on a dedicated bit only this ability ever drops from
  the player's own collision_mask (temporarily, or for as long as it's
  actually standing on one); a wall's collision never carries that bit, so
  a wall is never climbable that way. NPCs keep colliding with blocks
  exactly like before (their own mask picked up the same bit).

### Fixed
- `CharacterSprite.play_moving()` could crash if a caller played an
  animation the same frame a freshly `add_child()`'d sprite hadn't reached
  its own `_ready()` yet (sprite_frames still null) -- now no-ops safely
  like the rest of the class already does.
- `IsoPlayerMover._current_target_npc()` still had the old "most recently
  entered" behavior the original Phase 4.1 arcade bugfix already fixed on
  Player (the Top-Down world's own mover) -- a separate, never-updated
  copy of the same method, found while wiring up the overworld's jump.
  Fixed to match: Interact now targets whichever nearby NPC/machine is
  actually closest, in Isometric too.
- Runner in Isometric: obstacles could clip through each other instead of
  properly occluding, because they drew in plain spawn order -- which, in
  real play, is actually backwards from correct back-to-front painting
  (an older obstacle is always further along/nearer than a newer one).
  Now sorts by depth before drawing every frame.

## [1.3.2] - 2026-09-24

Tower Defense (the 3rd of the arcade's 6 planned minigames) plus 2 bugfixes
found along the way. 1.4.0 stays reserved for when the whole arcade (all 6
minigames) is done, so this whole minigame -- and its follow-up polish --
lands as a +0.0.1 step within the arcade system, not its own +0.1.

### Added

**Minigame 3: Tower Defense** (`tower_defense`)
- A fixed U-shaped enemy path (down the left side, across the bottom, up
  the right side of an 11x7 board) leaves the middle -- and a margin around
  the U -- free to build on. Place towers on any other cell (energy-gated,
  earned by kills and clearing waves) that auto-attack on their own -- no
  aiming. Runs in real time (`tick(delta)`) rather than turn-by-turn like
  Match-3/Shooter.
- Towers and enemies are real "walking NPC" units (ArcadeTowerDefenseTower/
  -Enemy) -- a tinted CharacterSprite, the same Template sheet every
  Player/NPC in the game already uses -- instead of flat drawn shapes.
  Melee/Ranged towers play a real Attack swing aimed at their target; the
  AOE tower plays a real Jump; enemies walk with a real Walk animation,
  facing whichever way they're actually moving.
- 3 tower types: a melee hitter, a ranged "fireball" thrower whose damage
  travels as a real projectile and lands on arrival, and an AOE tower
  (Jump + expanding ring) that hits everyone in its radius at once. All 3
  target whichever enemy in range has walked furthest along the path.
- Click a placed tower to select it and upgrade it from the sidebar instead
  of buying a new one there -- 2 independent tracks (Speed, Power), each up
  to 3 levels, each costing more energy the higher it already is.
- A tougher enemy variant (darker red, more HP and some real defense, not
  just a bigger HP number) -- one spawns every 3rd enemy across the game.
- `Battler` (`scenes/common/battler.gd`): a shared HP/attack/defense
  component for minigame-side combat, alongside (not replacing) `Health`,
  the overworld's own hit-point node -- reused by the planned card battler
  and Clash-Royale-like minigames.
- Added `GridSkin.facing_from_delta()`, a shared helper turning an
  on-screen movement vector into a compass direction correctly in both
  Isometric and Top-Down -- any future minigame unit walking a GridSkin
  board can reuse it.
- Losing all lives is a real loss (Reintentar); surviving every wave wins.

### Fixed
- Arcade machines: Interact used to target whichever nearby machine
  (`Player._nearby_npcs`) entered proximity range most recently, which could
  land on the wrong machine when two sit close enough for their
  `PlacedObject.INTERACT_RADIUS` areas to overlap (see `ArcadeMachines.LAYOUT`).
  Now picks whichever one is actually closest to the player.
- Match-3 in Isometric: `ArcadeMatch3Board`'s click hit-testing tested each
  cell's flat ground footprint instead of its lifted visible top face, so a
  click on what looked like a cube's top could select the block
  behind/below it. Now tests against `GridSkin.block_top_polygon()`, the
  same polygon the selection outline already used.
- Tower Defense in Isometric: clicking a cell required clicking slightly
  above the square you actually wanted, because the click hit-test copied
  Match-3's own "lifted cube top face" polygon (right there, since that
  board really does draw lifted cubes) even though this board's cells are
  flat. Switched to testing against the flat cell polygon instead.

## [1.3.1] - 2026-09-23

The Arcade room: a new area west of the hub with a Coliseo side-room,
generic minigame infrastructure, and the first two real minigames.

### Added

**Arcade room & Coliseo**
- A new west room (mirrors the shop's east room) holds the arcade's 6
  machine cabinets, one per planned minigame -- `ArcadeMachines` lays them
  out 3 a side flanking the walkway to the Coliseo door.
- Coliseo: a separate wave-survival combat room (its own scene per world
  flavor), reached via a `TeleportDoor` from the arcade room's back wall.
  `Teleport` (new autoload) round-trips the player through `SaveStore`'s
  existing snapshot/restore path, so gold/inventory/clock are always live
  and the hub's own state comes back untouched. `ColiseoSpawner` reuses the
  existing HOSTILE NPC type and drop tables for waves.
- Project-wide: every HOSTILE NPC's contact damage now gates on a tighter
  `ATTACK_RANGE` (with an Attack animation) instead of the wider interact
  proximity radius; Coliseo mobs additionally chase the player on sight
  within `sight_range`.

**Minigame infrastructure**
- `PlacedObject` gained an interact hook (`Item.unbreakable`/`minigame_id`,
  a proximity area, a `fixture` flag so world-spawned machines aren't
  double-saved) and Player/IsoPlayerMover's "nearest interactable"
  targeting now works for machines, not just NPCs.
- `MinigameLauncher`: a fullscreen (not windowed) pause-the-world screen
  every minigame opens into, dispatching on `minigame_id`. `GridSkin` draws
  any minigame board's cells as diamonds (Isometric) or squares (Top-Down)
  with real pseudo-3D depth (`draw_block`) -- a cube standing on its cell
  in Isometric, a beveled block in Top-Down -- matching the world that
  launched it.
- `ArcadeTrack`: a reusable "ordered route of layers" system (a loop
  clockwise/counterclockwise around a board's border, or a there-and-back
  along 2 opposite edges) -- built for the shooter but deliberately generic
  for reuse by the planned tower-defense minigame's enemy path.

**Minigame 1: Color Shooter** (`shooter`)
- A "Tracks"-style game: pick a route type, then deploy a limited queue of
  colored shooters (built straight from the board's own tiles, so it can
  never lack a needed color) that walk that route on their own, each
  popping only the OUTERMOST standing tile of its own color per layer it
  passes -- a wrong-colored tile blocks anything behind it. Clear the board
  to win; run the queue dry first and it's a real loss (Reintentar).

**Minigame 2: Match-3** (`match3`)
- Classic swap-adjacent-tiles match-3 on an 8x8 board, generated so nothing
  starts pre-matched. The swap and the fall/refill cascade after a match
  are fully animated (tiles genuinely slide; new ones fall in from off the
  top of the board) via Tweens driving a shared per-cell draw offset -- no
  per-tile nodes needed. Reach a target score within a move budget to win.

### Fixed
- `stone` had no placeable counterpart unlike `wood` -- added `stone_block`.

### Known issues
- Arcade machines' interact hitboxes overlap enough that Interact can
  target the wrong adjacent machine (see TODOs.txt's Phase 4.1).
- Match-3's click hit-testing in Isometric still uses each tile's flat
  ground footprint, not its lifted visible top face, so a click can
  register on the wrong (behind/below) tile.
- Carried over: hitboxes in the devtools overlay still look off in places;
  NPC positions aren't saved; clothes don't change the sprite; only tools
  break placed objects; shop stock is one shared list.

## [1.3.0] - 2026-09-23

The shop menu, plus a cross-world character-alignment bug it surfaced.

### Added

**Shop**
- Shop menu (`ShopScreen`, fully rebuilt): a Comprar/Vender toggle over a
  scrollable stock list (icon, name, coin + price, action button) sourced
  from every `ItemDb` item with `price > 0`, and a column of category-filter
  tabs (`ShopCategoryTab`) sticking out of the panel's left edge --
  Minecraft-creative-inventory style, using each category's first stock item
  as its own swatch/icon (no text; the category name is the tooltip). Buying
  spends `Gold` and calls `Inventory.add()`; selling reverses that at half
  price (rounded down, min 1), removed from whichever slot holds the item.
  Feedback text (can't-afford / inventory-full / bought / sold) under the
  list for 2s.
- `Item.price` (Shop export group): 12 of the 13 placeholder items are now
  priced (1-55 Gold); `rusty_key` stays at 0 -- not sold, keyed for later.

### Fixed
- Isometric character sprites (the player and every NPC/mob) floated about a
  half-frame away from their true grid position: floor/wall tiles anchor
  their local origin to the diamond's *centre* (the `texture_origin` trick
  in `iso_tileset.tres`), but an `AnimatedSprite2D` centres on its own
  position by default -- so a character's visual feet sat well below where
  collision (unaffected, still centred on the node's origin) had already
  stopped them. Read as "there's still a whole tile of floor in front of
  me" right up against a corner. Fixed in `CharacterSprite._ready()` by
  anchoring the sprite's feet to the node's origin when `is_isometric`.
- The same category of bug in Top-Down, different cause: the sprite draws
  at 2x the 32px cell size, so centred (the default) it overhung 16px past
  where the cell-sized collision box actually stops movement -- most
  visible walking into a placed block, where it looked like you could step
  through the block's top half before getting stuck. Same feet-anchor fix,
  Top-Down's own math (`TOPDOWN_CELL_SIZE`).
- Top-Down's world root never had `y_sort_enabled` (Isometric's always did):
  a placed object drew in front of the player regardless of position, so
  standing right below one hid the player's head behind it instead of in
  front. Enabled on `topdown_world.tscn`'s root -- the feet-anchor fix above
  is what makes each actor's sort position (its origin) actually match
  where it visually stands.

### Known issues
- Shop stock is one shared list (every priced item), not per-vendor -- a
  second vendor would need its own stock array on `ShopScreen`.
- Carried over from 1.2.0: hitboxes in the devtools overlay still look off
  in places; NPC positions aren't saved; clothes don't change the sprite;
  only tools break placed objects.

## [1.2.0] - 2026-09-18

The first big milestone after 1.1.x: an export pipeline, and the whole
gameplay layer -- combat, inventory, saving, rooms, items, NPC schedules --
on top of the menus and movement that were already there. (By the "+0.1 per
system" rule this stretch of work would have reached 1.13; it is released and
named 1.2.0.) Written as the final state, not as every step that led to it.

### Added

**Build & editions**
- Export system: `export.bat` (`release` default, `dev`, `all`) refreshes the
  project import, exports through `export_presets.cfg`, then runs
  `tools/check_export.py` to confirm no `tests/`/`tools/` leaked into Release
  (`--expect-dev` is a positive control for Dev builds). Output lands in the
  git-ignored `build/` folder.
- Two editions from one codebase -- Dev / Release -- via feature tags and the
  `Build` class (`autoload/build.gd`). Release excludes `tests/*` and `tools/*`
  and disables the devtools; the editor is always Dev (`-- --edition=release`
  to preview Release). No Demo edition here.

**Player, combat & movement**
- Sprint: hold Left Shift (rebindable `sprint`, "Correr") or double-tap a
  movement key (latched until every movement key is released) for 1.6x speed and
  the `Run` sheet. Shared `SprintDetector` for both worlds' movers.
- Health system: reusable `Health` component, player HP (100) with a top-right
  bar and a defeat overlay (Reintentar / Salir al menu), hostile NPC HP (100)
  with a floating bar once damaged, red hit-flash, hostile death (fade out).
  Hostiles hit by contact (10 dmg / 1.2s while the player is in their
  ProximityArea).
- Attack is a directional arc (72px, +-60 degrees around the facing direction),
  25 damage per swing, one swing per Attack animation. Interact still uses the
  NPC's ProximityArea. While the Attack animation plays, movement drops to 10%.
- Movement 25% slower (player 165 px/s); NPC pace derives from `Player.SPEED`,
  so patrols always match the player's walk.
- Language toggle re-translates already-open screens in place (`Loc.bind()` +
  `Loc.retranslate_tree()`).

**Rooms & worlds**
- Both worlds build from one shared `RoomLayout`: a 10x10 main room, a loot room
  to the north and an empty room to the east (reserved for the shop), joined by
  doorways. Both expose a world grid API (`grid_cell_at`, `grid_cell_center`,
  `grid_cell_polygon`, `grid_cell_is_floor`, `grid_is_isometric`, `room_cell`,
  `set_cell_blocked`).
- The worlds differ on purpose. **Top-Down** is Stardew-style: 32px cells, walls
  that are a one-cell roof strip over a three-cell face on the north side and two
  cells thick on the sides and south, a checkered floor, drawn by `TopdownRooms`.
  **Isometric** keeps simple one-cell walls, one cell wide and two cube-heights
  tall (64x96 tile), with the rooms one wall apart.
- Camera zoom controls: "-" / "+" buttons bottom-right (0.4x-2.0x), part of
  WorldChrome so both worlds have them (ported from another project).
- Grid labels: `0 0` is the origin, columns run `A, B, C...` one way and
  `-A, -B...` the other, rows are signed numbers (`A5`, `-A-1`, `0 3`);
  `GridRef.ref_to_cell` reads them back.

**Inventory & items**
- `Item` resource, `ItemDb` registry and the `Inventory` autoload: 42 slots
  (6x7), stacking with overflow, move/merge/swap, slot UI with placeholder art,
  tooltips, drag-and-drop and right-click use. The Inventario tab has 8
  equipment slots (four either side of a rotating character preview).
- The first 12 slots are the hotbar (`HotbarHud`), keys `hotbar_1..12` on the
  number row by physical position (1-9, 0, then the next two keys), all
  rebindable. Pressing a key or clicking a slot SELECTS it (thick white border);
  the item is then used with interact / attack.
- Item categories (`Item.Category`): **Tool** (damage bonus, can break placed
  objects), **Consumable** (interact uses one), **Clothes** (8 equipment slots,
  `defense` reduces damage, never below 1), **Placeable** (interact places it on
  the grid cell under the mouse, with a green/red ghost preview), **Untagged**
  (does nothing). 13 placeholder items.
- `PlacedObject`: solid, one cell wide (a flat tile in Top-Down, a one-cell-tall
  cube in Isometric), saved by item + cell, taken back by a breaking tool.
- World pickups (`ItemPickup`), a shared loot table (`NorthRoomLoot`), dropping
  items (Q one, Ctrl+Q a stack, or drag out of the inventory window) and mob drop
  tables on hostile NPCs (two mobs patrol the loot room).
- Gold: `Gold` autoload (add / spend / can_afford), a top-right HUD, saved.
  Adapted from another project's single-number counter.

**Saving**
- `SaveStore`, 3 slots (JSON in `user://saves/`), "Guardar partida" / "Cargar
  partida" in Pausa and the Main Menu (`SaveSlotsScreen`). Saves the world,
  clock, player position + health, inventory, active hotbar slot, equipment,
  placed objects, gold, collected pickups, dropped items and hostile NPC state.
  Saving is refused while defeated; corrupt slot files read as empty. Save
  format version 2 (positions are in the 32px Top-Down scale).

**NPCs**
- NPC schedules (`NpcSchedule`, `WorldNpcs`): a day plan of [hour, action] on the
  game clock -- walk to a room spot, or follow the player. Spots are written in
  room terms ("east room, 1 across, 2 up") so one plan works in both worlds; an
  NPC starts where its plan says it should be right now.
  - **Orange** shuttles between the shop (east room) and the main room.
  - **Yellow** stands at its home spot, follows the player 9:00-10:00 (re-planning
    its path every step), then walks home.
  - **Vendor** (`NPCType.VENDOR`) stands still in the shop; talking to it opens a
    placeholder shop window (`ShopScreen`).
- Pathfinding around obstacles: every NPC shares one navigation grid over all the
  rooms; placed objects block their cell and free it when broken. Blocked targets
  are approached as far as possible, and NPCs re-plan when the way gets blocked.
  A cell an NPC stands on (or is stepping onto) can't be built on.

**Devtools** (Dev edition)
- Devtools tab in the pause menu (F1): checkboxes for grid, hitboxes and clock
  controls (one line each in `DevTools.FLAGS`), plus "give test items", "clear
  inventory" and "give 100 gold" buttons.
- Hitbox overlay: collision shapes, tile and polygon colliders color-coded, plus
  fading flashes for the Attack arc and hostile contact hits.
- The grid overlay follows each world's own cell shape (diamonds in Isometric).

**Tests** (`tests/`): items, rooms, drops, save, inventory, npc, combat,
devtools, movement and language (headless), plus the two smoke tests (windowed).

### Changed
- Devtools key moved from Q to F1 (Q is "Soltar item"; both rebindable).
- Pause menu frame hugs the Inventario tab; the Keybinds panel splits at 13 rows.

### Fixed
- Isometric actors north of y = 0 (much of the loot room) were drawn under the
  floor: the y-sorted root put the floor layer in with the actors. The floor
  layer now has `z_index` -1.
- Isometric walls hung down from their cell instead of standing on it; the wall
  tile's base diamond is now the grid cell.
- The devtools grid in Isometric was the square top-down grid.

### Known issues
- Hitboxes in the devtools overlay look off in places (on the TODO list).
- NPC positions aren't saved (they re-appear where their plan puts them); the
  shop window is a placeholder; clothes don't change the sprite; only tools break
  placed objects.
- `inventory_test` / `items_test` log a harmless engine `set_drag_preview` error
  (they call the drag entry point without a real mouse drag).

## [1.1.2] - 2026-09-17

### Added
- Language system (placeholder, ES/EN) — `scenes/screens/loc.gd` (`Loc`), a
  hand-rolled `Loc.t(text)` dictionary lookup for static menu/screen chrome
  (Spanish is the source language), plus `OptionsStore.language`/
  `set_language()` for persistence and driving `TranslationServer.set_locale()`
  (so Dialogic dialogue can piggyback on the same toggle once it has real
  translation catalogs). `UiKit.label()`/`body_text()`/`button()`/
  `tab_button()` call `Loc.t()` internally, so most screens translate for
  free; ES/EN toggle lives in the Options screen (shared with Pausa's
  Opciones tab)

### Known issues
- Language toggle isn't fully real-time: some already-open screens/controls
  don't re-translate immediately when switched, and need navigating to
  another menu and back (or reopening Pausa) to show the new language
- Keybinds panel: the movement rows (Mover Arriba/Abajo/Izquierda/Derecha)
  specifically don't pick up a language switch even where other rows do —
  not yet investigated

## [1.1.1] - 2026-09-16

### Added
- Menu text now uses one uniform size (`UiKit.TEXT_SIZE`) across Pausa/
  Inventario/Keybinds/Opciones, Main Menu, Options, and Choose World Type's
  panel titles, matching what the Keybinds tab already rendered at
- Pausa (Escape) is now its own rebindable Keybinds entry (`toggle_pause`)
  instead of the engine's built-in `ui_cancel`; Attack/Interact are also
  rebindable now (mouse)
- Keybinds tab: two aligned columns (`GridContainer`), uniform binding-box
  width, Save/Reset to Default moved to a fixed bottom-right footer
- NPC hitbox/interact-target system (an `interact()`/`_talking` pattern) — each NPC's `ProximityArea` now also
  gates Attack/Interact clicks (`NPC.player_range_changed` -> `Player`/
  `IsoPlayerMover.set_nearby_npc()`)
- Two NPC types (`npc_type`): `INTERACTABLE` (orange) opens Dialogic on a
  placeholder timeline/character and locks player movement until the
  conversation ends; `HOSTILE` (red) never opens dialogue and stubs a
  `take_hit()` for a future health system. One of each now in both worlds
- Placeholder Dialogic content (`dialogic/characters/npc_placeholder.dch`,
  `dialogic/timelines/npc_intro_placeholder.dtl`) — no portrait art yet,
  deliberately, since there's no licensed asset for it
- `TODOs.txt` — living backlog (menu polish, health system, NPC/player
  speed, sprint, etc.)

### Fixed
- `Player` (Top-Down) was never actually added to the `"player"` group, so
  every `is_in_group("player")` check against it silently failed — the
  NPC's proximity squash-tween reaction had never actually fired in
  production
- Rebinding a key to Escape while capturing in Keybinds also closed the
  whole Pausa/Inventario menu AND left the capture stuck active, so the
  next keypress anywhere got silently bound to whatever was mid-capture

### Known issues
- Dialogic's dialogue *text* doesn't render in this project yet (name
  label shows, body stays empty) — reproduces even with a bare
  narrator-only timeline, unrelated to any of our own content; needs an
  in-editor look, see SYSTEMS.md's Dialogic entry

## [1.1.0] - 2026-09-12

### Added
- Shared tabbed Pausa/Inventario/Keybinds/Opciones menu
  (`scenes/screens/tab_strip.gd`/`pause_menu.gd`) — ESC opens on Pausa, E
  opens on Inventario, every tab reachable from either entry point. Opening
  it is a real pause (`get_tree().paused = true`); the Keybinds panel now
  lives as a tab instead of its own E-toggled overlay
- Character rotate preview in the Inventario tab — plays the `Rotate` sheet
  with ◀/⏸/▶ controls: flips spin direction while playing, steps one frame
  at a time while paused
- Options persistence (`autoload/options_store.gd`) — volume/fullscreen
  saved to `user://options.cfg`, applied automatically at boot
- Main Menu hover feedback (`UiKit.add_hover_scale()`) — subtle scale-up +
  glow on any button
- Click-to-attack (left click) / click-to-interact (right click) — plays the
  `Attack`/`Interact` sheets for one timed playthrough, facing the
  character's current direction, in both worlds

### Fixed
- Both worlds' decorative `Background/Void` `ColorRect` defaulted to
  `mouse_filter = STOP` and silently swallowed every click in the game,
  game-wide, since it was first added — surfaced while wiring up
  click-to-attack
- `PauseMenu`'s backdrop/panel weren't actually blocking/allowing input in
  sync with the menu's own visibility toggle
- Inventario's character preview showing `Idle` instead of `Rotate` — it was
  configured before its subtree entered the scene tree, so the animation
  switch silently no-op'd before `_ready()`'s own default overwrote it

## [1.0.0] - 2026-09-12

The first versioned snapshot — everything built so far. See
[SYSTEMS.md](SYSTEMS.md) for the living, detailed catalog of what exists and
where; this file is the historical record of how it got there.

### Added
- Launch screen, Main menu, and the overlay screen system
  (`ScreenBase`/`UiKit`) any secondary screen builds on
- Choose World Type screen (Top-Down / Isometric picker) and Options screen
  (volume, fullscreen)
- Shared free-roam Player controller with corner-assist movement
- Top-Down world: flat-color 10x10 walled room
- Isometric world: a 10x10 walled room built procedurally on an isometric
  `TileSet`, with WASD projected onto the room's own screen-diagonal axes
  (still free/continuous, vector-summed, like Top-Down)
- Generic grid-stepped NPC (`GridActor` + `AStarGrid2D` pathfinding) in both
  worlds — NPCs are grid-only, always; only the player free-roams
- World chrome bundle: day/night ambient lighting + vignette (`GameClock`),
  a Q-toggled devtools grid overlay, an E-toggled rebindable keybinds panel
- Directional character sprites (`CharacterSprite`/`DirectionalFacing`)
  built on the Character Templates Pack, with tint and a documented sheet
  convention (`assets/characters/CHARACTER_SPRITES.md`), displayed at 2x
- Windowed screenshot/smoke-test harness, plus a GIF recorder dev tool for
  bugs a static screenshot can't catch
- Pixelify Sans typography; Dialogic addon installed ahead of need
- Published publicly as "The Library" under a custom no-resale license

### Fixed
- GDScript static-type-inference errors on `InputEvent` property access
- A signal connected via inline lambda to a persistent autoload leaking
  across scene reloads (crashed on the 2nd+ world visited)
- The movement hint label rendering behind the room instead of in front
- NPC losing its 2x display scale whenever its player-proximity reaction
  fired (a tween settling to a hardcoded `Vector2.ONE` instead of the
  actual display scale)
