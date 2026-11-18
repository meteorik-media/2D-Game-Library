extends Node
## Throwing items out of the inventory (Q / dragging out of the window), mobs
## in the north room and their drops, and dropped items surviving a save/load.
##   <godot> --headless res://tests/drops_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0
var _potion: Item = ItemDb.get_item(&"health_potion")
var _apple: Item = ItemDb.get_item(&"apple")


func _ready() -> void:
	SaveStore.save_dir = "user://test_saves"
	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	Inventory.clear()
	Inventory.set_active(0)

	_test_keys()
	await _test_q_drop()
	await _test_drag_out()
	await _test_mobs_and_drops()
	await _test_iso_mobs()
	await _test_drops_saved()

	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	Inventory.clear()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _find_slot_with(item: Item, tag: StringName) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item and Inventory.get_tag(i) == tag:
			return i
	return -1


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _new_world(path: String) -> Node:
	var world: Node = load(path).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame  # SaveStore.apply_pending() is deferred
	return world


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _fire_action(action: StringName) -> void:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


func _dropped_pickups() -> Array:
	return get_tree().get_nodes_in_group("pickups").filter(func(p: ItemPickup) -> bool: return p.dropped and not p.is_queued_for_deletion())


func _test_keys() -> void:
	_check("Q is Soltar item", Keybinds.get_binding_code(&"drop_item", "key") == KEY_Q)
	_check("devtools moved off Q (F1) so they don't fight", Keybinds.get_binding_code(&"toggle_devtools", "key") == KEY_F1)
	_check("drop_item is rebindable", Keybinds.REBINDABLE_BINDINGS.any(func(b: Array) -> bool: return b[0] == &"drop_item"))


func _test_q_drop() -> void:
	Inventory.clear()
	Inventory.add(_potion, 5)
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)
	player.sprite.play_animation("Idle", "east")
	await _frames(2)

	_fire_action(&"drop_item")
	await _frames(3)
	var drops := _dropped_pickups()
	_check("Q drops ONE of the active slot's item (%d left)" % Inventory.count_of(_potion), Inventory.count_of(_potion) == 4 and drops.size() == 1 and drops[0].count == 1)
	_check("...in front of the player, facing east", drops.size() == 1 and drops[0].global_position.x > player.global_position.x + 30.0)

	await _frames(10)
	_check("standing still doesn't re-collect it", Inventory.count_of(_potion) == 4 and _dropped_pickups().size() == 1)

	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	_check("walking onto it picks it back up", Inventory.count_of(_potion) == 5 and _dropped_pickups().is_empty())

	# Whole stack.
	_check("dropping a whole stack", ItemDrops.drop_from_slot(0, true) and Inventory.is_empty(0) and _dropped_pickups()[0].count == 5)
	_check("dropping an empty slot does nothing", not ItemDrops.drop_from_slot(0))

	# Facing a wall: falls at the feet, and isn't instantly re-collected.
	Inventory.clear()
	Inventory.add(_apple, 2)
	for p in _dropped_pickups():
		p.queue_free()
	await get_tree().process_frame
	player.global_position = Vector2(100, 20)  # under a wall piece, not the doorway
	player.sprite.play_animation("Idle", "north")
	await _frames(2)
	ItemDrops.drop_from_slot(0)
	await _frames(6)
	var wall_drop := _dropped_pickups()
	_check("dropping toward a wall puts it at the player's feet (inside the room)", wall_drop.size() == 1 and wall_drop[0].global_position.y > -8.0)
	_check("...and it isn't collected while the player stands on it", Inventory.count_of(_apple) == 1)

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


