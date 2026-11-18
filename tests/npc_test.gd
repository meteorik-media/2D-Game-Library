extends Node
## NPC schedules (orange shuttles shop <-> main room, yellow follows the player
## 9:00-10:00), the shop vendor, and pathfinding around placed objects -- in both
## worlds. The clock is held still and the engine sped up so hours of game time
## pass in seconds.
##   <godot> --headless res://tests/npc_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0


func _ready() -> void:
	Inventory.clear()
	Inventory.set_active(0)
	_test_schedule_data()
	Engine.time_scale = 4.0
	for path in [TOPDOWN, ISOMETRIC]:
		await _test_orange(path)
		await _test_yellow(path)
		await _test_vendor(path)
		await _test_blacksmith(path)
		await _test_npc_interact_priority_over_placement(path)
		await _test_obstacles(path)
	Engine.time_scale = 1.0
	GameClock.resume()
	Inventory.clear()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


## Holds the clock at `hour` (24h clock face, 5.0-24.99).
func _set_hour(hour: float) -> void:
	GameClock.set_state({"day": 1, "elapsed": hour - GameClock.DAY_START_HOUR})
	GameClock.pause()


func _new_world(path: String, hour: float) -> Node:
	_set_hour(hour)
	var world: Node = load(path).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	return world


