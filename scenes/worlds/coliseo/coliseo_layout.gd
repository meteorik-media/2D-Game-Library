class_name ColiseoLayout
extends RefCounted
## A small standalone walled arena for wave-survival combat -- disconnected
## from RoomLayout's hub rooms, reached only through a TeleportDoor, so it
## lives in its own coordinate space starting at (0, 0): u, v in 0..SIZE-1,
## a doorway centred in the south wall (v = -1).

const SIZE := 16
const DOOR_COLUMN := SIZE / 2


## Every floor cell (the arena itself plus the door gap), keyed Vector2i(u, v) -> true.
static func floor_cells() -> Dictionary:
	var cells := {}
	for u in SIZE:
		for v in SIZE:
			cells[Vector2i(u, v)] = true
	for cell in door_cells():
		cells[cell] = true
	return cells


## Every wall cell: one cell thick, all the way around the floor.
static func wall_cells(floor: Dictionary) -> Dictionary:
	var walls := {}
	for cell: Vector2i in floor:
		for du in range(-1, 2):
			for dv in range(-1, 2):
				var neighbour := cell + Vector2i(du, dv)
				if not floor.has(neighbour):
					walls[neighbour] = true
	return walls


## The gap in the south wall -- 2 cells wide (see RoomLayout.arcade_door_cells()
## for why: a 1-wide gap is exactly the player's own collision box and jams
## against the flanking walls with no room to correct).
static func door_cells() -> Array[Vector2i]:
	return [Vector2i(DOOR_COLUMN, -1), Vector2i(DOOR_COLUMN + 1, -1)]


## Where the TeleportDoor itself stands -- the first door cell.
static func door_cell() -> Vector2i:
	return door_cells()[0]


## Where the player arrives from the hub -- 2 cells clear of the door (see
## TeleportDoor.RADIUS: 1 cell isn't enough room to not immediately re-trigger it).
static func entrance_cell() -> Vector2i:
	return Vector2i(DOOR_COLUMN, 1)


## Floor cells free to spawn a mob on (everything except the entrance, so
## nothing spawns on top of the player as they walk in).
static func spawn_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var entrance := entrance_cell()
	for u in SIZE:
		for v in SIZE:
			var cell := Vector2i(u, v)
			if cell != entrance:
				cells.append(cell)
	return cells
