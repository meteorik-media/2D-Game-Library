class_name RoomLayout
extends RefCounted
## The rooms of both worlds, as one shared layout in ROOM coordinates:
## u = cells east of the main room's west edge, v = cells north of its south
## edge (main room: u, v in 0..MAIN_SIZE-1). Each world maps (u, v) onto its own
## grid -- Top-Down through topdown_cell(), Isometric through the axes it
## discovers from its TileSet -- so the two always match cell for cell.
##
##                       north room (loot)
##                          u 0..9, v 14..19 (Isometric: 11..16)
##                               |  doorway (u 4-5, v 10..13; Isometric: v 10)
## west room (arcade) ---- doorway ---- main room -----+---- doorway (u 10..11, v 4-5) ---- east room (shop)
## u -8..-3, v 0..9        (v 4-5,       u, v 0..9                                            u 12..17, v 0..9 (Iso: 11..16)
## (Iso: -7..-2)            u -2..-1;             |
##                          Iso: u -1)      doorway (u 4-5, v -4..-1; Isometric: v -1)
##                                                 |
##                                          south room (menu)
##                                          u 0..9, v -10..-5 (Isometric: -7..-2)
##
## Walls aren't listed: they are the solid mass around the floors, and the two
## worlds deliberately build them differently (they are different by nature):
##   Top-Down (thick = true)   Stardew style: a wall the camera looks at
##                             head-on -- north OR south, both "horizontal"
##                             bands on screen -- is a 1-cell roof over
##                             FACE_ROWS cells of face, so it reads as a real
##                             wall; a wall seen edge-on -- east/west, the
##                             "vertical" bands -- stays a plain SIDE_THICKNESS
##                             (2) cells, no face needed.
##   Isometric (thick = false) simple one-cell-thick walls; the rooms sit one
##                             wall apart (THIN_START).
## Doorways are just floor cells running through that mass. Every function
## takes `thick` (default true: Top-Down); the isometric world passes false.

const MAIN_SIZE := 10
const ANNEX_DEPTH := 6
const DOOR_CELLS: Array[int] = [4, 5]

## Top-Down wall thickness: north AND south (walls the camera looks at
## head-on) = roof (1) + face (FACE_ROWS); east / west (seen edge-on) = SIDE.
const FACE_ROWS := 3
const NORTH_THICKNESS := 1 + FACE_ROWS
const SIDE_THICKNESS := 2

## First row of the north room / first column of the east room (one wall past
## the main room), Top-Down; and the isometric equivalent (one-cell walls).
const NORTH_START := MAIN_SIZE + NORTH_THICKNESS
const EAST_START := MAIN_SIZE + SIDE_THICKNESS
const THIN_START := MAIN_SIZE + 1


static func north_start(thick: bool = true) -> int:
	return NORTH_START if thick else THIN_START


static func east_start(thick: bool = true) -> int:
	return EAST_START if thick else THIN_START


## Nearest column of the west room (the one bordering its wall): mirrors
## east_start() across the main room's west edge (u = 0), so the wall sits at
## u = -1..-side_thickness and the room starts one cell further out.
static func west_start(thick: bool = true) -> int:
	return -(east_start(thick) - MAIN_SIZE) - 1


## Nearest row of the south room (the one bordering its wall): mirrors
## north_start() across the main room's south edge (v = 0) -- NOT west_start()
## (a wall the camera looks straight at head-on -- north OR south,
## both "horizontal" bands on screen -- needs the roof+face treatment to read
## as a real vertical wall face, same as the north wall already gets; only
## a wall seen edge-on -- east/west, the "vertical" bands on screen -- stays
## the plain thin SIDE_THICKNESS). See wall_cells() below, which is what
## actually applies this per cell.
static func south_start(thick: bool = true) -> int:
	return -(NORTH_THICKNESS if thick else 1) - 1


## A notch straight through the west room's OWN back wall -- not a passage to
## anywhere (the Coliseo it leads to is a separate scene, reached by
## teleport, not a walk), just a real gap in the wall mass so the door
## standing there reads as a doorway (breaks the wall silhouette) instead of
## sitting flush against a solid wall -- which in Isometric, seen from this
## angle, doesn't otherwise read as an opening at all. 2 cells wide, same as
## DOOR_CELLS/every other doorway: a 1-wide gap is exactly the player's own
## 32px collision box, and lands them flush against the flanking walls with
## no room to correct -- Godot's collision margin then reads that as blocked
## instead of a clean pass-through (found by actually walking into it).
static func arcade_door_cells(thick: bool = true) -> Array[Vector2i]:
	var u := west_start(thick) - ANNEX_DEPTH
	var cells: Array[Vector2i] = []
	for row in DOOR_CELLS:
		cells.append(Vector2i(u, row))
	return cells


