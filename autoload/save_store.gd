extends Node

## Save/load for gameplay state, in SLOT_COUNT slots (JSON files in
## user://saves/). What a save holds: which world you were in, the day clock,
## the player's position + health, the inventory + worn equipment, items lying on the floor, placed objects, and which hostile NPCs are
## defeated / how hurt the others are. Scheduled NPCs' positions are NOT saved
## on purpose: their schedule (NpcSchedule) is a pure function of the restored
## clock, so they simply stand wherever it puts them at that hour.
##
## Loading is two steps because the world has to exist first: load_slot()
## stashes the data in `pending` and changes to the saved world's scene, then
## that world's WorldChrome calls apply_pending() once the whole scene has
## finished its own _ready().

signal saved(slot: int)

const SLOT_COUNT := 3
## 2: positions are in 32px cells (1 was 64px), so older saves are ignored.
const VERSION := 2

## Where slots live. A var (not a const) so tests can point it elsewhere.
var save_dir := "user://saves"

## Loaded data waiting for the next world's WorldChrome to apply it.
var pending: Dictionary = {}

## Names of hostile NPCs killed in the current world session (NPC._die()
## reports here), so a save can record them after the nodes are gone.
var defeated: Dictionary = {}

## Names of ItemPickups fully collected this world session, same idea as
## `defeated` (ItemPickup reports here).
var collected: Dictionary = {}

## Which slot autosave() (sleeping in a bed, see PlacedObject/
## SleepConfirmScreen) writes to: the slot LOADED this session by default, or
## whichever slot was manually saved to instead if that happened at any point
## during the current session (see save_to_slot()/load_slot()). Reset to the
## default (slot 0) by MainMenu's
## own _ready() every time it loads -- i.e. on every "session boundary"
## (quitting to the menu, or the very first launch) -- so a stale slot from a
## PREVIOUS playthrough can never leak into a fresh one that hasn't loaded or
## saved anything yet.
var active_slot := 0


func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_dir, slot + 1]


## The previous generation of `slot`'s save file -- see save_to_slot()'s own
## backup-rotation comment for why this exists (a corrupt/interrupted write,
## e.g. from a crash or an autosave that overwrote a normal-looking file with
## a broken one, shouldn't cost the WHOLE slot when yesterday's copy is still
## sitting right there, Stardew's own "always keep the last known-good save"
## idea).
func slot_backup_path(slot: int) -> String:
	return "%s/slot_%d.old.json" % [save_dir, slot + 1]


func has_save(slot: int) -> bool:
	return not read_slot(slot).is_empty()


## The slot's data, or {} if it's empty or unreadable. Falls back to the
## backup copy (see slot_backup_path()) if the primary file is missing or
## corrupt, so ONE bad write doesn't lose the slot outright.
func read_slot(slot: int) -> Dictionary:
	var primary := _read_save_file(slot_path(slot))
	if not primary.is_empty():
		return primary
	return _read_save_file(slot_backup_path(slot))


func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}  # corrupt file: treated as an empty slot
	var parsed: Variant = json.data
	if parsed is Dictionary and parsed.has("world") and parsed.has("player") and int(parsed.get("version", 0)) >= VERSION:
		return parsed
	return {}


func delete_slot(slot: int) -> void:
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))
	if FileAccess.file_exists(slot_backup_path(slot)):
		DirAccess.remove_absolute(slot_backup_path(slot))


## Captures `world`'s live gameplay state as a save-shaped Dictionary: what
## save_to_slot() writes to disk, and what Teleport (see autoload/teleport.gd)
## hands to `pending` for a scene round-trip that isn't a save/load at all
## (e.g. the Coliseo) -- same restore path (apply_pending below), no separate
## persistence mechanism needed. {} if there's no player to read from.
func snapshot(world: Node) -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	if world == null or player == null or world.scene_file_path == "" or not player.has_method("get_health"):
		return {}
	var health: Health = player.get_health()

	var npcs := {}
	for name in defeated:
		npcs[name] = {"dead": true}
	for node in get_tree().get_nodes_in_group("npcs"):
		var npc := node as NPC
		if npc != null and npc.npc_type == NPC.NPCType.HOSTILE and not npc.is_dead():
			npcs[String(npc.name)] = {"dead": false, "hp": npc.health.hp}

	var drops: Array = []
	for node in get_tree().get_nodes_in_group("pickups"):
		var pickup := node as ItemPickup
		if pickup != null and pickup.dropped and not pickup.is_queued_for_deletion():
			drops.append({"id": String(pickup.item.id), "count": pickup.count, "pos": [pickup.global_position.x, pickup.global_position.y], "tag": String(pickup.tag)})

	var placed: Array = []
	for node in get_tree().get_nodes_in_group("placed"):
		var obj := node as PlacedObject
		if obj != null and not obj.fixture and not obj.is_queued_for_deletion():
			placed.append({"id": String(obj.item.id), "cell": [obj.cell.x, obj.cell.y]})

	return {
		"version": VERSION,
		"world": world.scene_file_path,
		"clock": GameClock.get_state(),
		"gold": Gold.get_state(),
		"favor": Favor.get_state(),
		"player": {"hp": health.hp, "pos": [player.global_position.x, player.global_position.y]},
		"inventory": Inventory.to_data(),
		"hotbar_active": Inventory.active_slot,
		"equipment": Inventory.equipment_to_data(),
		"placed": placed,
		"collected": collected.keys(),
		"drops": drops,
		"npcs": npcs,
		"achievements": Achievements.get_save_state_list(),
	}


