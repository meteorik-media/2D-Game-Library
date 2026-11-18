class_name PauseMenu
extends CanvasLayer
## Shared tabbed menu (Pausa/Inventario/Keybinds/Opciones), Minecraft-
## creative-menu/Stardew style: ESC (toggle_pause, rebindable) opens it on
## the Pausa tab, E (toggle_stats) opens it on the Inventario tab, and every
## tab is then reachable from either entry point via TabStrip. toggle_pause
## is its own rebindable action rather than the engine's built-in ui_cancel,
## so it shows up in the Keybinds tab alongside every other binding. Opening
## it is a REAL pause (get_tree().paused = true) —
## everything under WorldChrome with default process_mode freezes for free
## (GameClock included), since this node is the only thing here that needs
## PROCESS_MODE_ALWAYS to stay responsive.
##
## Dev edition only (see Build): Q (toggle_devtools) opens it on a Devtools
## tab -- a checkbox per DevTools.FLAGS entry (grid, hitboxes, clock controls,
## ...). Release builds have neither the tab nor the key.
##
## Lives resident inside world_chrome.tscn (toggled via `visible`) rather
## than being spawned/freed like ScreenBase screens, so KeybindsPanel's
## Keybinds-autoload signal connections and this node's own process mode
## don't need to be re-established on every open.

const MAIN_MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const PREVIEW_IDENTIFIER := "Template"
const PREVIEW_SCALE := 2.8  # on top of CharacterSprite.DISPLAY_SCALE
const PLAYER_NAME_PLACEHOLDER := "Jugador"

## Panel's own content margin on every side (see _apply_theme_chrome()) --
## named rather than a literal 30.0 repeated at that call site AND in
## _fit_chrome_to_tabs()'s Panel-width math below.
const PANEL_CONTENT_MARGIN := 30.0

## Inventario tab geometry, in units of InventorySlot.SLOT_SIZE (64px) + gap:
## the right side is 5 slots wide -- equipment column, a 3-wide preview,
## equipment column -- and the preview block (frame + spin controls) is 4
## slots tall, matching the 4 equipment slots either side of it.
const INVENTORY_GAP := 10
const EQUIPMENT_SLOTS_PER_SIDE := 4
const PREVIEW_WIDTH := 3.0 * 64.0 + 2.0 * INVENTORY_GAP
const SIDE_WIDTH := 2.0 * 64.0 + PREVIEW_WIDTH + 2.0 * INVENTORY_GAP
const PREVIEW_CONTROLS_HEIGHT := 36.0
const PREVIEW_MIN_FRAME_HEIGHT := 120.0
const PREVIEW_TINT := Color(0.498, 0.839, 1, 1)  # matches Player's tint

## The Minimapa tab draws the map bigger than the pedestal screen's own
## MinimapView.TILE_PX -- this panel has room to spare (~30 tiles tall fits).
const MINIMAP_TAB_TILE_PX := 13.0

const TABS: Array = [
	[&"pausa", "Pausa"],
	[&"inventario", "Inventario"],
	[&"social", "Social"],
	[&"minimapa", "Minimapa"],
	[&"keybinds", "Keybinds"],
	[&"opciones", "Opciones"],
]

## Base gap between the Inventory grid and the side column, BEFORE
## _fit_inventario_row_to_tabs() (see _ready()) grows it to keep Inventario's
## own minimum width matching whatever TabStrip needs -- see that method's
## own doc comment for why this has to be dynamic rather than a fixed number.
const INVENTARIO_ROW_BASE_SEPARATION := 24

## Known Favor character_ids to list in the Social tab -- cheap to extend as
## more Dialogic characters exist (see Favor.add_favor(), called from
## dialogic/timelines/*.dtl via `do Favor.add_favor(...)`); a character never
## touched just shows level 1 / 0 points, so listing one early is harmless.
const FAVOR_CHARACTER_IDS: Array[String] = ["Passerby", "Wanderer"]
const SOCIAL_ROW_WIDTH := 520.0

