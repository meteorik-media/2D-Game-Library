class_name MinimapScreen
extends CanvasLayer
## Opened by interacting with an `opens_minimap`-flagged PlacedObject (the
## south room's minimap pedestal, opposite the achievements one -- see
## Item.opens_minimap/PlacedObject.interact()). Same dim-backdrop + centered
## panel + movement-lock shape as AchievementsScreen/GiftScreen/ShopScreen.
##
## Content is MinimapView (the actual drawing -- see that script's own doc
## comment for the rendering rules) plus a "Mostrar NPCs" toggle, and this is
## the ONLY place fast travel lives: hovering a room highlights it, clicking
## one moves the player straight to a free spot in it and closes the screen.
## (PauseMenu's Minimapa tab shows the same map but view-only.) Travel is
## free and instant, and only reaches the 5 rooms of the hub itself -- the
## Coliseo is a separate scene, reached through its own door.

## Where to stand in each room, as (across, up) room_uv() offsets -- the
## roughly central cell; _travel_cell() picks the nearest FREE floor cell to it
## when furniture or a wall occupies the exact spot.
const TRAVEL_SPOTS := {
	"main": Vector2i(4, 4),
	"north": Vector2i(4, 2),
	"east": Vector2i(2, 4),
	"west": Vector2i(3, 4),
	"south": Vector2i(4, 2),
}

var _player: Node
var _world: Node
var _thick := true
var _view: MinimapView
var _hint: Label


## Opens (or returns the already-open) screen for `player`.
static func open(player: Node) -> MinimapScreen:
	var existing := player.get_tree().get_first_node_in_group("minimap_screen")
	if existing != null:
		return existing as MinimapScreen
	var screen := MinimapScreen.new()
	screen._player = player
	player.get_tree().current_scene.add_child(screen)
	if player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


func _ready() -> void:
	add_to_group("minimap_screen")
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


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)

	body.add_child(UiKit.label("Minimapa", 24, UiKit.ACCENT))

	# The world the player actually lives in (a sibling-agnostic lookup: the
	# player is always a direct child of its world, whatever the current scene
	# happens to be) -- see MinimapView's own doc comment for why `thick` has
	# to match it.
	_world = _player.get_parent()
	_thick = true
	if _world != null and _world.has_method("grid_is_isometric"):
		_thick = not _world.grid_is_isometric()

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", InventorySlot.box_style())
	body.add_child(frame)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 2)
	frame.add_child(margin)
	_view = MinimapView.new()
	_view.interactive = true
	_view.setup(_world, _thick)
	_view.room_hovered.connect(_on_room_hovered)
	_view.room_clicked.connect(_on_room_clicked)
	margin.add_child(_view)

	_hint = UiKit.label("Clic en una sala para viajar", 20, UiKit.LOCKED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_hint)

	var toggle := UiKit.check_button("Mostrar NPCs")
	toggle.button_pressed = false
	toggle.toggled.connect(_on_show_npcs_toggled)
	body.add_child(toggle)

	var close_button := UiKit.button("Cerrar", UiKit.TEXT_SIZE, true)
	close_button.pressed.connect(_close)
	body.add_child(close_button)

	return panel


func _on_show_npcs_toggled(pressed: bool) -> void:
	_view.show_npcs = pressed


func _on_room_hovered(area: String) -> void:
	if area == "":
		_hint.text = Loc.t("Clic en una sala para viajar")
	elif area == _current_area():
		_hint.text = "%s (%s)" % [Loc.t(MinimapView.AREA_NAMES[area]), Loc.t("estás aquí")]
	else:
		_hint.text = "%s -- %s" % [Loc.t(MinimapView.AREA_NAMES[area]), Loc.t("clic para viajar")]


## Fast travel: moves the player to the nearest free floor cell around the
## clicked room's central spot, snaps the camera (instead of letting its
## smoothing glide across the whole map), and closes.
func _on_room_clicked(area: String) -> void:
	if area == _current_area():
		return
	var cell: Variant = _travel_cell(area)
	if cell == null:
		return
	_player.global_position = _world.grid_cell_center(cell)
	if "velocity" in _player:
		_player.velocity = Vector2.ZERO
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
	_close()


func _current_area() -> String:
	var uv: Vector2i = _world.grid_cell_to_uv(_world.grid_cell_at((_player as Node2D).global_position))
	return RoomLayout.area_of(uv, _thick)


## The free floor cell (a real floor tile with no PlacedObject on it) of
## `area` closest to that room's TRAVEL_SPOTS entry, or null if the room has
## none.
func _travel_cell(area: String) -> Variant:
	var offset: Vector2i = TRAVEL_SPOTS[area]
	var spot := RoomLayout.room_uv(area, offset.x, offset.y, _thick)
	var best: Variant = null
	var best_distance := INF
	for uv: Vector2i in RoomLayout.floor_cells(_thick):
		if RoomLayout.area_of(uv, _thick) != area:
			continue
		var cell: Vector2i = _world.grid_uv_to_cell(uv)
		if not _world.grid_cell_is_floor(cell) or PlacedObject.at_cell(get_tree(), cell) != null:
			continue
		var distance := Vector2(uv - spot).length_squared()
		if distance < best_distance:
			best_distance = distance
			best = cell
	return best


func _close() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()
