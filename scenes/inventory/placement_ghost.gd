class_name PlacementGhost
extends Node2D
## While a PLACEABLE is the selected hotbar item, outlines the grid cell under
## the mouse: green if it can be placed there right now (see ItemUse.can_place),
## red if not. Lives in WorldChrome, so it stops with the pause menu.

const OK_COLOR := Color(0.3, 1.0, 0.4)
const BAD_COLOR := Color(1.0, 0.3, 0.3)


func _ready() -> void:
	z_index = 90


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var item := Inventory.active_item()
	if item == null or item.category != Item.Category.PLACEABLE:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var world := get_parent().get_parent()
	if player == null or not world.has_method("grid_cell_at"):
		return
	var cell: Vector2i = world.grid_cell_at(get_global_mouse_position())
	var color := OK_COLOR if ItemUse.can_place(player, cell) else BAD_COLOR
	var outline := PackedVector2Array()
	for point: Vector2 in world.grid_cell_polygon(cell):
		outline.append(to_local(point))
	var fill := color
	fill.a = 0.28
	draw_colored_polygon(outline, fill)
	outline.append(outline[0])
	draw_polyline(outline, color, 2.0)
