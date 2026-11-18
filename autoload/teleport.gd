extends Node
## Round-trips the player between two scenes (e.g. the arcade room and the
## Coliseo) without going through the visible save/load flow -- but reusing
## the exact same restore path it already relies on: SaveStore.snapshot() +
## SaveStore.pending, consumed by every world's WorldChrome via
## SaveStore.apply_pending() (see save_store.gd). No second persistence
## mechanism to keep in sync.
##
## "Live" state (gold, clock, inventory, equipment) is always re-read fresh
## at each hop, so it's never stale -- a Coliseo kill's loot or a potion drunk
## mid-fight is never clobbered by an old snapshot. Only the LEFT scene's own
## world content (placed objects, floor drops, defeated mobs, collected
## pickups) is captured once, when leaving it, and replayed on return --
## everything else about that scene is destroyed along with it.
##
## Player position: go() doesn't set one -- the target scene's own _ready()
## decides where you start (e.g. the Coliseo's fixed entrance cell).
## return_from() does, overriding the hub's default spawn to land back at
## whichever door you left through.

var _return_scene := ""
var _return_spawn := Vector2.ZERO
var _return_content: Dictionary = {}


## Leaves `world` for `target_scene`. Remembers how to rebuild `world`'s scene
## at `return_spawn` (world position) once return_from() is called.
func go(world: Node, target_scene: String, return_spawn: Vector2) -> void:
	_return_scene = world.scene_file_path
	_return_spawn = return_spawn
	var full := SaveStore.snapshot(world)
	_return_content = {
		"placed": full.get("placed", []),
		"drops": full.get("drops", []),
		"npcs": full.get("npcs", {}),
		"collected": full.get("collected", []),
	}
	_jump(target_scene, _live_globals())


## Goes back to the scene go() was last called from, exactly as it was left.
## No-op if go() was never called (nothing to return to).
func return_from() -> void:
	if _return_scene == "":
		return
	var scene := _return_scene
	var spawn := _return_spawn
	_return_scene = ""
	var data := _live_globals()
	data.merge(_return_content)
	_return_content = {}
	_jump(scene, data, spawn)


func _jump(target_scene: String, data: Dictionary, spawn: Variant = null) -> void:
	var player := get_tree().get_first_node_in_group("player")
	data["player"] = data.get("player", {})
	if player != null and player.has_method("get_health"):
		data["player"]["hp"] = player.get_health().hp
	if spawn != null:
		var pos: Vector2 = spawn
		data["player"]["pos"] = [pos.x, pos.y]
	SaveStore.pending = data
	get_tree().paused = false
	get_tree().change_scene_to_file(target_scene)


## gold/clock/inventory/equipment/hotbar are autoload state untouched by a
## scene change -- always captured fresh so handing them to apply_pending()
## (which restores everything in `pending` unconditionally) is a no-op, never
## a rollback.
func _live_globals() -> Dictionary:
	return {
		"gold": Gold.get_state(),
		"clock": GameClock.get_state(),
		"inventory": Inventory.to_data(),
		"equipment": Inventory.equipment_to_data(),
		"hotbar_active": Inventory.active_slot,
	}