## Every floor cell, keyed Vector2i(u, v) -> true.
static func floor_cells(thick: bool = true) -> Dictionary:
	var north := north_start(thick)
	var east := east_start(thick)
	var west := west_start(thick)
	var south := south_start(thick)
	var cells := {}
	for u in MAIN_SIZE:
		for v in MAIN_SIZE:
			cells[Vector2i(u, v)] = true
	for u in MAIN_SIZE:  # north room
		for v in range(north, north + ANNEX_DEPTH):
			cells[Vector2i(u, v)] = true
	for u in range(east, east + ANNEX_DEPTH):  # east room
		for v in MAIN_SIZE:
			cells[Vector2i(u, v)] = true
	for u in range(west - ANNEX_DEPTH + 1, west + 1):  # west room (arcade)
		for v in MAIN_SIZE:
			cells[Vector2i(u, v)] = true
	for u in MAIN_SIZE:  # south room (menu)
		for v in range(south - ANNEX_DEPTH + 1, south + 1):
			cells[Vector2i(u, v)] = true
	for cell in arcade_door_cells(thick):  # cosmetic notch, see arcade_door_cells()
		cells[cell] = true
	for door in DOOR_CELLS:  # doorways through the shared walls
		for v in range(MAIN_SIZE, north):
			cells[Vector2i(door, v)] = true
		for v in range(south + 1, 0):
			cells[Vector2i(door, v)] = true
		for u in range(MAIN_SIZE, east):
			cells[Vector2i(u, door)] = true
		for u in range(west + 1, 0):
			cells[Vector2i(u, door)] = true
	return cells


## Every wall cell for `floor` (from floor_cells(thick)): each floor cell claims
## the surrounding cells within the wall thickness (sides and corners included).
## du (east/west) always gets the plain SIDE_THICKNESS -- those walls are seen
## edge-on, so thin is fine; dv (north/south) always gets the taller
## NORTH_THICKNESS (roof+face) both ways, since both are walls the camera
## looks at head-on (see south_start()'s own doc comment for why this isn't
## split thick-north/thin-south the way east/west vs. north/south is).
static func wall_cells(floor: Dictionary, thick: bool = true) -> Dictionary:
	var side := SIDE_THICKNESS if thick else 1
	var north := NORTH_THICKNESS if thick else 1
	var walls := {}
	for cell: Vector2i in floor:
		for du in range(-side, side + 1):
			for dv in range(-north, north + 1):
				var neighbour := cell + Vector2i(du, dv)
				if not floor.has(neighbour):
					walls[neighbour] = true
	return walls


## A spot in a room -> room coordinates (u, v): `a` cells east of the room's west
## floor edge, `b` cells north of its south floor edge. `area` is "main", "north",
## "east", "west" or "south". Lets shared content (NPC schedules) say "east room,
## 2 across, 3 up" and each world find the right cell for its own layout.
static func room_uv(area: String, a: int, b: int, thick: bool = true) -> Vector2i:
	match area:
		"north":
			return Vector2i(a, north_start(thick) + b)
		"east":
			return Vector2i(east_start(thick) + a, b)
		"west":
			return Vector2i(west_start(thick) - ANNEX_DEPTH + 1 + a, b)
		"south":
			return Vector2i(a, south_start(thick) - ANNEX_DEPTH + 1 + b)
	return Vector2i(a, b)


## Smallest Rect2i containing every cell in `cells`.
static func bounds(cells: Dictionary) -> Rect2i:
	var low := Vector2i(1 << 30, 1 << 30)
	var high := Vector2i(-(1 << 30), -(1 << 30))
	for cell: Vector2i in cells:
		low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
		high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
	return Rect2i(low, high - low + Vector2i.ONE)


## Which area a floor cell is in: "main", "north", "east", "west" or "south".
static func area_of(cell: Vector2i, thick: bool = true) -> String:
	if cell.y >= north_start(thick):
		return "north"
	if cell.x >= east_start(thick):
		return "east"
	if cell.x <= west_start(thick):
		return "west"
	if cell.y <= south_start(thick):
		return "south"
	return "main"


## Top-Down's grid: x = u, y counts DOWN the screen, so north (v) is -y and the
## main room sits at cells 0..9 like it always did.
static func topdown_cell(u: int, v: int) -> Vector2i:
	return Vector2i(u, MAIN_SIZE - 1 - v)


static func topdown_uv(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x, MAIN_SIZE - 1 - cell.y)