@onready var backdrop: ColorRect = $Backdrop
@onready var panel: PanelContainer = $Panel
@onready var content_area: Control = $Panel/Body/ContentArea
@onready var tab_strip: TabStrip = $TabStrip
@onready var pausa_tab: VBoxContainer = $Panel/Body/ContentArea/PausaTab
@onready var inventario_tab: Control = $Panel/Body/ContentArea/InventarioTab
@onready var social_tab: VBoxContainer = $Panel/Body/ContentArea/SocialTab
@onready var keybinds_tab: Control = $Panel/Body/ContentArea/KeybindsPanel
@onready var opciones_tab: VBoxContainer = $Panel/Body/ContentArea/OpcionesTab

var _inventario_row: HBoxContainer
var _inventory_panel: InventoryPanel
var _social_buttons: Dictionary = {}  # character_id -> Button (see _build_social_tab())
var _social_hearts: Dictionary = {}  # character_id -> HeartsRow
var _social_names: Dictionary = {}  # character_id -> Label
## The Info/Gustos/Horario panel inside the open CharacterScreen (see
## _show_character_panel()), or null/freed when none is open.
var _character_panel: CharacterInfoPanel

var devtools_tab: VBoxContainer
## The Devtools tab's scrolling list of controls (inside devtools_tab).
var devtools_list: VBoxContainer
## Built in code (not in pause_menu.tscn like the other tabs) -- see
## _build_minimapa_tab_node()/_refresh_minimapa_tab().
var minimapa_tab: VBoxContainer
var _tabs_by_id: Dictionary
var _player_name_box: Control
var _preview_frame: PanelContainer
var _preview_sprite: CharacterSprite
var _preview_play_pause_button: Button
var _preview_playing := true
var _preview_direction := 1  # 1 forward, -1 backward


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Explicit, not the default 1 every other world HUD CanvasLayer (GoldUI/
	# ClockUI/HotbarHud/HealthHud) also sits at: two CanvasLayers on the SAME
	# layer number draw in whichever order they were ADDED TO THE TREE, not
	# tree position -- HealthHud is built later, by PlayerCombat.setup(), so
	# it kept drawing OVER this menu's dim backdrop even once both were
	# nominally "layer 1". An explicit higher layer here removes that
	# ordering guesswork instead of relying on which HUD happens to attach
	# first. Comfortably below SaveSlotsScreen/ShopScreen/etc's own explicit
	# layers (20/40/45, see their own screens) since those must draw ABOVE an
	# already-open Pausa tab.
	layer = 10
	visible = false
	_set_blocking_input(false)

	_inventory_panel = InventoryPanel.new()
	add_child(_inventory_panel)
	backdrop.gui_input.connect(_on_backdrop_gui_input)

	_build_minimapa_tab_node()
	_tabs_by_id = {
		&"pausa": pausa_tab,
		&"inventario": inventario_tab,
		&"social": social_tab,
		&"minimapa": minimapa_tab,
		&"keybinds": keybinds_tab,
		&"opciones": opciones_tab,
	}

	var tabs := TABS.duplicate()
	if Build.is_dev():
		_build_devtools_tab()
		_tabs_by_id[&"devtools"] = devtools_tab
		tabs.append([&"devtools", "Devtools"])

	tab_strip.setup(tabs)
	tab_strip.tab_selected.connect(_on_tab_selected)

	_build_pausa_tab()
	_build_inventario_tab()
	_build_social_tab()
	_build_opciones_tab()

	_apply_theme_chrome()
	OptionsStore.language_changed.connect(_on_language_changed)
	OptionsStore.theme_changed.connect(_on_theme_changed)
	# Deferred: needs both the Inventario row AND every tab button to already
	# exist with a settled minimum size, which is only true once this frame's
	# node-tree construction above has actually finished.
	call_deferred("_fit_chrome_to_tabs")
	call_deferred("_fit_inventario_row_to_tabs")
	call_deferred("_position_tab_strip_above_panel")


func _unhandled_input(event: InputEvent) -> void:
	# While KeybindsPanel is capturing a new binding, every key/click
	# (Escape included) belongs to that capture -- Keybinds._unhandled_input
	# owns it and calls set_input_as_handled() itself. Without this guard,
	# ESC during a capture both cancelled the capture AND closed this whole
	# menu (since this handler ran too), which also left _capturing_action
	# stuck set on the Keybinds autoload once the menu was gone -- so
	# whatever key you pressed next, anywhere, got silently bound instead.
	if Keybinds.is_capturing():
		return
	if event.is_action_pressed("toggle_pause"):
		_toggle(&"pausa")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_stats"):
		_toggle(&"inventario")
		get_viewport().set_input_as_handled()
	elif Build.is_dev() and event.is_action_pressed("toggle_devtools"):
		_toggle(&"devtools")
		get_viewport().set_input_as_handled()


func open(default_tab: StringName) -> void:
	visible = true
	_set_blocking_input(true)
	get_tree().paused = true
	tab_strip.select(default_tab)


func close() -> void:
	_inventory_panel.return_cursor_to_inventory()
	visible = false
	_set_blocking_input(false)
	get_tree().paused = false


## Clicking outside the whole window (the dimmed backdrop, same swallow-
## clicks-behind-it role as CraftingScreen's own `dim` rect) throws away
## whatever the Inventario tab's cursor is holding -- see InventoryPanel.
func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_inventory_panel.drop_cursor_to_world()


## CanvasLayer.visible hides this whole menu's RENDERING correctly, but
## Godot's mouse/GUI hit-testing does not consistently respect an ancestor
## CanvasLayer's visibility for its child Controls -- Backdrop/Panel stayed
## individually "visible" and kept swallowing every click in the game (via
## their own mouse_filter) even while the menu was invisible and closed.
## Toggling mouse_filter explicitly alongside `visible` is what actually
## stops/allows input, independent of the rendering visibility.
func _set_blocking_input(blocking: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE
	backdrop.mouse_filter = filter
	panel.mouse_filter = filter
	# TabStrip now lives OUTSIDE Panel, as a sibling sitting directly above it
	# (see pause_menu.tscn + _position_tab_strip_above_panel()) rather than
	# nested inside Panel/Body -- so it's no longer covered by toggling
	# panel.mouse_filter above, and its own Button children would otherwise
	# keep catching clicks in that screen strip even while this whole menu
	# is "closed" (same CanvasLayer.visible-doesn't-gate-input gotcha as
	# Backdrop/Panel themselves, see this method's own class doc comment).
	tab_strip.visible = blocking


func _toggle(default_tab: StringName) -> void:
	if visible:
		close()
	else:
		open(default_tab)


func _on_tab_selected(id: StringName) -> void:
	if _inventory_panel != null and id != &"inventario":
		_inventory_panel.return_cursor_to_inventory()
	for tab_id in _tabs_by_id:
		_tabs_by_id[tab_id].visible = (tab_id == id)
	if id == &"minimapa":
		_refresh_minimapa_tab()


## This whole menu lives resident (built once in _ready(), toggled via
## `visible`), so a language switch made on its own Opciones tab needs to
## explicitly re-translate already-built text -- freshly-instantiated
## ScreenBase screens don't need this, they just pick up the current
## language next time they're built. Inventario has no translatable strings
## (its preview controls are ◀/⏸/▶ symbols) so it's left alone; Keybinds
## refreshes itself (see keybinds_panel.gd's own OptionsStore.language_changed
## listener).
func _on_language_changed(_language: String) -> void:
	tab_strip.refresh_labels()
	for child in pausa_tab.get_children():
		child.queue_free()
	_build_pausa_tab()
	for child in opciones_tab.get_children():
		child.queue_free()
	_build_opciones_tab()
	if minimapa_tab.visible:
		_refresh_minimapa_tab()


## This menu's own Panel/Backdrop styling is baked into pause_menu.tscn (a
## StyleBoxFlat sub-resource + a literal ColorRect color) rather than built
## through UiKit at runtime like every other screen's chrome, so a theme
## change needs one explicit fixup here -- everything else in this resident
## tree (every Button, every UiKit.label()-built Label) is already handled
## generically by OptionsStore.set_theme()'s own UiKit.retheme_tree() call.
func _apply_theme_chrome() -> void:
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(PANEL_CONTENT_MARGIN))
	# UiKit.BG is the same flat near-black in all 3 themes (screens' own solid
	# backdrop, see ScreenBase.build_panel(), wants that -- a neutral void
	# behind a panel shouldn't compete with it). This dim sits OVER the game
	# world instead, so it darkens PANEL_BG (which does differ per theme) so
	# the pause tint at least reads as "this theme's dark", not a fixed gray/
	# black regardless of which of the 3 is active.
	backdrop.color = Color(UiKit.PANEL_BG.darkened(0.85), backdrop.color.a)
	if _preview_frame != null:
		_style_preview_frame()
	if _player_name_box != null:
		_player_name_box.add_theme_stylebox_override("panel", InventorySlot.box_style())


func _style_preview_frame() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.PANEL_BG
	sb.set_border_width_all(2)
	sb.border_color = UiKit.LOCKED
	_preview_frame.add_theme_stylebox_override("panel", sb)


func _on_theme_changed(_theme: String) -> void:
	_apply_theme_chrome()
	# UiKit.PANEL_BORDER_WIDTH is theme-driven (Retro's is thicker than the
	# other themes') -- re-sink TabStrip by the NEW amount, or a theme switch
	# while this menu is already open leaves it sunk by the old theme's width
	# and reopens the seam _position_tab_strip_above_panel() exists to avoid.
	_position_tab_strip_above_panel()
	# The map's own floor/marker colors and its frame come from the live theme
	# at build time, so a visible Minimapa tab rebuilds to pick up the new one.
	if minimapa_tab.visible:
		_refresh_minimapa_tab()


func _build_pausa_tab() -> void:
	var resume := UiKit.button("Reanudar")
	resume.pressed.connect(close)
	pausa_tab.add_child(resume)

	var save := UiKit.button("Guardar partida")
	save.pressed.connect(func() -> void: SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.SAVE))
	pausa_tab.add_child(save)

	var load_game := UiKit.button("Cargar partida")
	load_game.pressed.connect(func() -> void: SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.LOAD))
	pausa_tab.add_child(load_game)

	var quit := UiKit.button("Salir al menú")
	quit.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	)
	pausa_tab.add_child(quit)