## Throwing a stack away is now a click-carry gesture (see InventoryPanel):
## pick it up, then click PauseMenu's backdrop (outside the whole window) --
## same as Minecraft dropping a held stack outside the inventory. Native
## Control drag-and-drop (the old way this worked) is gone; see TODOs.txt.
func _test_drag_out() -> void:
	Inventory.clear()
	Inventory.add(_potion, 4)
	Inventory.add(_apple, 3)
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)
	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	menu.open(&"inventario")
	await get_tree().process_frame
	await get_tree().process_frame
	var slot: InventorySlot = menu.inventario_tab.find_children("*", "InventorySlot", true, false)[0]

	slot._gui_input(_left_click())  # picks the potion stack up onto the cursor
	_check("nothing is thrown yet -- it's just on the cursor", Inventory.is_empty(0) and _dropped_pickups().is_empty())
	menu._on_backdrop_gui_input(_left_click())  # clicking outside the whole window throws it
	await get_tree().process_frame
	_check("clicking outside the window with a stack on the cursor throws the whole stack", _dropped_pickups().size() == 1 and _dropped_pickups()[0].count == 4)

	menu.close()
	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _left_click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func _test_mobs_and_drops() -> void:
	var world := await _new_world(TOPDOWN)
	var mobs := get_tree().get_nodes_in_group("npcs").filter(func(n: NPC) -> bool: return String(n.name).begins_with("NorthMob_"))
	_check("the north room has its mobs (%d)" % mobs.size(), mobs.size() == NorthRoomLoot.MOBS.size())
	_check("the north mobs are hostile and carry drop tables", mobs.all(func(n: NPC) -> bool: return n.npc_type == NPC.NPCType.HOSTILE and not n.drop_table.is_empty()))
	_check("the main room's hostile drops nothing", world.get_node("HostileNPC").drop_table.is_empty())

	await get_tree().create_timer(2.5).timeout
	_check("mobs patrol inside the north room only", mobs.all(func(n: NPC) -> bool: return n.global_position.y < -32.0 and n.global_position.y > -416.0))

	var mob: NPC = mobs[0]
	mob.drop_table = [[&"apple", 2, 2, 1.0], [&"stone", 1, 1, 0.0]]  # deterministic: apples sure, stone never
	var where := mob.global_position
	mob.take_damage(999)
	await _frames(3)
	var drops := _dropped_pickups()
	_check("a defeated mob drops its table (2 apples, no stone)", drops.size() == 1 and drops[0].item == _apple and drops[0].count == 2)
	_check("...tagged Inventory.TAG_MOB_DROP", drops[0].tag == Inventory.TAG_MOB_DROP)
	_check("...where it fell", drops.size() == 1 and drops[0].global_position.distance_to(where) < 40.0)
	_check("dropped loot is collectable", (func() -> bool:
		var player: Player = world.get_node("Player")
		player.global_position = drops[0].global_position
		return true).call())
	await _frames(4)
	_check("...walking over it collects it", Inventory.count_of(_apple) >= 2 and not is_instance_valid(drops[0]))
	_check("...and the mob-drop origin survives collection", Inventory.get_tag(_find_slot_with(_apple, Inventory.TAG_MOB_DROP)) == Inventory.TAG_MOB_DROP)

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_iso_mobs() -> void:
	var world := await _new_world(ISOMETRIC)
	var floor_layer: TileMapLayer = world.get_node("FloorLayer")
	var mobs := get_tree().get_nodes_in_group("npcs").filter(func(n: NPC) -> bool: return String(n.name).begins_with("NorthMob_"))
	_check("iso: the north room has its mobs (%d)" % mobs.size(), mobs.size() == NorthRoomLoot.MOBS.size())
	await get_tree().create_timer(2.0).timeout
	var inside := mobs.all(func(n: NPC) -> bool:
		var cell := floor_layer.local_to_map(floor_layer.to_local(n.global_position))
		var offset: Vector2i = cell - world._sw_cell
		var row: int = offset.x * world._north_delta.x + offset.y * world._north_delta.y
		return row >= RoomLayout.THIN_START and row < RoomLayout.THIN_START + world.NORTH_ROOM_DEPTH)
	_check("iso: mobs patrol inside the north room", inside)
	world.queue_free()
	await get_tree().process_frame


func _test_drops_saved() -> void:
	Inventory.clear()
	Inventory.add(_potion, 3, Inventory.TAG_CRAFTED)
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)
	player.sprite.play_animation("Idle", "east")
	await _frames(2)
	ItemDrops.drop_from_slot(0, true)
	await _frames(2)
	var dropped: ItemPickup = _dropped_pickups()[0]
	var dropped_at: Vector2 = dropped.global_position
	_check("Q-dropping the whole stack keeps its origin tag", dropped.tag == Inventory.TAG_CRAFTED)
	var mob: NPC = world.get_node("NorthMob_1")
	mob.take_damage(999)
	await _frames(3)
	_check("saving with items on the floor", SaveStore.save_to_slot(0, world))

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()
	SaveStore.defeated.clear()
	SaveStore.pending = SaveStore.read_slot(0)
	var loaded := await _new_world(TOPDOWN)
	var drops := _dropped_pickups()
	_check("loading restores the thrown stack where it lay", drops.any(func(p: ItemPickup) -> bool: return p.item == _potion and p.count == 3 and p.global_position.distance_to(dropped_at) < 1.0))
	_check("...its origin tag included", drops.any(func(p: ItemPickup) -> bool: return p.item == _potion and p.tag == Inventory.TAG_CRAFTED))
	var loaded_mob := loaded.get_node_or_null("NorthMob_1")
	_check("...and the defeated mob stays defeated", loaded_mob == null or loaded_mob.is_queued_for_deletion())
	loaded.queue_free()
	await get_tree().process_frame
