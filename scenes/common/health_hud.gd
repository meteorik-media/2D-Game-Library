class_name HealthHud
extends CanvasLayer
## Player health bar (top-right) + the defeat overlay shown when it hits 0.
## Built entirely in code; the defeat overlay only exists once you're
## defeated (a full-rect Control blocks every click otherwise -- see the
## mouse_filter notes in SYSTEMS.md).

const MAIN_MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const BAR_HEIGHT := 16.0
const FILL_COLOR := Color(0.85, 0.2, 0.2)

## Top offset + total rendered panel height (one row: "HP" label at
## UiKit.TEXT_SIZE + bar, plus panel_stylebox(12.0)'s 12px margin each side)
## -- GoldHud positions itself below this using these two constants instead
## of an independently-tuned number, so the two can't silently drift apart
## again the way they did when this panel grew taller (adding themed chrome)
## and GoldHud's own fixed offset didn't follow.
const TOP_MARGIN := 16.0
const PANEL_HEIGHT := 56.0

var _panel: PanelContainer
var _bar: ProgressBar


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -336.0
	_panel.offset_right = -16.0
	_panel.offset_top = TOP_MARGIN
	add_child(_panel)

	# A single row (label + bar) instead of a title line stacked above a
	# fixed-width bar: reads as "HP" right on the bar instead of a separate
	# "Vida" caption, and the bar itself now stretches to fill whatever width
	# the panel leaves it instead of a fixed 200px.
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_panel.add_child(row)

	# UiKit.TEXT_SIZE (the project's default_font_size) so "HP" reads at the
	# same size as the rest of the game's HUD/hint text instead of a smaller
	# one-off pick.
	var hp_label := UiKit.label("HP", UiKit.TEXT_SIZE)
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hp_label)

	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_bar)

	# Panel bg/border and the bar's track are theme chrome, same gap ClockUI/
	# GoldUI had -- not a Button or UiKit.label()-tagged Label, so retheme_tree()'s
	# generic sweep never reaches them ("HP" above IS tagged, via UiKit.label(),
	# so it already re-themes live for free).
	_apply_theme_chrome()
	OptionsStore.theme_changed.connect(_on_theme_changed)


func _apply_theme_chrome() -> void:
	_panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(12.0))
	UiKit.style_progress_bar(_bar, FILL_COLOR)


func _on_theme_changed(_theme: String) -> void:
	_apply_theme_chrome()


func bind(health: Health) -> void:
	health.changed.connect(_on_changed)
	_on_changed(health.hp, health.max_hp)


func _on_changed(hp: int, max_hp: int) -> void:
	_bar.max_value = max_hp
	_bar.value = hp


func show_defeat() -> void:
	# Its own CanvasLayer, above even PauseMenu's own explicit layer (see
	# PauseMenu._ready()), rather than a direct child of this HUD's own layer
	# -- the HP bar itself must stay on the SAME (default) layer as GoldUI/
	# ClockUI so PauseMenu's dim backdrop correctly covers it when paused,
	# but the defeat screen still needs to always read on top of everything,
	# pause included.
	var defeat_layer := CanvasLayer.new()
	defeat_layer.layer = 11
	add_child(defeat_layer)

	var overlay := Control.new()
	overlay.name = "DefeatOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	defeat_layer.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	var title := UiKit.label("DERROTADO", 48, UiKit.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var retry := UiKit.button("Reintentar")
	retry.pressed.connect(func() -> void: get_tree().reload_current_scene())
	box.add_child(retry)

	var quit := UiKit.button("Salir al menú")
	quit.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	box.add_child(quit)
