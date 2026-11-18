class_name TopdownFloor
extends Node2D
## Draws and collides the Top-Down world's rooms from the shared RoomLayout, in
## the classic three-quarter "Stardew" look: flat-color checkered floor cells
## and walls made of a one-cell ROOF strip on top of RoomLayout.FACE_ROWS cells
## of wall FACE (the north wall seen from the room); side and south walls are
## just roof, two cells thick. Every wall cell is solid: wall collision is
## merged into one StaticBody2D with a rectangle per horizontal run of cells.

const CELL := 32.0
const FLOOR_COLORS := {
	"main": Color(0.16, 0.16, 0.2),
	"north": Color(0.18, 0.16, 0.2),
	"east": Color(0.16, 0.18, 0.2),
	"west": Color(0.2, 0.16, 0.18),
	"south": Color(0.18, 0.18, 0.16),
}
const CHECKER_LIFT := 0.035  # how much lighter the alternate floor cells are
const ROOF_COLOR := Color(0.2, 0.18, 0.26)
const ROOF_EDGE_COLOR := Color(0.55, 0.5, 0.62)
const FACE_COLOR := Color(0.42, 0.38, 0.5)
const FACE_BASE_COLOR := Color(0.3, 0.27, 0.37)

## Top-Down grid cells (x, y) -> true.
var floor_cells := {}
var wall_cells := {}


func _ready() -> void:
	z_index = -1  # behind every actor, like the isometric floor
	var layout_floor := RoomLayout.floor_cells()
	for uv: Vector2i in layout_floor:
		floor_cells[RoomLayout.topdown_cell(uv.x, uv.y)] = true
	for uv: Vector2i in RoomLayout.wall_cells(layout_floor):
		wall_cells[RoomLayout.topdown_cell(uv.x, uv.y)] = true
	_build_collision()
	queue_redraw()


## World-space rectangle around every wall (the outer edge of the rooms).
func world_bounds() -> Rect2:
	var cells := RoomLayout.bounds(wall_cells)
	return Rect2(Vector2(cells.position) * CELL, Vector2(cells.size) * CELL)


## Is this wall cell part of a wall FACE, i.e. within FACE_ROWS cells directly
## above a floor cell (with only wall between)? Everything else is roof.
func is_face(cell: Vector2i) -> bool:
	for k in range(1, RoomLayout.FACE_ROWS + 1):
		var below := cell + Vector2i(0, k)
		if floor_cells.has(below):
			return true
		if not wall_cells.has(below):
			return false
	return false


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)

	var rows := {}  # y -> Array of x
	for cell: Vector2i in wall_cells:
		if not rows.has(cell.y):
			rows[cell.y] = []
		rows[cell.y].append(cell.x)
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var start: int = xs[0]
		var previous: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == previous + 1:
				previous = xs[i]
				continue
			_add_run(body, start, previous, y)
			if i < xs.size():
				start = xs[i]
				previous = xs[i]


func _add_run(body: StaticBody2D, first_x: int, last_x: int, y: int) -> void:
	var length := last_x - first_x + 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length * CELL, CELL)
	shape.shape = rect
	shape.position = Vector2((first_x + length / 2.0) * CELL, (y + 0.5) * CELL)
	body.add_child(shape)


func _draw() -> void:
	for cell: Vector2i in floor_cells:
		var color: Color = FLOOR_COLORS[RoomLayout.area_of(RoomLayout.topdown_uv(cell))]
		if (cell.x + cell.y) % 2 != 0:
			color = color.lightened(CHECKER_LIFT)
		draw_rect(_rect(cell), color)
	for cell: Vector2i in wall_cells:
		var rect := _rect(cell)
		if not is_face(cell):
			draw_rect(rect, ROOF_COLOR)
			if is_face(cell + Vector2i(0, 1)):  # the roof's lit lower lip
				draw_rect(Rect2(rect.position + Vector2(0, CELL - 3.0), Vector2(CELL, 3.0)), ROOF_EDGE_COLOR)
			continue
		draw_rect(rect, FACE_COLOR)
		if not is_face(cell + Vector2i(0, 1)):  # the lowest face row: a darker skirting
			draw_rect(Rect2(rect.position + Vector2(0, CELL - 6.0), Vector2(CELL, 6.0)), FACE_BASE_COLOR)


func _rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL))
