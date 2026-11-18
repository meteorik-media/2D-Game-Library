extends Node2D
## Isometric equivalent of scenes/worlds/topdown_world/ — the same rooms (see
## RoomLayout: main 10x10 room, loot room north, empty room east), built on an
## isometric TileSet (64x32 diamond tiles) instead of flat rectangles. The player
## moves freely (continuous, vector-summed WASD) like in Top-Down, just
## projected onto the diamond's own screen-diagonal axes instead of straight
## up/down/left/right — see iso_player_mover.gd. The NPC still steps
## cell-by-cell (see scenes/npc/grid_actor.gd).
##
## Rooms are laid out in ROOM coordinates -- u cells east of the main room's
## west edge, v cells north of its south edge -- and turned into grid cells
## through the axes _classify_axes() finds, so "north"/"east" stay right
## whatever the TileSet's projection is.
##
## Walls are simple one-cell-wide pillars standing ON their cell, TWO cube-heights
## tall (a placed block is one): the wall tile's base diamond is the grid cell and
## its body rises UP from it. Unlike Top-Down's thick Stardew walls, Isometric
## keeps one-cell walls (see RoomLayout's `thick`).
##
## World grid API (also implemented by the Top-Down world, used by placeables
## and the devtools grid): grid_cell_at / grid_cell_center / grid_cell_polygon /
## grid_cell_is_floor / grid_is_isometric / grid_cell_to_uv / grid_uv_to_cell.

const ROOM_CELLS := RoomLayout.MAIN_SIZE
const NORTH_ROOM_DEPTH := RoomLayout.ANNEX_DEPTH
const FLOOR_SOURCE_ID := 0
const WALL_SOURCE_ID := 1
const CAMERA_MARGIN := 200.0

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $WallLayer
@onready var player: IsoPlayerMover = $Player
@onready var hostile_npc: NPC = $HostileNPC
@onready var camera: Camera2D = $Player/Camera2D

## Every NPC paths on this one grid: walls and placed objects are solid.
var nav_grid: AStarGrid2D
var _coliseo_return_cell: Vector2i

var _sw_cell: Vector2i  # grid cell at room coordinates u = 0, v = 0
var _east_delta: Vector2i
var _north_delta: Vector2i
var _wall_cells := {}  # room coordinates (u, v) of every wall


func _ready() -> void:
	# The root is y-sorted and this layer sits at y = 0, so without this anything
	# north of y = 0 (much of the loot room) would draw UNDER the floor.
	floor_layer.z_index = -1

	var axes := _classify_axes()
	_east_delta = axes["east"]["grid_delta"]
	_north_delta = axes["north"]["grid_delta"]
	_sw_cell = _find_sw_cell()
	_build_rooms()

	player.global_position = floor_layer.map_to_local(Vector2i(ROOM_CELLS / 2, ROOM_CELLS / 2))
	player.set_iso_axes(axes["north"]["screen_dir"], axes["east"]["screen_dir"])

	var grid_dir_to_facing := {}
	for direction in axes:
		grid_dir_to_facing[axes[direction]["grid_delta"]] = direction

	var floor_cells: Array[Vector2i] = []
	for uv: Vector2i in RoomLayout.floor_cells(false):
		floor_cells.append(_uv_to_cell(uv.x, uv.y))
	nav_grid = WorldNpcs.build_nav_grid(floor_cells)

	# The orange NPC (shop <-> main room), the yellow follower and the shop vendor.
	WorldNpcs.setup(self, player, nav_grid, floor_layer.map_to_local, grid_dir_to_facing, true)

	# HostileNPC's npc_type/tint are set in the .tscn (matches how the
	# Sprite's own is_isometric/tint overrides already work there) -- only
	# the patrol route and hitbox wiring need doing here.
	hostile_npc.configure_at_cells(floor_layer.map_to_local, Vector2i(3, 6), Vector2i(6, 6), nav_grid, grid_dir_to_facing)
	hostile_npc.player_range_changed.connect(player.set_nearby_npc)

	NorthRoomLoot.spawn(self, _north_room_position)
	NorthRoomLoot.spawn_mobs(self, player, _north_room_cell, floor_layer.map_to_local, nav_grid, grid_dir_to_facing, true)

	# The arcade room's back door to the Coliseo (wave-survival combat room),
	# standing in the cosmetic notch carved through the room's own back wall
	# (see RoomLayout.arcade_door_cell()) so it reads as a doorway -- in
	# Isometric especially, a door flush against a solid wall doesn't read as
	# an opening at all from this angle.
	# 2 cells clear of the door itself -- see TeleportDoor.RADIUS.
	var arcade_door_uv := RoomLayout.arcade_door_cells(false)[0]
	_coliseo_return_cell = room_cell("west", 1, 4)
	TeleportDoor.spawn(self, grid_cell_center(_uv_to_cell(arcade_door_uv.x, arcade_door_uv.y)), _enter_coliseo)

	# The 6 planned machines, 3 a side flanking the walkway (row 4-5) between
	# the main-room door and the Coliseo door -- see ArcadeMachines.LAYOUT.
	ArcadeMachines.spawn_all(self, room_cell)

	# The Workbench, standing in the shop room -- see ShopFixtures.LAYOUT.
	ShopFixtures.spawn_all(self, room_cell)

	# The south room's own fixtures (just a bed skeleton for now) -- see
	# SouthRoomFurniture.LAYOUT.
	SouthRoomFurniture.spawn_all(self, room_cell)

	_configure_camera()


