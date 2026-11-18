extends Node2D

## Spreadsheet-style grid overlay (column letters, row numbers) for eyeballing
## world coordinates when placing things, shown by the Devtools tab's
## "Mostrar grid" flag.
##
## Draws a fixed, generous range once when toggled on rather than recomputing
## "what's visible" from the camera every frame -- that camera-tracking
## approach turned out to only ever reflect a ~zoom-1.0-sized patch
## regardless of actual zoom, leaving everything past it blank at any real
## zoom-out level. Since the range here is just plain world coordinates,
## normal camera rendering scales/positions it correctly no matter the zoom.
##
## The grid SHAPE comes from the room: a world can provide
## devtools_grid_cells() -> Rect2i and devtools_cell_polygon(cell) ->
## PackedVector2Array (global coords) to draw its own cells (the isometric
## room does, so the grid is diamonds that match its tiles); otherwise the
## default is the square top-down grid.

const GRID_HALF_WIDTH := 20
const GRID_HALF_HEIGHT := 15
const LINE_COLOR := Color(1, 1, 1, 0.15)
const LABEL_COLOR := Color(1, 1, 0.4, 0.9)

@onready var _vignette: CanvasItem = get_node_or_null("../Atmosphere/Vignette")


func _ready() -> void:
	visible = false
	z_index = 100
	DevTools.changed.connect(_on_devtools_changed)


func _on_devtools_changed(flag: StringName, value: bool) -> void:
	if flag != &"show_grid":
		return
	visible = value
	# The night vignette darkens screen edges enough to hide the grid there
	# (worse the more zoomed out you are) -- devtools mode doesn't need it.
	if _vignette:
		_vignette.visible = not value
	if value:
		queue_redraw()


func _draw() -> void:
	var world := get_parent().get_parent()
	if world != null and world.has_method("devtools_cell_polygon"):
		_draw_world_grid(world)
	else:
		_draw_square_grid()


func _draw_square_grid() -> void:
	var tile_size := GridRef.TILE_SIZE
	for cy in range(-GRID_HALF_HEIGHT, GRID_HALF_HEIGHT + 1):
		for cx in range(-GRID_HALF_WIDTH, GRID_HALF_WIDTH + 1):
			var cell_pos := Vector2(cx, cy) * tile_size
			draw_rect(Rect2(cell_pos, Vector2(tile_size, tile_size)), LINE_COLOR, false, 1.0)
			_draw_label(cell_pos + Vector2(2, 12), GridRef.cell_to_label(cx, cy), tile_size - 4)


func _draw_world_grid(world: Node) -> void:
	var cells: Rect2i = world.devtools_grid_cells()
	for cy in range(cells.position.y, cells.end.y):
		for cx in range(cells.position.x, cells.end.x):
			var global_points: PackedVector2Array = world.devtools_cell_polygon(Vector2i(cx, cy))
			var points := PackedVector2Array()
			var center := Vector2.ZERO
			for p in global_points:
				var local := to_local(p)
				points.append(local)
				center += local
			center /= float(points.size())
			points.append(points[0])
			draw_polyline(points, LINE_COLOR, 1.0)
			_draw_label(center + Vector2(-14, 4), GridRef.cell_to_label(cx, cy), 40.0)


func _draw_label(pos: Vector2, text: String, width: float) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, width, 10, LABEL_COLOR)
