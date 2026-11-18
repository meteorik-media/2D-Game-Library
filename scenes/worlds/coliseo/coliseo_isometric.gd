extends Node2D
## Isometric Coliseo -- the same arena as coliseo_topdown.gd, built on the
## same iso TileSet as the hub (see isometric_world.gd) instead of flat
## rectangles. A standalone room, not part of RoomLayout, so unlike the hub
## there's no neighbouring room to line up with: its own (0, 0) is simply
## wherever the TileSet's axes put it -- no _find_sw_cell()-style corner
## picking needed.

const FLOOR_SOURCE_ID := 0
const WALL_SOURCE_ID := 1
const CAMERA_MARGIN := 200.0
## How often to report elapsed time toward the "survive 5 minutes" achievement
## (Achievements.report_coliseo_seconds()) -- see the Timer set up in _ready().
const SURVIVAL_REPORT_INTERVAL := 5.0

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $WallLayer
@onready var player: IsoPlayerMover = $Player
@onready var camera: Camera2D = $Player/Camera2D

var nav_grid: AStarGrid2D

var _east_delta: Vector2i
var _north_delta: Vector2i
var _wall_cells := {}  # arena coordinates (u, v) of every wall
var _survival_elapsed := 0.0


func _ready() -> void:
	floor_layer.z_index = -1

	var axes := _classify_axes()
	_east_delta = axes["east"]["grid_delta"]
	_north_delta = axes["north"]["grid_delta"]
	_build_arena()

	var entrance := ColiseoLayout.entrance_cell()
	player.global_position = floor_layer.map_to_local(_uv_to_cell(entrance.x, entrance.y))
	player.set_iso_axes(axes["north"]["screen_dir"], axes["east"]["screen_dir"])

	var grid_dir_to_facing := {}
	for direction in axes:
		grid_dir_to_facing[axes[direction]["grid_delta"]] = direction

	var floor_cells: Array[Vector2i] = []
	for uv: Vector2i in ColiseoLayout.floor_cells():
		floor_cells.append(_uv_to_cell(uv.x, uv.y))
	nav_grid = WorldNpcs.build_nav_grid(floor_cells)

	var door := ColiseoLayout.door_cell()
	TeleportDoor.spawn(self, floor_layer.map_to_local(_uv_to_cell(door.x, door.y)), Teleport.return_from)

	var spawner := ColiseoSpawner.new()
	add_child(spawner)
	var spawn_cells: Array[Vector2i] = []
	for uv: Vector2i in ColiseoLayout.spawn_cells():
		spawn_cells.append(_uv_to_cell(uv.x, uv.y))
	spawner.start(self, player, spawn_cells, floor_layer.map_to_local, nav_grid, grid_dir_to_facing, true, grid_cell_at)

	_configure_camera()

	var survival_timer := Timer.new()
	survival_timer.wait_time = SURVIVAL_REPORT_INTERVAL
	survival_timer.timeout.connect(_on_survival_tick)
	add_child(survival_timer)
	survival_timer.start()


## Freed along with the rest of this scene the moment the player leaves
## through the door (see TeleportDoor.spawn() above) -- so time spent here
## only ever counts toward THIS visit, never accumulates across separate
## trips. See Achievements.report_coliseo_seconds()'s own doc comment.
func _on_survival_tick() -> void:
	_survival_elapsed += SURVIVAL_REPORT_INTERVAL
	Achievements.report_coliseo_seconds(_survival_elapsed)


## Arena coordinates (u east, v north of (0,0)) -> grid cell.
func _uv_to_cell(u: int, v: int) -> Vector2i:
	return _east_delta * u + _north_delta * v


func _build_arena() -> void:
	var floors := ColiseoLayout.floor_cells()
	_wall_cells = ColiseoLayout.wall_cells(floors)
	for uv: Vector2i in floors:
		floor_layer.set_cell(_uv_to_cell(uv.x, uv.y), FLOOR_SOURCE_ID, Vector2i.ZERO)
	for uv: Vector2i in _wall_cells:
		wall_layer.set_cell(_uv_to_cell(uv.x, uv.y), WALL_SOURCE_ID, Vector2i.ZERO)


# ---- world grid API ----

func grid_cell_at(world_pos: Vector2) -> Vector2i:
	return floor_layer.local_to_map(floor_layer.to_local(world_pos))


func grid_cell_center(cell: Vector2i) -> Vector2:
	return floor_layer.to_global(floor_layer.map_to_local(cell))


func grid_cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var xform := floor_layer.global_transform
	var center := xform * floor_layer.map_to_local(cell)
	var half := Vector2(floor_layer.tile_set.tile_size) / 2.0
	return PackedVector2Array([
		center + xform.basis_xform(Vector2(0, -half.y)),
		center + xform.basis_xform(Vector2(half.x, 0)),
		center + xform.basis_xform(Vector2(0, half.y)),
		center + xform.basis_xform(Vector2(-half.x, 0)),
	])


func grid_cell_is_floor(cell: Vector2i) -> bool:
	return floor_layer.get_cell_source_id(cell) != -1 and wall_layer.get_cell_source_id(cell) == -1


func grid_is_isometric() -> bool:
	return true


func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	if nav_grid != null and nav_grid.is_in_boundsv(cell):
		nav_grid.set_point_solid(cell, blocked or not grid_cell_is_floor(cell))


## Same technique as isometric_world.gd's _classify_axes() -- discovers which
## SCREEN direction each raw grid delta lands in from the TileSet's actual
## projection, instead of assuming Godot's tile_layout sign convention.
func _classify_axes() -> Dictionary:
	var origin: Vector2 = floor_layer.map_to_local(Vector2i.ZERO)
	var candidates: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	var axes := {}
	for grid_delta in candidates:
		var screen_delta: Vector2 = floor_layer.map_to_local(grid_delta) - origin
		var direction := ""
		if screen_delta.x < 0 and screen_delta.y < 0:
			direction = "north"
		elif screen_delta.x > 0 and screen_delta.y > 0:
			direction = "south"
		elif screen_delta.x < 0 and screen_delta.y > 0:
			direction = "west"
		elif screen_delta.x > 0 and screen_delta.y < 0:
			direction = "east"
		if direction != "":
			axes[direction] = {"screen_dir": screen_delta.normalized(), "grid_delta": grid_delta}
	return axes


## Isometric projection isn't axis-aligned, so bound the camera with the
## smallest rect containing every wall tile instead of computing it from the
## arena size directly.
func _configure_camera() -> void:
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	for uv: Vector2i in _wall_cells:
		var pos := floor_layer.map_to_local(_uv_to_cell(uv.x, uv.y))
		min_pos = min_pos.min(pos)
		max_pos = max_pos.max(pos)

	camera.limit_left = int(min_pos.x - CAMERA_MARGIN)
	camera.limit_top = int(min_pos.y - CAMERA_MARGIN)
	camera.limit_right = int(max_pos.x + CAMERA_MARGIN)
	camera.limit_bottom = int(max_pos.y + CAMERA_MARGIN)
