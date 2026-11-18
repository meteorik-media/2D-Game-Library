extends Node2D
## Bare textureless top-down sandbox — chosen from ChooseWorldTypeScreen, for
## prototyping mechanics before any art exists. See
## scenes/worlds/isometric_world/ for the isometric equivalent. Both build the
## same rooms (see RoomLayout): the main 10x10 room, a loot room to the north
## and an empty room to the east (for a future shop), joined by doorways, on
## the same cell grid.
##
## World grid API (also implemented by the isometric world, used by placeables
## and the devtools grid): grid_cell_at / grid_cell_center / grid_cell_polygon /
## grid_cell_is_floor / grid_is_isometric / grid_cell_to_uv / grid_uv_to_cell.

const CELL_SIZE := 32.0
const ROOM_CELLS := RoomLayout.MAIN_SIZE
const CAMERA_MARGIN := 200.0

## Grid deltas ARE screen directions here (no projection to untangle, unlike
## isometric_world.gd's _classify_axes()).
const GRID_DIR_TO_FACING := {
	Vector2i(0, -1): "north",
	Vector2i(0, 1): "south",
	Vector2i(-1, 0): "west",
	Vector2i(1, 0): "east",
}

@onready var camera: Camera2D = $Player/Camera2D
@onready var player: Player = $Player
@onready var hostile_npc: NPC = $HostileNPC
@onready var rooms: TopdownFloor = $Rooms

## Every NPC paths on this one grid: walls and placed objects are solid.
var nav_grid: AStarGrid2D
var _coliseo_return_cell: Vector2i


func _ready() -> void:
	var bounds := rooms.world_bounds()  # Rooms._ready() has run: children are ready first
	camera.limit_left = int(bounds.position.x - CAMERA_MARGIN)
	camera.limit_top = int(bounds.position.y - CAMERA_MARGIN)
	camera.limit_right = int(bounds.end.x + CAMERA_MARGIN)
	camera.limit_bottom = int(bounds.end.y + CAMERA_MARGIN)

	player.global_position = grid_cell_center(Vector2i(ROOM_CELLS / 2, ROOM_CELLS / 2))

	nav_grid = WorldNpcs.build_nav_grid(rooms.floor_cells.keys())

	# The orange NPC (shop <-> main room), the yellow follower and the shop vendor.
	WorldNpcs.setup(self, player, nav_grid, _cell_to_world, GRID_DIR_TO_FACING, false)

	# HostileNPC's npc_type/tint are set in the .tscn (matches how the
	# Sprite's own tint override already works there) -- only the patrol
	# route and hitbox wiring need doing here.
	hostile_npc.configure_at_cells(_cell_to_world, Vector2i(3, 8), Vector2i(6, 8), nav_grid, GRID_DIR_TO_FACING)
	hostile_npc.player_range_changed.connect(player.set_nearby_npc)

	NorthRoomLoot.spawn(self, _north_room_position)
	NorthRoomLoot.spawn_mobs(self, player, _north_room_cell, _cell_to_world, nav_grid, GRID_DIR_TO_FACING, false)

	# The arcade room's back door to the Coliseo (wave-survival combat room),
	# standing in the cosmetic notch carved through the room's own back wall
	# (see RoomLayout.arcade_door_cell()) so it reads as a doorway.
	# 2 cells clear of the door itself -- see TeleportDoor.RADIUS.
	var arcade_door_uv := RoomLayout.arcade_door_cells()[0]
	_coliseo_return_cell = room_cell("west", 1, 4)
	TeleportDoor.spawn(self, grid_cell_center(RoomLayout.topdown_cell(arcade_door_uv.x, arcade_door_uv.y)), _enter_coliseo)

	# The 6 planned machines, 3 a side flanking the walkway (row 4-5) between
	# the main-room door and the Coliseo door -- see ArcadeMachines.LAYOUT.
	ArcadeMachines.spawn_all(self, room_cell)

	# The Workbench, standing in the shop room -- see ShopFixtures.LAYOUT.
	ShopFixtures.spawn_all(self, room_cell)

	# The south room's own fixtures (just a bed skeleton for now) -- see
	# SouthRoomFurniture.LAYOUT.
	SouthRoomFurniture.spawn_all(self, room_cell)


func _enter_coliseo() -> void:
	Teleport.go(self, "res://scenes/worlds/coliseo/coliseo_topdown.tscn", grid_cell_center(_coliseo_return_cell))


## NPC grid cell -> world position (an NPC stands in the middle of its cell).
func _cell_to_world(cell: Vector2i) -> Vector2:
	return grid_cell_center(cell)


## Loot-room coordinates (`across` cells east of the west wall, `depth` cells
## north of the doorway wall) -> the grid cell.
func _north_room_cell(across: int, depth: int) -> Vector2i:
	return RoomLayout.topdown_cell(across, RoomLayout.NORTH_START + depth)


## Loot-room coordinates (see NorthRoomLoot) -> world position of the cell's centre.
func _north_room_position(across: int, depth: int) -> Vector2:
	return grid_cell_center(_north_room_cell(across, depth))


# ---- world grid API ----

func grid_cell_at(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / CELL_SIZE), floori(world_pos.y / CELL_SIZE))


func grid_cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE


func grid_cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var origin := Vector2(cell) * CELL_SIZE
	return PackedVector2Array([origin, origin + Vector2(CELL_SIZE, 0), origin + Vector2(CELL_SIZE, CELL_SIZE), origin + Vector2(0, CELL_SIZE)])


## Is this cell room floor (not wall, not outside)?
func grid_cell_is_floor(cell: Vector2i) -> bool:
	return rooms.floor_cells.has(cell)


func grid_is_isometric() -> bool:
	return false


## Grid cell -> RoomLayout's own (u, v) room coordinates -- see MinimapScreen,
## which is the only thing that needs to go the other direction from
## room_cell()'s (area, across, up) -> cell.
func grid_cell_to_uv(cell: Vector2i) -> Vector2i:
	return RoomLayout.topdown_uv(cell)


## RoomLayout (u, v) -> grid cell -- the inverse of grid_cell_to_uv(); what
## MinimapScreen's fast travel needs to turn a room spot into somewhere to stand.
func grid_uv_to_cell(uv: Vector2i) -> Vector2i:
	return RoomLayout.topdown_cell(uv.x, uv.y)


## A spot in a room ("main" / "north" / "east", cells across, cells up) -> grid cell.
func room_cell(area: String, across: int, up: int) -> Vector2i:
	var uv := RoomLayout.room_uv(area, across, up)
	return RoomLayout.topdown_cell(uv.x, uv.y)


## Placed objects call this so every NPC's pathfinding walks around them.
func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	if nav_grid != null and nav_grid.is_in_boundsv(cell):
		nav_grid.set_point_solid(cell, blocked or not grid_cell_is_floor(cell))