## Writes the current world's state into `slot`. `world` is the scene root
## (the room). Returns false if there's nothing valid to save (no player, or
## the player is defeated) or the file couldn't be written. Marks `slot` as
## active regardless of success -- a failed save (dead player) still means
## the player was clearly trying to use THIS slot.
func save_to_slot(slot: int, world: Node) -> bool:
	active_slot = slot
	var data := snapshot(world)
	if data.is_empty():
		return false
	var player := get_tree().get_first_node_in_group("player")
	var health: Health = player.get_health()
	if health.is_dead():
		return false

	var now := Time.get_datetime_dict_from_system()
	data["saved_at"] = "%04d-%02d-%02d %02d:%02d" % [now["year"], now["month"], now["day"], now["hour"], now["minute"]]

	DirAccess.make_dir_recursive_absolute(save_dir)
	# Roll whatever was already there into the backup slot BEFORE overwriting
	# it -- if THIS write gets interrupted (crash, power loss) or somehow
	# writes something corrupt, read_slot() still has a known-good previous
	# copy to fall back to instead of losing the slot outright. Every write
	# goes through this (autosave included, since autosave() below is just
	# this same method) -- autosave is the riskier one (it fires mid-play,
	# with no "are you sure" moment first), but a manual save is just as
	# capable of landing on a bad moment (closing the game right after).
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.copy_absolute(slot_path(slot), slot_backup_path(slot))
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	saved.emit(slot)
	return true


## Autosave (sleeping in a bed -- see PlacedObject/SleepConfirmScreen):
## just save_to_slot() against `active_slot`, so it always lands in the SAME
## file a manual save/load already would (Stardew/Zelda convention), never a
## separate hidden slot.
func autosave(world: Node) -> bool:
	return save_to_slot(active_slot, world)


## Starts loading `slot`: unpauses (Pausa may be open), stashes the data and
## changes to the saved world. Returns false if the slot is empty/unreadable.
## Marks `slot` active on success, same reasoning as save_to_slot().
func load_slot(slot: int) -> bool:
	var data := read_slot(slot)
	if data.is_empty() or not ResourceLoader.exists(String(data["world"])):
		return false
	active_slot = slot
	pending = data
	get_tree().paused = false
	get_tree().change_scene_to_file(String(data["world"]))
	return true


## Resets everything a save would otherwise restore (clock, gold, favor,
## inventory + equipment) back to a brand new game's values. These all live in
## autoloads that survive scene changes, so without this a "Jugar" started after
## playing (e.g. quitting to the menu) would carry the previous run's state over.
## Called by the Main Menu when a new world is chosen; loading a save doesn't need
## it (apply_pending() overwrites every one of these anyway).
func start_new_game() -> void:
	pending = {}
	active_slot = 0
	GameClock.set_state({"day": 1, "elapsed": 0.0})  # {} would be a no-op, see GameClock.set_state()
	Gold.set_state({})
	Favor.set_state({})
	Inventory.clear()
	Inventory.clear_equipment()
	Inventory.set_active(0)


## Called (deferred) by every world's WorldChrome once the room is ready.
## With nothing pending this is a fresh start of the world: only clears the
## defeated list.
func apply_pending(world: Node) -> void:
	if pending.is_empty():
		defeated.clear()
		collected.clear()
		Achievements.reset_save_state()
		return
	var data := pending
	pending = {}

	GameClock.set_state(data.get("clock", {}))
	Gold.set_state(data.get("gold", {}))
	Favor.set_state(data.get("favor", {}))
	Achievements.set_save_state(data.get("achievements", []))
	Inventory.from_data(data.get("inventory", []))
	Inventory.set_active(int(data.get("hotbar_active", 0)))
	Inventory.equipment_from_data(data.get("equipment", []))
	for entry: Dictionary in data.get("placed", []):
		var placed_item := ItemDb.get_item(StringName(entry.get("id", "")))
		if placed_item != null:
			PlacedObject.spawn(world, placed_item, Vector2i(entry["cell"][0], entry["cell"][1]))

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var pos: Array = data["player"].get("pos", [player.global_position.x, player.global_position.y])
		player.global_position = Vector2(pos[0], pos[1])
		player.get_health().set_hp(int(data["player"].get("hp", player.get_health().max_hp)))

	collected.clear()
	for pickup_name in data.get("collected", []):
		collected[pickup_name] = true
		var pickup := world.get_node_or_null(NodePath(pickup_name))
		if pickup != null:
			pickup.queue_free()

	for drop: Dictionary in data.get("drops", []):
		var item := ItemDb.get_item(StringName(drop.get("id", "")))
		if item != null:
			ItemPickup.spawn_dropped(world, item, int(drop.get("count", 1)), Vector2(drop["pos"][0], drop["pos"][1]), false, StringName(drop.get("tag", "")))

	defeated.clear()
	var npcs: Dictionary = data.get("npcs", {})
	for name in npcs:
		var npc := world.get_node_or_null(NodePath(name)) as NPC
		if npc == null:
			continue
		if npcs[name].get("dead", false):
			defeated[name] = true
			npc.queue_free()
		else:
			npc.health.set_hp(int(npcs[name].get("hp", npc.health.max_hp)))