## Left: the Inventory slot grid (6x7, see scenes/inventory/). Right, 5 slots
## wide and 7 rows tall to line up with it:
##   rows 1-4  equipment column | character preview (3 wide) | equipment column
##   row 5     player name
##   rows 6-7  a button opening the player's own Info/Gustos panel (see
##             CharacterInfoPanel/_show_character_panel()) -- the Social
##             tab's per-NPC panel, reused here for the player.
## The preview plays the Rotate sheet (see CHARACTER_SPRITES.md -- Rotate
## exists exactly for this) with manual spin controls. The two 4-slot columns
## are the equipment slots (EquipmentSlot): armor on the left, jewelry and
## accessories on the right, in Inventory.EQUIPMENT_SLOTS order.
func _build_inventario_tab() -> void:
	_inventario_row = HBoxContainer.new()
	_inventario_row.add_theme_constant_override("separation", INVENTARIO_ROW_BASE_SEPARATION)
	_inventario_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventario_tab.add_child(_inventario_row)

	_inventario_row.add_child(_inventory_panel.build_grid())

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", INVENTORY_GAP)
	_inventario_row.add_child(side)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", INVENTORY_GAP)
	side.add_child(top)
	top.add_child(_build_equipment_column(0))
	_build_character_preview(top)
	top.add_child(_build_equipment_column(EQUIPMENT_SLOTS_PER_SIDE))

	_player_name_box = _build_box(SIDE_WIDTH, InventorySlot.SLOT_SIZE.y, PLAYER_NAME_PLACEHOLDER)
	side.add_child(_player_name_box)
	var player_info_button := UiKit.button("Ver info de jugador")
	player_info_button.custom_minimum_size = Vector2(SIDE_WIDTH, InventorySlot.SLOT_SIZE.y * 2.0 + INVENTORY_GAP)
	player_info_button.pressed.connect(_show_character_panel.bind(""))
	side.add_child(player_info_button)


