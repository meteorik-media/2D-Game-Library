class_name NorthRoomLoot
extends RefCounted
## What's in the north (collection) room, shared by both worlds so they always
## match: items lying on the floor, and mobs that drop items when defeated.
## Positions are in ROOM coordinates -- `across` = cells east of the room's
## west wall (0..9), `depth` = cells north of the doorway wall (0..5) -- and
## each world turns those into its own world/grid positions (square grid for
## Top-Down, the diamond grid for Isometric).

const NPC_SCENE := preload("res://scenes/npc/npc.tscn")

## [item id, count, across, depth]
const LOOT: Array = [
	[&"health_potion", 2, 1, 4],
	[&"health_potion", 1, 3, 1],
	[&"apple", 3, 5, 3],
	[&"apple", 2, 8, 4],
	[&"rusty_key", 1, 8, 1],
	[&"stone", 10, 1, 1],
	[&"wood", 10, 7, 4],
	[&"wooden_sword", 1, 6, 5],
	[&"wooden_pickaxe", 1, 3, 5],
	[&"wood_block", 10, 4, 0],
	[&"stone_block", 10, 4, 1],
	[&"wooden_table", 2, 6, 0],
	[&"leather_cap", 1, 0, 3],
	[&"cloth_tunic", 1, 2, 3],
	[&"leather_boots", 1, 9, 3],
	[&"copper_ring", 1, 9, 5],
	[&"lucky_amulet", 1, 7, 2],
]

## Hostile mobs, patrolling between two room positions. `drops` is an NPC drop
## table: [item id, min count, max count, chance 0..1] per entry.
const MOBS: Array = [
	{
		"tint": Color(0.45, 0.9, 0.4),
		"from": Vector2i(2, 2), "to": Vector2i(7, 2),
		"drops": [[&"apple", 1, 2, 0.7], [&"stone", 1, 3, 1.0]],
	},
	{
		"tint": Color(0.8, 0.45, 1.0),
		"from": Vector2i(2, 4), "to": Vector2i(7, 4),
		"drops": [[&"health_potion", 1, 1, 0.6], [&"rusty_key", 1, 1, 0.2]],
	},
]


## Spawns every loot pickup into `parent`. `to_world` is a Callable
## (across: int, depth: int) -> Vector2.
static func spawn(parent: Node, to_world: Callable) -> void:
	for i in LOOT.size():
		var entry: Array = LOOT[i]
		var item := ItemDb.get_item(entry[0])
		if item != null:
			ItemPickup.spawn(parent, item, entry[1], to_world.call(entry[2], entry[3]), "Pickup_%d" % (i + 1), Inventory.TAG_LOOTED)


## Spawns the mobs into `parent`, patrolling on `nav_grid` (which must cover
## the north room). `cell_of` is a Callable (across: int, depth: int) ->
## Vector2i giving the grid cell for a room position; the rest is what
## NPC.configure_at_cells() needs. Named NorthMob_1.. (the save key).
static func spawn_mobs(parent: Node, player: Node, cell_of: Callable, cell_to_world: Callable,
		nav_grid: AStarGrid2D, dir_map: Dictionary, isometric: bool) -> void:
	for i in MOBS.size():
		var mob: Dictionary = MOBS[i]
		var npc: NPC = NPC_SCENE.instantiate()
		npc.name = "NorthMob_%d" % (i + 1)
		npc.npc_type = NPC.NPCType.HOSTILE
		npc.drop_table = mob["drops"]
		var sprite: CharacterSprite = npc.get_node("Sprite")
		sprite.tint = mob["tint"]
		sprite.is_isometric = isometric
		parent.add_child(npc)
		var from: Vector2i = mob["from"]
		var to: Vector2i = mob["to"]
		npc.configure_at_cells(cell_to_world, cell_of.call(from.x, from.y), cell_of.call(to.x, to.y), nav_grid, dir_map)
		npc.player_range_changed.connect(player.set_nearby_npc)
