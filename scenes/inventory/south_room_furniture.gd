class_name SouthRoomFurniture
extends RefCounted
## Fixtures that live in the south room (a menu room -- an achievements
## pedestal, a minimap pedestal, and a bed, plus room for whatever cozy/homey
## furniture tests land there later), shared by both worlds so it always
## matches -- mirrors ShopFixtures/ArcadeMachines.
##
## The bed (Interact opens a sleep confirmation that skips to the next day
## and autosaves -- see PlacedObject.interact()'s own `sleeps` branch) landed
## first, as a skeleton of the room, ahead of the achievements/minimap
## systems the other two pedestals would need to front, since neither
## existed yet at the time. The achievements pedestal (Interact opens
## AchievementsScreen -- Item.opens_achievements) landed once Achievements
## itself did, and the minimap pedestal (Interact opens MinimapScreen --
## Item.opens_minimap) once Minimap did.
##
## A sittable chair (Item.sittable, see SeatedState) sits beside the bed's
## headboard end, the first of the "cozy/homey furniture" the room was left
## space for.
##
## Also the project's first non-1x1 placeable (Item.size (1, 2)):
## PlacedObject.cells_for() resolves both cells from the anchor + size, same
## as any future multi-cell fixture would.

## [item id, across, up, (optional) facing] -- room coordinates, same convention as
## ShopFixtures.LAYOUT: across the room's own 10-wide floor, clear of the
## doorway (v 4-5 in room-local terms, here u 4-5 since south's own "across"
## axis is the room's u). `up` is a fixture's own "back" end (the bed's
## HEADBOARD, for instance) -- it extends toward higher `up` (see
## Item.size's y component). The 2 pedestals sit at the SAME depth as the
## bed (up 2), symmetric across the doorway on the west/east walls (across 1
## and 8) -- achievements west, minimap directly opposite it east.
const LAYOUT: Array = [
	[&"bed", 2, 2],
	[&"achievements_pedestal", 1, 2],
	[&"minimap_pedestal", 8, 2],
	[&"chair", 3, 2, Vector2i(1, 0)],
]


## Spawns every fixture as a fixture into `parent`. `room_cell` is a Callable
## (area: String, across: int, up: int) -> Vector2i, same signature as each
## world's own room_cell().
static func spawn_all(parent: Node, room_cell: Callable) -> void:
	for entry: Array in LAYOUT:
		var item := ItemDb.get_item(entry[0])
		if item == null:
			continue
		var cells := PlacedObject.cells_for(room_cell, "south", entry[1], entry[2], item.size)
		var facing_delta := Vector2i.ZERO
		if entry.size() > 3:  # facing is given in room coordinates (across, up) -> world cell delta
			var facing: Vector2i = entry[3]
			facing_delta = room_cell.call("south", entry[1] + facing.x, entry[2] + facing.y) - room_cell.call("south", entry[1], entry[2])
		PlacedObject.spawn(parent, item, cells[0], true, cells.slice(1), facing_delta)