## TabStrip's own minimum width grows by a fixed ~148px per tab (see
## UiKit.tab_button()'s fixed 140px + separation) regardless of label text/
## language, so it isn't itself a moving target -- but Panel's width (and
## Inventario's own content: grid + equipment + preview + side boxes, a fixed
## pixel layout) was originally hand-tuned to exactly match a 5-tab-wide
## panel. Adding the Social tab (or, later, a 7th "Skills"/"About" one --
## planned but not built yet) needs more room than that tuned width.
## Back when TabStrip was nested inside Panel/Body, a Control's minimum size
## being a hard floor Godot won't shrink below (even against explicit
## anchors/offsets) grew Panel automatically for free; now that TabStrip is a
## sibling positioned above Panel instead (see pause_menu.tscn +
## _position_tab_strip_above_panel()), that no longer happens on its own, so
## grow Panel explicitly here -- symmetrically, to stay centered -- then fit
## TabStrip within Panel's width, inset by _tab_strip_margin() on each side
## (see that method's own doc comment for why). _fit_inventario_row_to_tabs()
## then still grows Inventario's own grid-to-side-column gap to fill whatever
## width that leaves it, same as before (verified by tests/save_test.gd's own
## "no dead space" check, which this exact regression broke once already).
func _fit_chrome_to_tabs() -> void:
	var margin := _tab_strip_margin()
	var tab_width := tab_strip.get_combined_minimum_size().x
	# PANEL_CONTENT_MARGIN here, not margin -- this growth threshold has to
	# stay whatever it was (a plain "how much room around the tabs feels
	# right" guess, coincidentally also enough to fit Inventario's own hand-
	# tuned width, see this method's own doc comment above) since margin is
	# specifically sized to clear a rounded CORNER, a smaller and unrelated
	# number that would under-grow Panel here and reopen that dead-space
	# regression instead of this one.
	var required_panel_width := tab_width + PANEL_CONTENT_MARGIN * 2.0
	var panel_width := panel.offset_right - panel.offset_left
	if required_panel_width > panel_width:
		var extra := (required_panel_width - panel_width) / 2.0
		panel.offset_left -= extra
		panel.offset_right += extra
	tab_strip.offset_left = panel.offset_left + margin
	tab_strip.offset_right = panel.offset_right - margin


