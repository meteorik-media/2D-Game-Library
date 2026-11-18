class_name MinimapView
extends Control
## Blocky top-down rendering for MinimapScreen (and PauseMenu's Minimapa tab)
## -- always drawn from RoomLayout's own (u, v) room coordinates (see
## RoomLayout.floor_cells()), regardless of which world variant (Top-Down or
## Isometric) is actually live, so the minimap always reads as the same flat,
## deliberately mini overhead grid no matter the live camera's own projection.
## `thick` (see setup()) must match whichever world is CURRENTLY
## live -- floor cells and entity markers are both computed in that same
## (u, v) space (RoomLayout.floor_cells(thick) for the floor, `world`'s own
## grid_cell_to_uv() for entities), and the two worlds' room offsets differ
## (see RoomLayout's own class doc comment), so a mismatched `thick` would
## draw the floor plan and the markers in two different spaces.
##
## Each floor tile is a flat-color block (no real tile art, same placeholder
## convention as everywhere else here), colored from the live UI theme (see
## _floor_color()). On top of it: every PlacedObject (beds, pedestals, workbench,
## anything the player placed) as a small block in its own Item.color, the
## player as an arrow pointing the way they're facing, and -- only while
## `show_npcs` is on -- NPCs as small dots. Redraws every frame while this
## Control is in the tree (see _process()) so the markers track live movement
## -- MinimapScreen only movement-LOCKS the player while open, it doesn't get_tree().paused
## like PauseMenu, so the world's own NPCs keep patrolling in the background.
##
## `interactive` (MinimapScreen's pedestal view only -- the pause-menu tab is
## view-only) turns on room picking: hovering a room highlights every floor
## tile of it and emits `room_hovered`, clicking emits `room_clicked`. Which
## room a tile is in comes from RoomLayout.area_of().

signal room_hovered(area: String)  ## "" when the mouse isn't over a room
signal room_clicked(area: String)

const TILE_PX := 10.0
const PLAYER_RADIUS := 7.0
const NPC_RADIUS := 4.0
const FACING_PROBE_PX := 64.0  ## how far ahead of the player to sample for the facing arrow

## Spanish source strings (looked up through Loc.t() by whoever displays them).
const AREA_NAMES := {
	"main": "Sala principal",
	"north": "Sala del botín",
	"east": "Tienda",
	"west": "Arcade",
	"south": "Habitación",
}

var show_npcs := false
## Screen px per room tile -- set BEFORE setup(). The pedestal screen keeps
## TILE_PX; PauseMenu's much roomier Minimapa tab draws it bigger. Marker
## sizes scale with it (see _scale()).
var tile_px := TILE_PX
## Set BEFORE setup() -- decides mouse handling (see class doc comment).
var interactive := false

var _world: Node
var _thick := true
var _bounds := Rect2i()
var _floor_cells: Dictionary = {}
var _hover_area := ""


## `world` is whatever implements the shared "world grid API" (see
## topdown_world.gd/isometric_world.gd's own doc comments) -- duck-typed via
## has_method() at draw time, same convention as ItemUse/PlacementGhost.
func setup(world: Node, thick: bool) -> void:
	_world = world
	_thick = thick
	_floor_cells = RoomLayout.floor_cells(thick)
	_bounds = RoomLayout.bounds(_floor_cells)
	custom_minimum_size = Vector2(_bounds.size) * tile_px
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if interactive and not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)


