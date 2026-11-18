class_name ColiseoArenaTopdown
extends Node2D
## Draws and collides the Top-Down Coliseo: a plain walled square, checkered
## floor, solid one-cell walls -- no roof/face distinction like the hub's
## Stardew-style rooms (see topdown_floor.gd), this is just an empty arena.

const CELL := 32.0
const FLOOR_COLOR := Color(0.13, 0.11, 0.15)
const CHECKER_LIFT := 0.03
const WALL_COLOR := Color(0.32, 0.24, 0.36)

## Top-Down grid cells (x, y) -> true.
var floor_cells := {}
var wall_cells := {}


func _ready() -> void:
	z_index = -1  # behind every actor, like the hub's floor
	var layout_floor := ColiseoLayout.floor_cells()
	for uv: Vector2i in layout_floor:
		floor_cells[cell_of(uv.x, uv.y)] = true
	for uv: Vector2i in ColiseoLayout.wall_cells(layout_floor):
		wall_cells[cell_of(uv.x, uv.y)] = true
	_build_collision()
	queue_redraw()


## Arena (u, v) -> Top-Down grid cell: y counts DOWN the screen, same
## convention as RoomLayout.topdown_cell().
func cell_of(u: int, v: int) -> Vector2i:
	return Vector2i(u, ColiseoLayout.SIZE - 1 - v)


## World-space rectangle around every wall (the outer edge of the arena).
func world_bounds() -> Rect2:
	var cells := RoomLayout.bounds(wall_cells)
	return Rect2(Vector2(cells.position) * CELL, Vector2(cells.size) * CELL)


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	for cell: Vector2i in wall_cells:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(CELL, CELL)
		shape.shape = rect
		shape.position = (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
		body.add_child(shape)


func _draw() -> void:
	for cell: Vector2i in floor_cells:
		var color := FLOOR_COLOR
		if (cell.x + cell.y) % 2 != 0:
			color = color.lightened(CHECKER_LIFT)
		draw_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL)), color)
	for cell: Vector2i in wall_cells:
		draw_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL)), WALL_COLOR)
