class_name ItemDrops
extends RefCounted
## Throwing items out of the inventory into the world (Q on the active
## hotbar slot). The item lands a little way in front of the player; if that
## spot is inside a wall it goes down at the player's feet instead, and
## can't be re-collected until the player has stepped off it (otherwise it
## would jump straight back into the bag). Keeps the dropped stack's origin
## tag (Inventory.get_tag()) so re-collecting it doesn't lose track of where
## it came from.

const DROP_DISTANCE := 48.0
const FALLBACK_DISTANCE := 30.0
const WALL_MASK := 1  # physics layer walls/tiles live on


## Drops one item (or the whole stack, `whole_stack`) from inventory `slot`.
## Returns false if there was nothing to drop or no living player to drop it.
static func drop_from_slot(slot: int, whole_stack: bool = false) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var player := tree.get_first_node_in_group("player") as Node2D
	if player == null or not player.has_method("get_facing_vector") or player.get_health().is_dead():
		return false
	var item := Inventory.get_item(slot)
	if item == null:
		return false

	var facing: Vector2 = player.get_facing_vector().normalized()
	var drop_pos := player.global_position
	var clear_of_player := false
	for distance in [DROP_DISTANCE, FALLBACK_DISTANCE]:
		var candidate: Vector2 = player.global_position + facing * distance
		if _is_free(player, candidate):
			drop_pos = candidate
			clear_of_player = distance == DROP_DISTANCE
			break

	var tag := Inventory.get_tag(slot)  # read before remove_at, which clears it once the slot empties
	var count := Inventory.get_count(slot) if whole_stack else 1
	var removed := Inventory.remove_at(slot, count)
	ItemPickup.spawn_dropped(player.get_parent(), item, removed, drop_pos, not clear_of_player, tag)
	return true


## No wall/tile at `point`?
static func _is_free(player: Node2D, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = WALL_MASK
	return player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()
