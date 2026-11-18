extends Node2D
## Top-Down Coliseo -- a small walled arena for wave-survival combat, reached
## from the hub's arcade room through its back-wall TeleportDoor (see
## topdown_world.gd) and left the same way, through the door centred in this
## room's own south wall. Same world grid API as topdown_world.gd (used by
## placeables/devtools, even though nothing here places anything yet) so
## WorldChrome's pieces don't need to know they aren't in the hub.

const CELL_SIZE := ColiseoArenaTopdown.CELL
const CAMERA_MARGIN := 200.0
## How often to report elapsed time toward the "survive 5 minutes" achievement
## (Achievements.report_coliseo_seconds()) -- see the Timer set up in _ready().
const SURVIVAL_REPORT_INTERVAL := 5.0

const GRID_DIR_TO_FACING := {
	Vector2i(0, -1): "north",
	Vector2i(0, 1): "south",
	Vector2i(-1, 0): "west",
	Vector2i(1, 0): "east",
}

@onready var camera: Camera2D = $Player/Camera2D
@onready var player: Player = $Player
@onready var arena: ColiseoArenaTopdown = $Arena

var nav_grid: AStarGrid2D
var _survival_elapsed := 0.0


func _ready() -> void:
	var bounds := arena.world_bounds()  # Arena._ready() has run: children are ready first
	camera.limit_left = int(bounds.position.x - CAMERA_MARGIN)
	camera.limit_top = int(bounds.position.y - CAMERA_MARGIN)
	camera.limit_right = int(bounds.end.x + CAMERA_MARGIN)
	camera.limit_bottom = int(bounds.end.y + CAMERA_MARGIN)

	var entrance := ColiseoLayout.entrance_cell()
	player.global_position = grid_cell_center(arena.cell_of(entrance.x, entrance.y))

	nav_grid = WorldNpcs.build_nav_grid(arena.floor_cells.keys())

	var door := ColiseoLayout.door_cell()
	TeleportDoor.spawn(self, grid_cell_center(arena.cell_of(door.x, door.y)), Teleport.return_from)

	var spawner := ColiseoSpawner.new()
	add_child(spawner)
	var spawn_cells: Array[Vector2i] = []
	for uv: Vector2i in ColiseoLayout.spawn_cells():
		spawn_cells.append(arena.cell_of(uv.x, uv.y))
	spawner.start(self, player, spawn_cells, _cell_to_world, nav_grid, GRID_DIR_TO_FACING, false, grid_cell_at)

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


## NPC grid cell -> world position (an NPC stands in the middle of its cell).
func _cell_to_world(cell: Vector2i) -> Vector2:
	return grid_cell_center(cell)


# ---- world grid API ----

func grid_cell_at(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / CELL_SIZE), floori(world_pos.y / CELL_SIZE))


func grid_cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE


func grid_cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var origin := Vector2(cell) * CELL_SIZE
	return PackedVector2Array([origin, origin + Vector2(CELL_SIZE, 0), origin + Vector2(CELL_SIZE, CELL_SIZE), origin + Vector2(0, CELL_SIZE)])


func grid_cell_is_floor(cell: Vector2i) -> bool:
	return arena.floor_cells.has(cell)


func grid_is_isometric() -> bool:
	return false


func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	if nav_grid != null and nav_grid.is_in_boundsv(cell):
		nav_grid.set_point_solid(cell, blocked or not grid_cell_is_floor(cell))