## How far TabStrip's own left/right edges sit inside Panel's, instead of
## exactly matching them: Panel's top corners are ROUNDED (UiKit.PANEL_RADIUS,
## up to 16px in Cozy) but TabStrip/its first+last tab have square corners at
## the strip's own edges (only each tab's TOP corners round, see UiKit.
## _tab_stylebox()) -- flush with Panel's edge, that square corner visibly
## juts out past where Panel's own edge has already curved inward, leaving a
## sliver of the dim backdrop showing through right where they're supposed to
## look seamless (most visible in Cozy, which has the biggest radius of the
## 3 themes -- but this must hold for the OTHER two, and any theme added
## later, without anyone having to remember to come back and bump a
## hand-picked pixel number here). Derived from the largest panel_radius
## across every theme in UiKit.THEMES, not just whichever one is live right
## now, plus a little breathing room.
func _tab_strip_margin() -> float:
	var max_radius := 0
	for t: Dictionary in UiKit.THEMES.values():
		max_radius = maxi(max_radius, int(t.get("panel_radius", 0)))
	return float(max_radius) + 8.0


func _fit_inventario_row_to_tabs() -> void:
	_inventario_row.add_theme_constant_override("separation", INVENTARIO_ROW_BASE_SEPARATION)
	var extra := tab_strip.get_combined_minimum_size().x - _inventario_row.get_combined_minimum_size().x
	if extra > 0.0:
		_inventario_row.add_theme_constant_override("separation", INVENTARIO_ROW_BASE_SEPARATION + int(ceil(extra)))


