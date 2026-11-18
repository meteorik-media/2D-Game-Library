class_name ShopFixtures
extends RefCounted
## Fixtures that live in the shop (east room), shared by both worlds so it
## always matches -- mirrors ArcadeMachines (west room). Just the Workbench
## for now (see CraftingScreen); a second vendor NPC with its own stock list
## is still just a TODO, not built yet.

## [item id, across, up] -- room coordinates, same convention as
## WorldNpcs.VENDOR_SPOT (east, 4, 7): 2 cells clear of the vendor, well away
## from the room's own doorway (v 4-5).
const LAYOUT: Array = [
	[&"workbench", 2, 7],
]


## Spawns every fixture as a fixture into `parent`. `room_cell` is a Callable
## (area: String, across: int, up: int) -> Vector2i, same signature as each
## world's own room_cell().
static func spawn_all(parent: Node, room_cell: Callable) -> void:
	for entry: Array in LAYOUT:
		var item := ItemDb.get_item(entry[0])
		if item != null:
			PlacedObject.spawn(parent, item, room_cell.call("east", entry[1], entry[2]), true)
