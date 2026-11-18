class_name AchievementsScreen
extends CanvasLayer
## Two entry points, two Scopes, same grid UI:
## - open(player): the south room's `opens_achievements` pedestal (see
##   Item.opens_achievements/PlacedObject.interact()) -- Scope.SAVE, THIS
##   save's own progress (Achievements.is_unlocked_for_save()/progress()).
## - open_global(tree): the main menu's "Logros" button -- Scope.GLOBAL, the
##   Steam-style account-wide list (Achievements.is_unlocked()), no player to
##   lock and no live per-save progress to show (no save is even loaded from
##   the main menu), so a not-yet-unlocked square's bar just reads 0/1.
## Same dim-backdrop + centered panel + movement-lock (SAVE scope only) shape
## as GiftScreen/ShopScreen/SleepConfirmScreen otherwise.
##
## A grid of one flat-color square per Achievements.ACHIEVEMENTS entry --
## locked reads as a faint gray outline (same placeholder convention
## ArcadeShooter's empty dispenser/waiting slots use, no real icon art here
## either), unlocked shows the achievement's own color, with a thin progress
## bar along the square's bottom edge even for a still-locked one (Scope.SAVE
## only), so partial progress (e.g. 63/100 gold) reads before the unlock
## itself lands. Clicking any square shows its name + description below the
## grid. An overall "X/Y desbloqueados" counter sits above it (scoped the
## same way as the squares). Live-refreshes on Achievements.unlocked
## (connected via a named method, not a lambda, since that's a scene-local
## screen connecting to a PERSISTENT autoload's signal -- see the leak this
## avoided elsewhere in the project) -- fires for either scope, since a
## GLOBAL first-unlock always also means the SAVE it happened in just caught up.

enum Scope {SAVE, GLOBAL}

const PANEL_WIDTH := 640.0
const COLUMNS := 5
const SQUARE_SIZE := Vector2(96, 96)
const BAR_SIZE := Vector2(96, 6)

var _player: Node
var _scope := Scope.SAVE
var _counter_label: Label
var _detail_name: Label
var _detail_description: Label
var _squares: Array[Button] = []
var _bars: Array[ProgressBar] = []


## Opens (or returns the already-open) SAVE-scope screen for `player`.
static func open(player: Node) -> AchievementsScreen:
	var existing := player.get_tree().get_first_node_in_group("achievements_screen")
	if existing != null:
		return existing as AchievementsScreen
	var screen := AchievementsScreen.new()
	screen._player = player
	screen._scope = Scope.SAVE
	player.get_tree().current_scene.add_child(screen)
	if player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


## Opens (or returns the already-open) GLOBAL-scope screen -- no player
## involved, called straight from MainMenu, so there's nothing to movement-lock.
static func open_global(tree: SceneTree) -> AchievementsScreen:
	var existing := tree.get_first_node_in_group("achievements_screen")
	if existing != null:
		return existing as AchievementsScreen
	var screen := AchievementsScreen.new()
	screen._scope = Scope.GLOBAL
	tree.current_scene.add_child(screen)
	return screen


func _ready() -> void:
	add_to_group("achievements_screen")
	layer = 40

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_build_panel())

	Achievements.unlocked.connect(_on_achievement_unlocked)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	body.add_child(header)
	header.add_child(UiKit.label("Logros", 24, UiKit.ACCENT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_counter_label = UiKit.label("", 18, UiKit.TEXT)
	header.add_child(_counter_label)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	_squares.clear()
	_bars.clear()
	for entry: Dictionary in Achievements.ACHIEVEMENTS:
		grid.add_child(_build_square(entry))

	body.add_child(UiKit.spacer(4))
	_detail_name = UiKit.label("", 18, UiKit.ACCENT)
	body.add_child(_detail_name)
	_detail_description = UiKit.body_text("", 15, UiKit.TEXT)
	body.add_child(_detail_description)

	var close_button := UiKit.button("Cerrar", UiKit.TEXT_SIZE, true)
	close_button.pressed.connect(_close)
	body.add_child(close_button)

	_refresh()
	return panel


func _build_square(entry: Dictionary) -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 2)

	var btn := Button.new()
	btn.custom_minimum_size = SQUARE_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(_on_square_pressed.bind(entry))
	wrap.add_child(btn)
	_squares.append(btn)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = BAR_SIZE
	bar.show_percentage = false
	UiKit.style_progress_bar(bar, entry.get("color", Color.WHITE))
	wrap.add_child(bar)
	_bars.append(bar)

	return wrap


## Re-paints every square/bar from Achievements' current state -- called
## once at build time and again on every live unlock. Reads whichever state
## `_scope` points at (see class doc comment).
func _refresh() -> void:
	var count := Achievements.unlocked_count() if _scope == Scope.GLOBAL else Achievements.unlocked_count_for_save()
	_counter_label.text = "%d/%d" % [count, Achievements.ACHIEVEMENTS.size()]
	for i in Achievements.ACHIEVEMENTS.size():
		var entry: Dictionary = Achievements.ACHIEVEMENTS[i]
		var id: StringName = entry["id"]
		var is_unlocked := Achievements.is_unlocked(id) if _scope == Scope.GLOBAL else Achievements.is_unlocked_for_save(id)

		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(10)
		if is_unlocked:
			sb.bg_color = entry.get("color", Color.WHITE)
		else:
			sb.bg_color = Color(1, 1, 1, 0.08)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_color = Color(1, 1, 1, 0.25)
		var btn := _squares[i]
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", sb)

		# GLOBAL scope has no "current save" to read live per-metric progress
		# from (opened straight off the main menu, before any save is even
		# loaded) -- just full/empty, same as SAVE scope shows once a metric
		# achievement is actually unlocked.
		var p := Achievements.progress(id, true) if _scope == Scope.SAVE else (Vector2i(1, 1) if is_unlocked else Vector2i(0, 1))
		var bar := _bars[i]
		bar.max_value = maxi(p.y, 1)
		bar.value = p.x


func _on_square_pressed(entry: Dictionary) -> void:
	_detail_name.text = Loc.t(entry["name"])
	_detail_description.text = Loc.t(entry["description"])


func _on_achievement_unlocked(_id: StringName) -> void:
	_refresh()


func _close() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()