## Sits TabStrip directly above Panel (vertically) and sunk
## UiKit.PANEL_BORDER_WIDTH px into Panel's top edge -- TabStrip is the LAST
## node under this CanvasLayer (see pause_menu.tscn), so it draws over that
## overlap, and the active tab's own seamless (borderless) bottom edge (see
## UiKit.style_tab_button()) then hides Panel's top border under it instead of
## showing a seam, completing the "folder tab sticking out of the panel"
## look. Height comes from TabStrip's own measured minimum rather than a
## hardcoded number so it stays correct if button sizing ever changes.
func _position_tab_strip_above_panel() -> void:
	var height := tab_strip.get_combined_minimum_size().y
	tab_strip.offset_bottom = panel.offset_top + UiKit.PANEL_BORDER_WIDTH
	tab_strip.offset_top = tab_strip.offset_bottom - height


func _build_equipment_column(first_slot: int) -> Control:
	return _inventory_panel.build_equipment_column(first_slot, EQUIPMENT_SLOTS_PER_SIDE)


## A bordered box `width` x `height`, optionally with a centered label.
func _build_box(width: float, height: float, text: String = "") -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(width, height)
	box.add_theme_stylebox_override("panel", InventorySlot.box_style())
	if text != "":
		var label := UiKit.label(text)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_FILL
		box.add_child(label)
	return box


## Stardew-style: one button per known character_id (its name + current
## Favor level, refreshed live on Favor.favor_changed so a dialogue choice's
## Favor.add_favor() call -- see dialogic/timelines/npc_intro_placeholder.dtl
## -- is visible the moment it happens) -- click one to open its full-window
## CharacterScreen (see _show_character_panel()).
## The Favor section only (no skills system here; this tab is the
## relationship-with-NPCs tab).
## Same shape as the scene-defined tabs (a full-rect VBoxContainer under
## ContentArea, hidden until selected) -- just created here instead of in
## pause_menu.tscn since its content is rebuilt on every open anyway.
func _build_minimapa_tab_node() -> void:
	minimapa_tab = VBoxContainer.new()
	minimapa_tab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minimapa_tab.alignment = BoxContainer.ALIGNMENT_CENTER
	minimapa_tab.add_theme_constant_override("separation", 12)
	minimapa_tab.visible = false
	content_area.add_child(minimapa_tab)


## The Minimapa tab: the same map as the minimap pedestal's screen, but
## view-only (fast travel stays exclusive to the pedestal). Rebuilt on every
## open from whatever world the player is in right now -- this menu is
## resident across the world's own lifetime, so it can't cache one. Zones
## without the world grid API (the Coliseo) just say there's no map.
func _refresh_minimapa_tab() -> void:
	for child in minimapa_tab.get_children():
		minimapa_tab.remove_child(child)
		child.queue_free()

	var player := get_tree().get_first_node_in_group("player")
	var world: Node = player.get_parent() if player != null else null
	if world == null or not world.has_method("grid_cell_to_uv"):
		minimapa_tab.add_child(UiKit.body_text("No hay mapa en esta zona"))
		return

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", InventorySlot.box_style())
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	minimapa_tab.add_child(frame)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 2)
	frame.add_child(margin)
	var view := MinimapView.new()
	view.tile_px = MINIMAP_TAB_TILE_PX
	view.setup(world, not world.grid_is_isometric())
	margin.add_child(view)

	var toggle := UiKit.check_button("Mostrar NPCs")
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toggle.toggled.connect(func(pressed: bool) -> void: view.show_npcs = pressed)
	minimapa_tab.add_child(toggle)