func _process(_delta: float) -> void:
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseMotion:
		_set_hover(area_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var area := area_at(event.position)
		if area != "":
			accept_event()
			room_clicked.emit(area)


func _on_mouse_exited() -> void:
	_set_hover("")


func _set_hover(area: String) -> void:
	if area == _hover_area:
		return
	_hover_area = area
	room_hovered.emit(area)


## Which room ("main"/"north"/"east"/"west"/"south") the point `local` (this
## Control's own coordinates) is over, or "" over a wall/void.
func area_at(local: Vector2) -> String:
	var uv := _local_to_uv(local)
	if not _floor_cells.has(uv):
		return ""
	return RoomLayout.area_of(uv, _thick)


## Floor + markers from the live UI theme, so the map always matches whichever
## theme is active (the frame behind it is PANEL_BG, so the floor is that
## nudged toward the theme's accent -- readable against it in every theme).
static func floor_color() -> Color:
	return UiKit.PANEL_BG.lerp(UiKit.ACCENT, 0.28)


func _draw() -> void:
	var tile := Vector2(tile_px, tile_px)
	var floor_fill := floor_color()
	var hover_fill := floor_fill.lerp(UiKit.ACCENT, 0.55)
	for cell: Vector2i in _floor_cells:
		var hovered := _hover_area != "" and RoomLayout.area_of(cell, _thick) == _hover_area
		draw_rect(Rect2(_uv_to_local(cell), tile), hover_fill if hovered else floor_fill)

	if _world == null or not is_instance_valid(_world):
		return
	if not _world.has_method("grid_cell_at") or not _world.has_method("grid_cell_to_uv"):
		return

	for marker in placed_markers():
		var rect := Rect2(_uv_to_local(marker["uv"]) + Vector2.ONE, tile - Vector2.ONE * 2.0)
		draw_rect(rect, marker["color"])
		draw_rect(rect, Color(0, 0, 0, 0.45), false, 1.0)

	if show_npcs:
		for node in get_tree().get_nodes_in_group("npcs"):
			if node is Node2D:
				var center := _center_of(_world_to_uv(node.global_position))
				draw_circle(center, (NPC_RADIUS + 1.0) * _scale(), UiKit.PANEL_BG)
				draw_circle(center, NPC_RADIUS * _scale(), UiKit.TEXT)

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		_draw_player_arrow(_center_of(_world_to_uv(player.global_position)), facing_dir(player))


## Every PlacedObject cell on the floor plan: [{"uv": Vector2i, "color": Color}].
## A multi-cell object (the bed) yields one entry per cell it occupies.
func placed_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	if _world == null or not is_instance_valid(_world) or not _world.has_method("grid_cell_to_uv"):
		return markers
	for node in get_tree().get_nodes_in_group("placed"):
		var obj := node as PlacedObject
		if obj == null or obj.item == null or obj.is_queued_for_deletion():
			continue
		for cell in obj.cells:
			var uv: Vector2i = _world.grid_cell_to_uv(cell)
			if _floor_cells.has(uv):
				markers.append({"uv": uv, "color": obj.item.color})
	return markers


## The way `player` is facing as a unit vector in MAP space (x east, y DOWN the
## minimap = south), found by asking the live world where a point a little way
## ahead of the player lands in room (u, v) -- so it's right in Isometric too,
## where "screen up" isn't "north". Falls back to south (the sprite's default
## facing) if there's no usable facing yet.
func facing_dir(player: Node) -> Vector2:
	if not player.has_method("get_facing_vector"):
		return Vector2.DOWN
	var facing: Vector2 = player.get_facing_vector()
	if facing == Vector2.ZERO:
		return Vector2.DOWN
	var here := _world_to_uv((player as Node2D).global_position)
	var ahead := _world_to_uv((player as Node2D).global_position + facing.normalized() * FACING_PROBE_PX)
	var delta := Vector2(ahead - here)
	delta.y = -delta.y  # v grows north, the map's y grows south
	return delta.normalized() if delta != Vector2.ZERO else Vector2.DOWN


func _draw_player_arrow(center: Vector2, dir: Vector2) -> void:
	var side := Vector2(-dir.y, dir.x)
	var radius := PLAYER_RADIUS * _scale()
	var points := PackedVector2Array([
		center + dir * radius,
		center - dir * radius * 0.6 + side * radius * 0.7,
		center - dir * radius * 0.25,
		center - dir * radius * 0.6 - side * radius * 0.7,
	])
	draw_colored_polygon(points, UiKit.ACCENT)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, UiKit.TEXT, 1.5)


func _scale() -> float:
	return tile_px / TILE_PX


func _world_to_uv(world_pos: Vector2) -> Vector2i:
	return _world.grid_cell_to_uv(_world.grid_cell_at(world_pos))


func _center_of(uv: Vector2i) -> Vector2:
	return _uv_to_local(uv) + Vector2(tile_px, tile_px) / 2.0


## Room (u, v) -> this Control's own local drawing space, north-up: screen y
## grows downward but v grows NORTH (see RoomLayout's own class doc comment),
## so the row axis has to flip.
func _uv_to_local(uv: Vector2i) -> Vector2:
	var col := uv.x - _bounds.position.x
	var row := (_bounds.position.y + _bounds.size.y - 1) - uv.y
	return Vector2(col, row) * tile_px


## Inverse of _uv_to_local(), for a point anywhere inside a tile.
func _local_to_uv(local: Vector2) -> Vector2i:
	var col := floori(local.x / tile_px)
	var row := floori(local.y / tile_px)
	return Vector2i(_bounds.position.x + col, _bounds.position.y + _bounds.size.y - 1 - row)
