class_name SleepConfirmScreen
extends CanvasLayer
## Opened by interacting with a `sleeps`-flagged PlacedObject (the bed, so
## far -- see Item.sleeps / PlacedObject.interact()). Same dim-backdrop +
## centered panel + movement-lock shape as GiftScreen/ShopScreen, just a
## plain Sí/Cancelar confirmation instead of a whole list -- nothing here is
## specific to beds, any other "sleeps" fixture reuses it as-is.
##
## Sí fast-forwards GameClock to the start of the next day (add_hours() --
## the SAME public devtool hook that already goes through GameClock's normal
## day-rollover bookkeeping, not reaching into its private _advance_day())
## and autosaves (SaveStore.autosave(), which writes to SaveStore.active_slot
## -- the same slot a manual save/load already uses, Stardew/Zelda style, not
## a separate hidden one). Cancelar just closes -- nothing happens.

const PANEL_WIDTH := 500.0

var _player: Node


## Opens (or returns the already-open) confirmation for `player`.
static func open(player: Node) -> SleepConfirmScreen:
	var existing := player.get_tree().get_first_node_in_group("sleep_confirm_screen")
	if existing != null:
		return existing as SleepConfirmScreen
	var screen := SleepConfirmScreen.new()
	screen._player = player
	player.get_tree().current_scene.add_child(screen)
	if player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


func _ready() -> void:
	add_to_group("sleep_confirm_screen")
	layer = 40

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow clicks so nothing attacks/interacts behind it
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_build_panel())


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

	body.add_child(UiKit.body_text("¿Seguro que quieres dormir y pasar al día siguiente?", 18))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)

	var yes_button := UiKit.button("Sí")
	yes_button.pressed.connect(_on_confirm)
	row.add_child(yes_button)

	var cancel_button := UiKit.button("Cancelar", UiKit.TEXT_SIZE, true)
	cancel_button.pressed.connect(_close)
	row.add_child(cancel_button)

	return panel


func _on_confirm() -> void:
	GameClock.add_hours(GameClock.HOURS_PER_DAY - GameClock.elapsed_hours_today)
	SaveStore.autosave(get_tree().current_scene)
	_close()


func _close() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()
