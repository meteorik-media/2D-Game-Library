class_name ArcadeMachines
extends RefCounted
## The 6 planned arcade machines, shared by both worlds so the west room
## always matches: one Item per minigame (see MinigameLauncher.MINIGAMES),
## laid out 3 a side flanking the room's walkway (room coordinates row 4-5,
## the doorway to the main room and, further west, the Coliseo's own door --
## see RoomLayout). Positions are ROOM coordinates ("west", across, up), same
## convention as room_uv()/room_cell().

## [item id, across, up]
const LAYOUT: Array = [
	[&"arcade_shooter", 1, 1],
	[&"arcade_match3", 3, 1],
	[&"arcade_tower_defense", 5, 1],
	[&"arcade_runner", 1, 8],
	[&"arcade_card_battler", 3, 8],
	[&"arcade_clash", 5, 8],
]


## Spawns every machine as a fixture into `parent`. `room_cell` is a Callable
## (area: String, across: int, up: int) -> Vector2i, same signature as each
## world's own room_cell().
static func spawn_all(parent: Node, room_cell: Callable) -> void:
	for entry: Array in LAYOUT:
		var item := ItemDb.get_item(entry[0])
		if item != null:
			PlacedObject.spawn(parent, item, room_cell.call("west", entry[1], entry[2]), true)