func _build_social_tab() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	social_tab.add_child(list)

	for character_id in FAVOR_CHARACTER_IDS:
		var b := _build_social_row(character_id, true)
		list.add_child(b)
		_social_buttons[character_id] = b

	list.add_child(_build_social_row("", false))

	Favor.favor_changed.connect(_refresh_social_buttons)
	_refresh_social_buttons()


## One Social-list entry: the name on the left and (NPCs only) the Favor hearts
## on the right -- a whole-row Button (a secondary one, so the hearts in the theme's
## main color stay visible on its see-through fill) that opens that character's
## CharacterScreen.
func _build_social_row(character_id: String, with_hearts: bool) -> Button:
	var b := UiKit.button("", 22, true)
	b.custom_minimum_size = Vector2(SOCIAL_ROW_WIDTH, 56.0)
	b.pressed.connect(_show_character_panel.bind(character_id))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	b.add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var name_label := UiKit.label(character_id if character_id != "" else PLAYER_NAME_PLACEHOLDER, 22, UiKit.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	_social_names[character_id] = name_label

	if with_hearts:
		var hearts := HeartsRow.new(24.0)
		hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(hearts)
		_social_hearts[character_id] = hearts
	return b


func _refresh_social_buttons(_character_id: String = "", _new_level: int = 0) -> void:
	for character_id in FAVOR_CHARACTER_IDS:
		(_social_hearts[character_id] as HeartsRow).filled = Favor.get_level(character_id)
		(_social_names[character_id] as Label).text = character_id + (" ★" if NpcProfiles.is_fully_discovered(character_id) else "")


## Opens `character_id`'s (or, "", the player's) full-window CharacterScreen
## on top of this menu: switches to the Social tab first (a no-op if already
## there -- lets the Inventario tab's own "Ver info de jugador" button reuse
## this too), so the menu you come back to when closing it (Esc) is Social.
func _show_character_panel(character_id: String) -> void:
	tab_strip.select(&"social")
	_character_panel = CharacterScreen.open_screen(character_id).info_panel


## Frame (character preview) + ◀/⏯/▶ controls below it. Playing: ◀/▶ flip
## which way the Rotate loop spins. Paused: ◀/▶ instead step it one frame
## at a time, for manually posing it.
func _build_character_preview(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	# Attach to the (already live) tree BEFORE building children -- a
	# CharacterSprite's _ready() (which builds sprite_frames and defaults to
	# Idle) only fires once its whole ancestor chain is actually inside the
	# SceneTree. Building it off-tree first and calling play_animation()
	# before that attach is a no-op (sprite_frames is still null), and
	# _ready()'s own play_idle() then wins once it finally does attach --
	# which is exactly why this used to silently show Idle instead of Rotate.
	parent.add_child(box)

	_preview_frame = PanelContainer.new()
	var frame := _preview_frame
	# The frame takes whatever height the spin controls (their glyph height varies) leave,
	# so the whole block stays exactly as tall as the equipment columns beside it.
	frame.custom_minimum_size = Vector2(PREVIEW_WIDTH, PREVIEW_MIN_FRAME_HEIGHT)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_preview_frame()
	box.add_child(frame)

	_preview_sprite = CharacterSprite.new()
	_preview_sprite.identifier = PREVIEW_IDENTIFIER
	_preview_sprite.tint = PREVIEW_TINT
	frame.add_child(_preview_sprite)
	_preview_sprite.scale = Vector2.ONE * CharacterSprite.DISPLAY_SCALE * PREVIEW_SCALE
	_preview_sprite.play_animation("Rotate", "")
	_apply_preview_speed()

	# CharacterSprite is a Node2D, not a Control -- PanelContainer only
	# auto-lays-out Control children, so center it manually against the
	# frame's actual runtime size instead (not a hardcoded guess).
	frame.resized.connect(func() -> void: _preview_sprite.position = frame.size / 2.0)
	_preview_sprite.position = frame.custom_minimum_size / 2.0

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)

	var left_button := _small_button("◀")
	left_button.pressed.connect(_on_preview_left)
	controls.add_child(left_button)

	_preview_play_pause_button = _small_button("")
	_preview_play_pause_button.pressed.connect(_on_preview_play_pause)
	controls.add_child(_preview_play_pause_button)
	_update_preview_play_pause_label()

	var right_button := _small_button("▶")
	right_button.pressed.connect(_on_preview_right)
	controls.add_child(right_button)

	box.add_child(controls)


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, PREVIEW_CONTROLS_HEIGHT)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _on_preview_left() -> void:
	if _preview_playing:
		_preview_direction = -1
		_apply_preview_speed()
	else:
		_step_preview_frame(-1)