## Physics-frame wait until `done` or `seconds` of (real) time pass.
func _wait_until(done: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline and not done.call():
		await get_tree().physics_frame
	return done.call()


func _label(path: String) -> String:
	return "top-down" if path == TOPDOWN else "iso"


func _fire_action(action: StringName) -> void:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


func _test_schedule_data() -> void:
	var s := NpcSchedule.new([[9.0, NpcSchedule.follow()], [5.0, NpcSchedule.spot("main", 1, 1)], [10.0, NpcSchedule.spot("east", 2, 2)]])
	_check("schedule: before 9:00 the earlier spot applies", s.action_at(8.9).has("spot") and s.action_at(8.9)["spot"][0] == "main")
	_check("schedule: from 9:00 it follows", s.action_at(9.0).has("follow") and s.action_at(9.99).has("follow"))
	_check("schedule: from 10:00 it is at the east spot", s.action_at(10.0)["spot"][0] == "east" and s.action_at(23.0)["spot"][0] == "east")
	_check("schedule: the small hours carry over the last action", s.action_at(0.5)["spot"][0] == "east")


func _test_orange(path: String) -> void:
	var l := _label(path)
	var world := await _new_world(path, 6.5)
	var orange: NPC = world.get_node("NPC")
	var shop: Vector2i = world.room_cell("east", 1, 2)
	var main: Vector2i = world.room_cell("main", 7, 6)
	_check("%s orange: starts in the shop before 7:00" % l, orange.grid_cell == shop)
	_check("%s orange: has its own favor_id and can receive gifts" % l, orange.favor_id == "Wanderer" and orange.can_receive_gifts())
	await get_tree().create_timer(0.5).timeout
	_check("%s orange: stays put while the plan says shop" % l, orange.grid_cell == shop)

	_set_hour(7.5)
	var arrived := await _wait_until(func() -> bool: return orange.grid_cell == main and not orange.is_moving(), 40.0)
	_check("%s orange: walks to the main room after 7:00 (cell %s)" % [l, orange.grid_cell], arrived)

	_set_hour(10.5)
	var back := await _wait_until(func() -> bool: return orange.grid_cell == shop and not orange.is_moving(), 40.0)
	_check("%s orange: and back to the shop after 10:00" % l, back)
	world.queue_free()
	await get_tree().process_frame


func _test_yellow(path: String) -> void:
	var l := _label(path)
	var world := await _new_world(path, 8.5)
	var player: Node2D = world.get_node("Player")
	var yellow: NPC = world.get_node("YellowNPC")
	var home: Vector2i = world.room_cell("main", 8, 1)
	_check("%s yellow: waits at its home spot before 9:00" % l, yellow.grid_cell == home)
	await get_tree().create_timer(0.5).timeout
	_check("%s yellow: ...standing still" % l, yellow.grid_cell == home and not yellow.is_moving())

	_set_hour(9.2)
	var near := func() -> bool:
		var d: Vector2i = yellow.grid_cell - world.grid_cell_at(player.global_position)
		return absi(d.x) + absi(d.y) <= 1
	var caught := await _wait_until(near, 40.0)
	_check("%s yellow: follows the player at 9:00 and ends up next to them" % l, caught)

	# Real-time: the player moves elsewhere, yellow re-plans and follows there.
	var elsewhere: Vector2i = world.room_cell("main", 1, 8)
	player.global_position = world.grid_cell_center(elsewhere)
	var again := await _wait_until(near, 40.0)
	_check("%s yellow: re-plans in real time when the player moves (cell %s)" % [l, yellow.grid_cell], again)

	_set_hour(10.5)
	var went_home := await _wait_until(func() -> bool: return yellow.grid_cell == home and not yellow.is_moving(), 40.0)
	_check("%s yellow: goes back home after 10:00" % l, went_home)
	world.queue_free()
	await get_tree().process_frame


## Regression test: talking to a nearby NPC must win over
## placing the held item, the instant you arrive -- same physics-settling
## race the workbench's own version covers (see crafting_test.gd's
## _test_interact_priority_over_placement() and player.gd's own
## _current_target_npc() doc comment for the full writeup).
func _test_npc_interact_priority_over_placement(path: String) -> void:
	var l := _label(path)
	Inventory.clear()
	var block := ItemDb.get_item(&"wood_block")
	Inventory.add(block, 5)
	Inventory.set_active(0)

	var world := await _new_world(path, 8.5)
	var player: Node2D = world.get_node("Player")
	var yellow: NPC = world.get_node("YellowNPC")
	player.global_position = yellow.global_position + Vector2(-16, 0)
	_check("%s Yellow is the interact target immediately, holding a placeable or not" % l, player._current_target_npc() == yellow)

	_fire_action(&"interact")
	await get_tree().process_frame
	_check("%s Interact starts dialogue instead of placing the held block" % l, yellow.get("_talking") == true and Inventory.count_of(block) == 5)

	if yellow.get("_talking") == true:
		Dialogic.timeline_ended.emit()  # end the conversation without driving the whole timeline
		await get_tree().process_frame
	Inventory.clear()
	world.queue_free()
	await get_tree().process_frame


func _test_vendor(path: String) -> void:
	var l := _label(path)
	var world := await _new_world(path, 12.0)
	var vendor: NPC = world.get_node("VendorNPC")
	var spot: Vector2i = world.room_cell("east", 4, 7)
	await get_tree().create_timer(0.5).timeout
	_check("%s vendor: stands still at the shop spot" % l, vendor.grid_cell == spot and not vendor.is_moving() and vendor.npc_type == NPC.NPCType.VENDOR)

	vendor.interact(world.get_node("Player"))
	await get_tree().process_frame
	var shop := get_tree().get_first_node_in_group("shop_screen") as ShopScreen
	_check("%s vendor: talking to it opens the shop" % l, shop is ShopScreen)
	if shop != null:
		var priced := ItemDb.ALL.filter(func(it: Item) -> bool: return it.price > 0)
		_check("%s vendor: no vendor_stock set, so it falls back to every priced item" % l, shop._stock.size() == priced.size())
		shop.close_shop()
	await get_tree().process_frame
	_check("%s vendor: closing it removes the window" % l, get_tree().get_first_node_in_group("shop_screen") == null)
	world.queue_free()
	await get_tree().process_frame


## The second vendor (proves ShopScreen's stock is per-vendor, not
## one shared list) -- same shape as _test_vendor(), plus checks its shop
## shows its OWN curated stock (tools + clothes only) instead of the general
## vendor's "everything with a price".
func _test_blacksmith(path: String) -> void:
	var l := _label(path)
	var world := await _new_world(path, 12.0)
	var blacksmith: NPC = world.get_node("BlacksmithNPC")
	var spot: Vector2i = world.room_cell("east", 5, 2)
	await get_tree().create_timer(0.5).timeout
	_check("%s blacksmith: stands still at its own shop spot" % l, blacksmith.grid_cell == spot and not blacksmith.is_moving() and blacksmith.npc_type == NPC.NPCType.VENDOR)
	_check("%s blacksmith: has its own name and stock, separate from the general vendor" % l, blacksmith.shop_name == "Herrería" and blacksmith.vendor_stock == WorldNpcs.blacksmith_stock())

	blacksmith.interact(world.get_node("Player"))
	await get_tree().process_frame
	var shop := get_tree().get_first_node_in_group("shop_screen") as ShopScreen
	_check("%s blacksmith: talking to it opens the shop" % l, shop is ShopScreen)
	if shop != null:
		_check("%s blacksmith: sells only its curated stock (tools/clothes), not the general vendor's full list" % l,
			shop._stock.has(ItemDb.get_item(&"wooden_sword")) and not shop._stock.has(ItemDb.get_item(&"health_potion")) and shop._stock.size() == WorldNpcs.blacksmith_stock().size())
		shop.close_shop()
	await get_tree().process_frame
	world.queue_free()
	await get_tree().process_frame


func _test_obstacles(path: String) -> void:
	var l := _label(path)
	var thick := path == TOPDOWN
	var block := ItemDb.get_item(&"wood_block")
	var world := await _new_world(path, 6.5)

	var obj := PlacedObject.spawn(world, block, world.room_cell("main", 5, 5))
	var placed_cell: Vector2i = obj.cell
	_check("%s obstacles: placing an object blocks its cell for NPCs" % l, world.nav_grid.is_point_solid(placed_cell))
	obj.break_object()
	_check("%s obstacles: breaking it frees the cell" % l, not world.nav_grid.is_point_solid(placed_cell))

	# A wall of blocks across the doorway between the shop and the main room: orange
	# can't leave the shop when its plan says main; open one lane and it comes through.
	var orange: NPC = world.get_node("NPC")
	var door_length := RoomLayout.east_start(thick) - RoomLayout.MAIN_SIZE
	var lane: Array[PlacedObject] = []
	var rest: Array[PlacedObject] = []
	for door_v in RoomLayout.DOOR_CELLS:
		for i in door_length:
			var placed := PlacedObject.spawn(world, block, world.room_cell("main", RoomLayout.MAIN_SIZE + i, door_v))
			if door_v == RoomLayout.DOOR_CELLS[0]:
				lane.append(placed)
			else:
				rest.append(placed)
	_set_hour(7.5)
	var main: Vector2i = world.room_cell("main", 7, 6)
	await get_tree().create_timer(2.0).timeout
	var uv := _uv_of(world, orange.grid_cell, thick)
	_check("%s obstacles: with the doorway walled off orange stays in the shop (room cell %s)" % [l, uv], orange.grid_cell != main and RoomLayout.area_of(uv, thick) == "east")

	for b in lane:
		b.break_object()
	var through := await _wait_until(func() -> bool: return orange.grid_cell == main and not orange.is_moving(), 40.0)
	_check("%s obstacles: once a lane opens orange finds its way through (cell %s)" % [l, orange.grid_cell], through)
	world.queue_free()
	await get_tree().process_frame


## Grid cell -> room coordinates for `world` (the inverse of room_cell's mapping).
func _uv_of(world: Node, cell: Vector2i, thick: bool) -> Vector2i:
	if thick:
		return RoomLayout.topdown_uv(cell)
	var offset: Vector2i = cell - world._sw_cell
	return Vector2i(offset.x * world._east_delta.x + offset.y * world._east_delta.y, offset.x * world._north_delta.x + offset.y * world._north_delta.y)