func _enter_coliseo() -> void:
	Teleport.go(self, "res://scenes/worlds/coliseo/coliseo_isometric.tscn", grid_cell_center(_coliseo_return_cell))


## The grid cell for room coordinates (u east of the west wall, v north of the
## south wall).
func _uv_to_cell(u: int, v: int) -> Vector2i:
	return _sw_cell + _east_delta * u + _north_delta * v


## The room's south-west corner cell: the end of each axis the deltas walk away from.
func _find_sw_cell() -> Vector2i:
	var cell := Vector2i.ZERO
	for axis in 2:
		var direction := _east_delta[axis] + _north_delta[axis]  # exactly one delta uses each axis
		cell[axis] = 0 if direction > 0 else ROOM_CELLS - 1
	return cell


## Floor tiles for every RoomLayout floor cell, wall tiles for every wall cell.
func _build_rooms() -> void:
	var floors := RoomLayout.floor_cells(false)
	_wall_cells = RoomLayout.wall_cells(floors, false)
	for uv: Vector2i in floors:
		floor_layer.set_cell(_uv_to_cell(uv.x, uv.y), FLOOR_SOURCE_ID, Vector2i.ZERO)
	for uv: Vector2i in _wall_cells:
		wall_layer.set_cell(_uv_to_cell(uv.x, uv.y), WALL_SOURCE_ID, Vector2i.ZERO)


## Loot-room coordinates (`across` cells east of the west wall, `depth` cells
## north of the doorway wall) -> grid cell.
func _north_room_cell(across: int, depth: int) -> Vector2i:
	return _uv_to_cell(across, RoomLayout.THIN_START + depth)


## Loot-room coordinates (see NorthRoomLoot) -> world position.
func _north_room_position(across: int, depth: int) -> Vector2:
	return grid_cell_center(_north_room_cell(across, depth))


# ---- world grid API ----

func grid_cell_at(world_pos: Vector2) -> Vector2i:
	return floor_layer.local_to_map(floor_layer.to_local(world_pos))


func grid_cell_center(cell: Vector2i) -> Vector2:
	return floor_layer.to_global(floor_layer.map_to_local(cell))


## The cell's diamond outline in global coords.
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


## Is this cell room floor (not wall, not outside)?
func grid_cell_is_floor(cell: Vector2i) -> bool:
	return floor_layer.get_cell_source_id(cell) != -1 and wall_layer.get_cell_source_id(cell) == -1


func grid_is_isometric() -> bool:
	return true


## Grid cell -> RoomLayout's own (u, v) room coordinates -- the inverse of
## _uv_to_cell(): _east_delta/_north_delta are always orthogonal grid-aligned
## unit vectors (see _classify_axes()), so dotting the offset from `_sw_cell`
## against each one just reads back its own (u, v) component. See MinimapScreen.
func grid_cell_to_uv(cell: Vector2i) -> Vector2i:
	var diff := cell - _sw_cell
	return Vector2i(diff.x * _east_delta.x + diff.y * _east_delta.y, diff.x * _north_delta.x + diff.y * _north_delta.y)


## RoomLayout (u, v) -> grid cell -- the public face of _uv_to_cell(), the
## inverse of grid_cell_to_uv(). See MinimapScreen's fast travel.
func grid_uv_to_cell(uv: Vector2i) -> Vector2i:
	return _uv_to_cell(uv.x, uv.y)


## Devtools grid contract (see DevToolsOverlay): the cells to label, and each
## cell's outline -- so the grid overlay matches this room's isometric tiles
## instead of the default square top-down grid.
func devtools_grid_cells() -> Rect2i:
	var cells := _wall_cell_bounds()
	return Rect2i(cells.position - Vector2i(3, 3), cells.size + Vector2i(7, 7))


func devtools_cell_polygon(cell: Vector2i) -> PackedVector2Array:
	return grid_cell_polygon(cell)


## Grid-space bounding box of every wall tile.
func _wall_cell_bounds() -> Rect2i:
	var cells := {}
	for uv: Vector2i in _wall_cells:
		cells[_uv_to_cell(uv.x, uv.y)] = true
	return RoomLayout.bounds(cells)


## A spot in a room ("main" / "north" / "east", cells across, cells up) -> grid cell.
func room_cell(area: String, across: int, up: int) -> Vector2i:
	var uv := RoomLayout.room_uv(area, across, up, false)
	return _uv_to_cell(uv.x, uv.y)


## Placed objects call this so every NPC's pathfinding walks around them.
func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	if nav_grid != null and nav_grid.is_in_boundsv(cell):
		nav_grid.set_point_solid(cell, blocked or not grid_cell_is_floor(cell))


## Figures out, from the TileSet's actual isometric projection, which
## SCREEN direction each raw grid delta (+X/-X/+Y/-Y) lands in — rather than
## assuming Godot's tile_layout sign convention. North/south/east/west are
## named by where they land on screen: north = top-left, south =
## bottom-right, west = bottom-left, east = top-right (the diamond room's
## diagonal axes). Returns direction -> {screen_dir: normalized Vector2 (for
## IsoPlayerMover's continuous movement), grid_delta: Vector2i (for NPC's
## grid-stepped facing)}.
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
## smallest rect containing every wall tile (all rooms) instead of computing it
## from ROOM_CELLS directly. Walls rise above their cell, hence the extra room on top.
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