func _on_preview_right() -> void:
	if _preview_playing:
		_preview_direction = 1
		_apply_preview_speed()
	else:
		_step_preview_frame(1)


func _on_preview_play_pause() -> void:
	_preview_playing = not _preview_playing
	_apply_preview_speed()
	_update_preview_play_pause_label()


func _apply_preview_speed() -> void:
	_preview_sprite.speed_scale = float(_preview_direction) if _preview_playing else 0.0


func _step_preview_frame(step: int) -> void:
	var frame_count := _preview_sprite.sprite_frames.get_frame_count("Rotate")
	if frame_count <= 0:
		return
	_preview_sprite.frame = wrapi(_preview_sprite.frame + step, 0, frame_count)


func _update_preview_play_pause_label() -> void:
	_preview_play_pause_button.text = "⏸" if _preview_playing else "⏵"


## One checkbox per DevTools.FLAGS entry, applied live.
func _build_devtools_tab() -> void:
	devtools_tab = VBoxContainer.new()
	devtools_tab.visible = false
	devtools_tab.add_theme_constant_override("separation", 12)
	opciones_tab.get_parent().add_child(devtools_tab)
	devtools_tab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The controls sit in a ScrollContainer (same as the Opciones tab): the list is taller
	# than the panel once every row is in.
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	devtools_tab.add_child(scroll)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 18)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	pad.add_child(list)
	devtools_list = list

	for entry: Array in DevTools.FLAGS:
		var flag: StringName = entry[0]
		var toggle := UiKit.check_button(entry[1])
		toggle.button_pressed = DevTools.get_flag(flag)
		toggle.toggled.connect(func(pressed: bool) -> void: DevTools.set_flag(flag, pressed))
		list.add_child(toggle)

	var give := UiKit.button("Dar items de prueba")
	give.pressed.connect(_give_test_items)
	list.add_child(give)
	var clear := UiKit.button("Vaciar inventario")
	clear.pressed.connect(Inventory.clear)
	list.add_child(clear)
	var gold := UiKit.button("Dar 100 de oro")
	gold.pressed.connect(Gold.add.bind(100))
	list.add_child(gold)

	for character_id in FAVOR_CHARACTER_IDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list.add_child(row)
		row.add_child(UiKit.label("Favor %s:" % character_id))
		var minus := UiKit.button("-10")
		minus.pressed.connect(Favor.add_favor.bind(character_id, -10.0))
		row.add_child(minus)
		var plus := UiKit.button("+10")
		plus.pressed.connect(Favor.add_favor.bind(character_id, 10.0))
		row.add_child(plus)


## A few of every item (a full stack of the small ones' worth of variety).
func _give_test_items() -> void:
	for item in ItemDb.ALL:
		Inventory.add(item, mini(item.max_stack(), 5))


## The controls sit in a ScrollContainer: this tab's area is sized by the
## Inventario tab's content, which the Opciones list (now taller, and taller
## still at a bigger GUI scale) can outgrow.
func _build_opciones_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	opciones_tab.add_child(scroll)
	# Right padding keeps the scrollbar off the sliders/buttons.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 18)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", opciones_tab.get_theme_constant("separation"))
	pad.add_child(list)
	OptionsScreen.build_controls(list)
