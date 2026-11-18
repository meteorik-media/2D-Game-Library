extends Node
## The north (loot) room in both worlds: reachable through the doorway and
## walled off elsewhere, its pickups (collect, full inventory, save/load), and
## the active hotbar slot highlight.
##   <godot> --headless res://tests/rooms_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0


func _ready() -> void:
	SaveStore.save_dir = "user://test_saves"
	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	Inventory.clear()
	Inventory.set_active(0)

	await _test_topdown_rooms()
	await _test_iso_rooms()
	_test_layout()
	await _test_east_room()
	await _test_west_room()
	await _test_south_room()
	await _test_grid_api()
	await _test_pickups()
	await _test_active_slot()

	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	Inventory.clear()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _find_slot_with(item: Item, tag: StringName) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item and Inventory.get_tag(i) == tag:
			return i
	return -1


func _new_world(path: String) -> Node:
	var world: Node = load(path).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame  # SaveStore.apply_pending() is deferred
	return world


func _fire_action(action: StringName) -> void:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


## Holds `action` until `done` returns true or ~6 real seconds pass.
func _walk_until(action: String, done: Callable) -> bool:
	Input.action_press(action)
	var deadline := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < deadline and not done.call():
		await get_tree().physics_frame
	Input.action_release(action)
	return done.call()


func _test_topdown_rooms() -> void:
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	_check("top-down: the loot room spawns every pickup", get_tree().get_nodes_in_group("pickups").size() == NorthRoomLoot.LOOT.size())

	var crossed := await _walk_until("move_up", func() -> bool: return player.global_position.y < -100.0)
	_check("top-down: walking north from the start goes through the doorway (y=%.0f)" % player.global_position.y, crossed)

	player.global_position = Vector2(100, 40)  # under a wall piece, not the doorway
	await _walk_until("move_up", func() -> bool: return false)
	_check("top-down: the wall beside the doorway blocks (y=%.0f)" % player.global_position.y, player.global_position.y > 0.0)

	var camera: Camera2D = player.get_node("Camera2D")
	_check("top-down: the camera can see the loot room", camera.limit_top < -448.0)
	world.queue_free()
	await get_tree().process_frame


func _test_iso_rooms() -> void:
	var world := await _new_world(ISOMETRIC)
	var player: IsoPlayerMover = world.get_node("Player")
	var floor_layer: TileMapLayer = world.get_node("FloorLayer")
	_check("iso: the floor is drawn behind actors (else anything at y < 0 vanishes under it)", floor_layer.z_index < 0)
	_check("iso: the loot room spawns every pickup", get_tree().get_nodes_in_group("pickups").size() == NorthRoomLoot.LOOT.size())

	var north_row := func() -> int:
		var cell := floor_layer.local_to_map(floor_layer.to_local(player.global_position))
		var offset: Vector2i = cell - world._sw_cell
		return offset.x * world._north_delta.x + offset.y * world._north_delta.y
	var crossed := await _walk_until("move_up", func() -> bool: return north_row.call() >= world.ROOM_CELLS + 2)
	_check("iso: walking north from the start goes through the doorway (row %d)" % north_row.call(), crossed)

	var wall_cell: Vector2i = world._uv_to_cell(1, world.ROOM_CELLS)  # wall beside the doorway
	_check("iso: the shared wall is solid beside the doorway and open at the doorway",
			world.wall_layer.get_cell_source_id(wall_cell) != -1 and world.wall_layer.get_cell_source_id(world._uv_to_cell(4, world.ROOM_CELLS)) == -1)

	var pickup: ItemPickup = get_tree().get_nodes_in_group("pickups")[0]
	var far_row: int = RoomLayout.THIN_START + world.NORTH_ROOM_DEPTH
	var cell := floor_layer.local_to_map(floor_layer.to_local(pickup.global_position))
	var offset: Vector2i = cell - world._sw_cell
	var row: int = offset.x * world._north_delta.x + offset.y * world._north_delta.y
	_check("iso: pickups sit inside the loot room (row %d of %d..%d)" % [row, RoomLayout.THIN_START, far_row - 1], row >= RoomLayout.THIN_START and row < far_row)
	var grid: Rect2i = world.devtools_grid_cells()
	_check("iso: the devtools grid covers the loot room", grid.has_point(world._uv_to_cell(0, far_row)))

	world.queue_free()
	await get_tree().process_frame


func _test_pickups() -> void:
	# An earlier test's player can wander over a loot pickup (timing-dependent) and
	# leave its item behind, which would skew the counts below.
	Inventory.clear()
	var potion := ItemDb.get_item(&"health_potion")
	var key := ItemDb.get_item(&"rusty_key")
	var stone := ItemDb.get_item(&"stone")
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")

	var pickup: ItemPickup = world.get_node("Pickup_1")  # 2 potions
	player.global_position = pickup.global_position
	for i in 4:
		await get_tree().physics_frame
	_check("walking onto a pickup collects it (potions: %d)" % Inventory.count_of(potion), Inventory.count_of(potion) == 2 and (world.get_node_or_null("Pickup_1") == null or world.get_node("Pickup_1").is_queued_for_deletion()))
	_check("a collected pickup is recorded for saving", SaveStore.collected.has("Pickup_1"))
	_check("world loot is tagged Inventory.TAG_LOOTED once collected", Inventory.get_tag(_find_slot_with(potion, Inventory.TAG_LOOTED)) == Inventory.TAG_LOOTED)

	# Full inventory: the pickup stays, and is collected once there's room.
	Inventory.clear()
	for i in Inventory.SLOT_COUNT:
		Inventory.add(key, 1)
	var stones: ItemPickup = world.get_node("Pickup_6")  # 10 stones
	player.global_position = stones.global_position
	for i in 4:
		await get_tree().physics_frame
	_check("with a full inventory the pickup stays put", is_instance_valid(stones) and not stones.is_queued_for_deletion() and stones.count == 10)
	Inventory.remove_at(0, 1)
	for i in 4:
		await get_tree().physics_frame
	_check("...and is collected as soon as there's room (stones: %d)" % Inventory.count_of(stone), Inventory.count_of(stone) == 10)

	# Save/load: what was collected stays gone, the rest comes back; hotbar selection kept.
	Inventory.clear()
	Inventory.set_active(6)
	_check("saving works", SaveStore.save_to_slot(0, world))
	world.queue_free()
	await get_tree().process_frame
	Inventory.set_active(0)
	SaveStore.collected.clear()
	SaveStore.pending = SaveStore.read_slot(0)
	var loaded := await _new_world(TOPDOWN)
	var remaining := get_tree().get_nodes_in_group("pickups").filter(func(p: Node) -> bool: return not p.is_queued_for_deletion())
	_check("loading brings back only uncollected pickups (%d of %d)" % [remaining.size(), NorthRoomLoot.LOOT.size()], remaining.size() == NorthRoomLoot.LOOT.size() - 2)
	_check("loading restores the active hotbar slot", Inventory.active_slot == 6)
	loaded.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_active_slot() -> void:
	Inventory.set_active(0)
	var world := await _new_world(TOPDOWN)
	var hud: HotbarHud = world.get_node("WorldChrome/HotbarHud")
	var slots := hud.find_children("*", "InventorySlot", true, false)
	var border := func(i: int) -> int: return slots[i].get_theme_stylebox("panel").border_width_left

	_check("slot 1 starts active: thick white border, others thin", border.call(0) == 4 and border.call(1) == 2 and slots[0].get_theme_stylebox("panel").border_color == Color.WHITE)
	_fire_action(&"hotbar_5")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("pressing hotbar_5 makes slot 5 active and moves the highlight", Inventory.active_slot == 4 and border.call(4) == 4 and border.call(0) == 2)

	Inventory.set_active(99)
	_check("out-of-range selections clamp to the hotbar", Inventory.active_slot == Inventory.HOTBAR_SLOTS - 1)
	world.queue_free()
	await get_tree().process_frame
	Inventory.set_active(0)


func _test_layout() -> void:
	var floors := RoomLayout.floor_cells()
	var walls := RoomLayout.wall_cells(floors)
	_check("layout: main 10x10 + north 10x6 + east 6x10 + west 6x10 + south 10x6 + the doorway cells + the arcade door notch", floors.size() == 100 + 60 + 60 + 60 + 60 + 2 * 4 + 2 * 2 + 2 * 2 + 2 * 4 + 2)
	var sealed := true
	for cell: Vector2i in floors:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var n := cell + Vector2i(dx, dy)
				sealed = sealed and (floors.has(n) or walls.has(n))
	_check("layout: every floor cell is enclosed by floor or wall (no leaks)", sealed)
	_check("layout: the doorways are floor, the wall around them is wall", floors.has(Vector2i(4, 10)) and floors.has(Vector2i(10, 5)) and walls.has(Vector2i(3, 10)) and walls.has(Vector2i(10, 6)))
	var td := TopdownFloor.new()
	td.floor_cells = {Vector2i(0, 5): true}
	for y in range(1, 5):
		td.wall_cells[Vector2i(0, y)] = true
	_check("walls: the 3 cells above a floor are face, the one above them is roof",
			td.is_face(Vector2i(0, 4)) and td.is_face(Vector2i(0, 3)) and td.is_face(Vector2i(0, 2)) and not td.is_face(Vector2i(0, 1)))
	td.free()
	_check("layout: north walls are 1 roof + 3 face, side walls 2 thick",
			walls.has(Vector2i(0, 10)) and walls.has(Vector2i(0, 13)) and floors.has(Vector2i(0, 14)) and walls.has(Vector2i(-2, 3)) and not walls.has(Vector2i(-3, 3)) and floors.has(Vector2i(4, 13)))
	var thin_floors := RoomLayout.floor_cells(false)
	var thin_walls := RoomLayout.wall_cells(thin_floors, false)
	_check("layout (isometric): one-cell walls, rooms one wall apart, one-cell doorways",
			thin_floors.size() == 100 + 60 + 60 + 60 + 60 + 4 + 2 + 2 + 2 and thin_walls.has(Vector2i(0, 10)) and thin_floors.has(Vector2i(0, 11)) and thin_floors.has(Vector2i(4, 10))
			and not thin_walls.has(Vector2i(-2, 3)) and thin_walls.has(Vector2i(-1, -1)))
	_check("layout: west room mirrors east (thick and thin)",
			floors.has(RoomLayout.room_uv("west", 0, 5)) and RoomLayout.room_uv("west", 0, 5).x == RoomLayout.west_start() - RoomLayout.ANNEX_DEPTH + 1
			and thin_floors.has(RoomLayout.room_uv("west", 0, 5, false)) and RoomLayout.area_of(RoomLayout.room_uv("west", 2, 5)) == "west")
	_check("layout: south room mirrors north/west (thick and thin)",
			floors.has(RoomLayout.room_uv("south", 5, 0)) and RoomLayout.room_uv("south", 5, 0).y == RoomLayout.south_start() - RoomLayout.ANNEX_DEPTH + 1
			and thin_floors.has(RoomLayout.room_uv("south", 5, 0, false)) and RoomLayout.area_of(RoomLayout.room_uv("south", 2, 2)) == "south")
	_check("grid labels: origin, letters east, negatives with a minus",
			GridRef.cell_to_label(0, 0) == "0 0" and GridRef.cell_to_label(1, 5) == "A5" and GridRef.cell_to_label(-1, -1) == "-A-1" and GridRef.cell_to_label(-2, 3) == "-B3")
	var round := true
	for c in [Vector2i(0, 0), Vector2i(0, -4), Vector2i(3, 7), Vector2i(-1, -1), Vector2i(-27, 12), Vector2i(28, -3)]:
		round = round and GridRef.ref_to_cell(GridRef.cell_to_label(c.x, c.y)) == c
	_check("grid labels: ref_to_cell reads them back", round)
	_check("layout: top-down mapping round-trips", RoomLayout.topdown_uv(RoomLayout.topdown_cell(3, 12)) == Vector2i(3, 12) and RoomLayout.topdown_cell(0, 9) == Vector2i(0, 0))


func _test_east_room() -> void:
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	var crossed := await _walk_until("move_right", func() -> bool: return player.global_position.x > 450.0)
	_check("top-down: walking east through the doorway reaches the east room (x=%.0f)" % player.global_position.x, crossed)
	var camera: Camera2D = player.get_node("Camera2D")
	_check("top-down: the camera can see the east room", camera.limit_right > 700)
	world.queue_free()
	await get_tree().process_frame

	var iso := await _new_world(ISOMETRIC)
	var iso_player: IsoPlayerMover = iso.get_node("Player")
	var floor_layer: TileMapLayer = iso.get_node("FloorLayer")
	var east_column := func() -> int:
		var cell := floor_layer.local_to_map(floor_layer.to_local(iso_player.global_position))
		var offset: Vector2i = cell - iso._sw_cell
		return offset.x * iso._east_delta.x + offset.y * iso._east_delta.y
	var iso_crossed := await _walk_until("move_right", func() -> bool: return east_column.call() >= RoomLayout.THIN_START + 2)
	_check("iso: walking east through the doorway reaches the east room (column %d)" % east_column.call(), iso_crossed)
	iso.queue_free()
	await get_tree().process_frame


func _test_west_room() -> void:
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	var crossed := await _walk_until("move_left", func() -> bool: return player.global_position.x < -150.0)
	_check("top-down: walking west through the doorway reaches the west room (x=%.0f)" % player.global_position.x, crossed)
	var camera: Camera2D = player.get_node("Camera2D")
	_check("top-down: the camera can see the west room", camera.limit_left < -300)
	world.queue_free()
	await get_tree().process_frame

	var iso := await _new_world(ISOMETRIC)
	var iso_player: IsoPlayerMover = iso.get_node("Player")
	var floor_layer: TileMapLayer = iso.get_node("FloorLayer")
	var west_column := func() -> int:
		var cell := floor_layer.local_to_map(floor_layer.to_local(iso_player.global_position))
		var offset: Vector2i = cell - iso._sw_cell
		return offset.x * iso._east_delta.x + offset.y * iso._east_delta.y
	var iso_crossed := await _walk_until("move_left", func() -> bool: return west_column.call() <= RoomLayout.west_start(false) - 2)
	_check("iso: walking west through the doorway reaches the west room (column %d)" % west_column.call(), iso_crossed)
	iso.queue_free()
	await get_tree().process_frame


## The south room (a menu room -- a bed, achievements pedestal, and minimap
## pedestal, see SouthRoomFurniture) mirrors _test_west_room()'s own shape:
## reachable through the doorway, camera can see it, and its fixtures
## actually spawn there.
func _test_south_room() -> void:
	var world := await _new_world(TOPDOWN)
	var player: Player = world.get_node("Player")
	var crossed := await _walk_until("move_down", func() -> bool: return player.global_position.y > 400.0)
	_check("top-down: walking south through the doorway reaches the south room (y=%.0f)" % player.global_position.y, crossed)
	var camera: Camera2D = player.get_node("Camera2D")
	_check("top-down: the camera can see the south room (limit_bottom=%d)" % camera.limit_bottom, camera.limit_bottom > 550)
	var beds := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"bed")
	_check("top-down: the world spawns exactly one bed fixture, in the south room",
			beds.size() == 1 and RoomLayout.area_of(RoomLayout.topdown_uv(world.grid_cell_at((beds[0] as PlacedObject).global_position))) == "south")
	# The bed is the project's first non-1x1 placeable (Item.size (1, 2)):
	# confirm its multi-cell footprint actually behaves as ONE object
	# spanning 2 cells, not two separate ones.
	var bed := beds[0] as PlacedObject
	_check("top-down: the bed's 1x2 footprint occupies 2 cells, anchor first",
			bed.cells.size() == 2 and bed.cells[0] == bed.cell and bed.cells[0] != bed.cells[1])
	_check("top-down: PlacedObject.at_cell() finds it from EITHER cell, not just the anchor",
			PlacedObject.at_cell(world.get_tree(), bed.cells[0]) == bed and PlacedObject.at_cell(world.get_tree(), bed.cells[1]) == bed)
	_check("top-down: both of the bed's cells are blocked for NPC pathing",
			world.nav_grid.is_point_solid(bed.cells[0]) and world.nav_grid.is_point_solid(bed.cells[1]))

	# Interact wiring (see PlacedObject.interact()'s `sleeps` branch) -- same
	# shape as crafting_test.gd's own "walking near the Workbench opens
	# CraftingScreen" check. SleepConfirmScreen's own Sí/Cancelar/autosave
	# behavior is covered end-to-end in tests/bed_test.gd, not duplicated here.
	player.global_position = bed.global_position
	for i in 4:
		await get_tree().physics_frame
	_check("top-down: standing by the bed makes it the interact target", player._current_target_npc() == bed)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("top-down: Interact near the bed opens SleepConfirmScreen",
			get_tree().get_nodes_in_group("sleep_confirm_screen").size() == 1)
	(get_tree().get_nodes_in_group("sleep_confirm_screen")[0] as SleepConfirmScreen)._close()
	await get_tree().process_frame

	# The 2 pedestals (see SouthRoomFurniture.LAYOUT) -- achievements opens a
	# real screen same as the bed opens SleepConfirmScreen; minimap has no
	# `opens_*` flag set at all yet, so it's correctly NOT wired as an
	# interact target (PlacedObject.spawn()'s own gate), not just "opens
	# nothing when interacted".
	var achievements_pedestals := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"achievements_pedestal")
	_check("top-down: the world spawns exactly one achievements pedestal, in the south room",
			achievements_pedestals.size() == 1 and RoomLayout.area_of(RoomLayout.topdown_uv(world.grid_cell_at((achievements_pedestals[0] as PlacedObject).global_position))) == "south")
	var minimap_pedestals := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"minimap_pedestal")
	_check("top-down: the world spawns exactly one minimap pedestal, in the south room",
			minimap_pedestals.size() == 1 and RoomLayout.area_of(RoomLayout.topdown_uv(world.grid_cell_at((minimap_pedestals[0] as PlacedObject).global_position))) == "south")

	# The chair: spawns once, in the south room, on its own cell (never
	# overlapping the bed), solid, and sittable (Interact sits the player down).
	var chairs := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"chair")
	_check("top-down: the world spawns exactly one chair, in the south room",
			chairs.size() == 1 and RoomLayout.area_of(RoomLayout.topdown_uv(world.grid_cell_at((chairs[0] as PlacedObject).global_position))) == "south")
	var chair := chairs[0] as PlacedObject
	_check("top-down: the chair doesn't share a cell with the bed", not bed.cells.has(chair.cell))
	_check("top-down: the chair is solid for NPC pathing", world.nav_grid.is_point_solid(chair.cell))
	_check("top-down: the chair has an interact area (it's sittable)", not chair.find_children("*", "Area2D", false, false).is_empty())

	var stand_from := chair.global_position + Vector2(0, 40)
	player.global_position = stand_from
	for i in 4:
		await get_tree().physics_frame
	_check("top-down: standing by the chair makes it the interact target", player._current_target_npc() == chair)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("top-down: Interact on the chair sits the player down (locked, on the seat)",
			player.get_node_or_null("SeatedState") != null and player._movement_locked and player.global_position.distance_to(chair.global_position) < 40.0)
	_check("top-down: they sit exactly on the chair's centre (nothing pushes them off it)",
			player.global_position.distance_to(chair.global_position) < 1.0)
	_check("top-down: ...looking the way the chair's arrow points (east)", (player.sprite as CharacterSprite).get_current_direction() == "east")
	_fire_action(&"move_down")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("top-down: a move key stands them back up where they were, unlocked",
			player.get_node_or_null("SeatedState") == null and not player._movement_locked and player.global_position.distance_to(stand_from) < 1.0)

	var achievements_pedestal := achievements_pedestals[0] as PlacedObject
	player.global_position = achievements_pedestal.global_position
	for i in 4:
		await get_tree().physics_frame
	_check("top-down: standing by the achievements pedestal makes it the interact target", player._current_target_npc() == achievements_pedestal)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("top-down: Interact near the achievements pedestal opens AchievementsScreen",
			get_tree().get_nodes_in_group("achievements_screen").size() == 1)
	(get_tree().get_nodes_in_group("achievements_screen")[0] as AchievementsScreen)._close()
	await get_tree().process_frame

	var minimap_pedestal := minimap_pedestals[0] as PlacedObject
	player.global_position = minimap_pedestal.global_position
	for i in 4:
		await get_tree().physics_frame
	_check("top-down: standing by the minimap pedestal makes it the interact target", player._current_target_npc() == minimap_pedestal)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("top-down: Interact near the minimap pedestal opens MinimapScreen",
			get_tree().get_nodes_in_group("minimap_screen").size() == 1)
	var minimap_screen := get_tree().get_nodes_in_group("minimap_screen")[0] as MinimapScreen
	var minimap_view: MinimapView = minimap_screen._view
	var expected_bounds := RoomLayout.bounds(RoomLayout.floor_cells(true))
	_check("top-down: MinimapView sizes itself to the room layout's own bounds",
			minimap_view.custom_minimum_size == Vector2(expected_bounds.size) * MinimapView.TILE_PX)
	_check("top-down: the player marker draws even with 'Mostrar NPCs' off", not minimap_view.show_npcs)
	minimap_screen._on_show_npcs_toggled(true)
	_check("top-down: toggling 'Mostrar NPCs' flips MinimapView.show_npcs", minimap_view.show_npcs)

	var east_uv := RoomLayout.room_uv("east", 2, 4)
	var east_local := minimap_view._uv_to_local(east_uv) + Vector2(MinimapView.TILE_PX, MinimapView.TILE_PX) / 2.0
	_check("top-down: area_at() reads the room a map point is over (east room tile -> 'east')", minimap_view.area_at(east_local) == "east")
	_check("top-down: area_at() is '' over a wall/void tile", minimap_view.area_at(Vector2(-5, -5)) == "")
	var marker_uvs := minimap_view.placed_markers().map(func(m: Dictionary) -> Vector2i: return m["uv"])
	var bed_object := world.get_tree().get_nodes_in_group("placed").filter(func(n: Node) -> bool: return (n as PlacedObject).item.id == &"bed")[0] as PlacedObject
	var bed_drawn := true
	for bed_cell in bed_object.cells:
		bed_drawn = bed_drawn and marker_uvs.has(world.grid_cell_to_uv(bed_cell))
	_check("top-down: the minimap draws every cell of the bed (multi-cell furniture)", bed_drawn)
	var facing := minimap_view.facing_dir(player)
	_check("top-down: the player's facing arrow direction is a unit vector", is_equal_approx(facing.length(), 1.0))

	# Fast travel: clicking a room moves the player there and closes the screen.
	minimap_view.room_clicked.emit("east")
	await get_tree().process_frame
	await get_tree().process_frame
	var landed_uv: Vector2i = world.grid_cell_to_uv(world.grid_cell_at(player.global_position))
	_check("top-down: clicking the east room on the minimap fast-travels the player into it", RoomLayout.area_of(landed_uv) == "east" and world.grid_cell_is_floor(world.grid_cell_at(player.global_position)))
	_check("top-down: fast travel closes the minimap screen", get_tree().get_nodes_in_group("minimap_screen").is_empty())
	_check("top-down: fast travel doesn't leave the player on a furniture cell", PlacedObject.at_cell(get_tree(), world.grid_cell_at(player.global_position)) == null)

	# The pause menu's Minimapa tab: same map, view-only (no room picking).
	var pause_menu := world.find_children("*", "PauseMenu", true, false)[0] as PauseMenu
	pause_menu.open(&"minimapa")
	await get_tree().process_frame
	var tab_views := pause_menu.minimapa_tab.find_children("*", "MinimapView", true, false)
	_check("top-down: PauseMenu's Minimapa tab shows a MinimapView", pause_menu.minimapa_tab.visible and tab_views.size() == 1)
	_check("top-down: the pause tab's map is view-only (not interactive)", tab_views.size() == 1 and not (tab_views[0] as MinimapView).interactive)
	pause_menu.close()
	await get_tree().process_frame

	world.queue_free()
	await get_tree().process_frame

	var iso := await _new_world(ISOMETRIC)
	var iso_player: IsoPlayerMover = iso.get_node("Player")
	var floor_layer: TileMapLayer = iso.get_node("FloorLayer")
	var north_row := func() -> int:
		var cell := floor_layer.local_to_map(floor_layer.to_local(iso_player.global_position))
		var offset: Vector2i = cell - iso._sw_cell
		return offset.x * iso._north_delta.x + offset.y * iso._north_delta.y
	var iso_crossed := await _walk_until("move_down", func() -> bool: return north_row.call() <= RoomLayout.south_start(false) - 2)
	_check("iso: walking south through the doorway reaches the south room (row %d)" % north_row.call(), iso_crossed)
	var iso_beds := iso.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"bed")
	_check("iso: the world spawns exactly one bed fixture in the south room", iso_beds.size() == 1)
	var iso_minimap := MinimapScreen.open(iso_player)
	await get_tree().process_frame
	iso_minimap._view.room_clicked.emit("north")
	await get_tree().process_frame
	await get_tree().process_frame
	var iso_landed: Vector2i = iso.grid_cell_to_uv(iso.grid_cell_at(iso_player.global_position))
	_check("iso: clicking the north room on the minimap fast-travels the player into it", RoomLayout.area_of(iso_landed, false) == "north")
	iso.queue_free()
	await get_tree().process_frame


func _test_grid_api() -> void:
	for path in [TOPDOWN, ISOMETRIC]:
		var world := await _new_world(path)
		var label: String = "iso" if world.grid_is_isometric() else "top-down"
		var round_trips := true
		for cell in [Vector2i(0, 0), Vector2i(5, 5), Vector2i(9, 9), Vector2i(4, -3), Vector2i(12, 6)]:
			round_trips = round_trips and world.grid_cell_at(world.grid_cell_center(cell)) == cell
		_check("%s: grid_cell_at(grid_cell_center(c)) == c" % label, round_trips)
		var uv_cell_round_trips := true
		for sample_uv in [Vector2i(0, 0), Vector2i(4, 4), Vector2i(9, 9), Vector2i(-5, 3), Vector2i(13, 5)]:
			uv_cell_round_trips = uv_cell_round_trips and world.grid_cell_to_uv(world.grid_uv_to_cell(sample_uv)) == sample_uv
		_check("%s: grid_cell_to_uv(grid_uv_to_cell(uv)) == uv" % label, uv_cell_round_trips)
		var poly: PackedVector2Array = world.grid_cell_polygon(Vector2i(2, 2))
		var center: Vector2 = world.grid_cell_center(Vector2i(2, 2))
		var inside := true
		for i in poly.size():
			inside = inside and poly[i].distance_to(center) <= 46.0 and poly[i].distance_to(center) >= 15.0
		_check("%s: a cell's outline surrounds its centre" % label, poly.size() == 4 and inside)
		_check("%s: floor vs wall cells" % label, world.grid_cell_is_floor(Vector2i(5, 5)) and not world.grid_cell_is_floor(Vector2i(-1, 1)) and not world.grid_cell_is_floor(Vector2i(50, 50)))

		# grid_cell_to_uv() is the inverse of room_cell()'s own (area, across, up)
		# -> cell -- see MinimapScreen, the only thing that needs to go this direction.
		var thick: bool = not world.grid_is_isometric()
		var uv_round_trips := true
		for entry in [["main", 3, 4], ["north", 2, 1], ["east", 5, 5], ["west", 0, 9], ["south", 7, 3]]:
			var area: String = entry[0]
			var expected: Vector2i = RoomLayout.room_uv(area, entry[1], entry[2], thick)
			uv_round_trips = uv_round_trips and world.grid_cell_to_uv(world.room_cell(area, entry[1], entry[2])) == expected
		_check("%s: grid_cell_to_uv inverts room_cell() back to (u, v)" % label, uv_round_trips)

		world.queue_free()
		await get_tree().process_frame

	# Isometric walls stand ON their cell: the tile's origin is shifted so the base diamond is
	# the grid cell and the body rises up (not down) from it.
	var tile_set: TileSet = load("res://assets/tiles/iso_tileset.tres")
	var wall_data: TileData = (tile_set.get_source(1) as TileSetAtlasSource).get_tile_data(Vector2i.ZERO, 0)
	var wall_tex: Texture2D = (tile_set.get_source(1) as TileSetAtlasSource).texture
	_check("iso: the wall's base diamond is the cell (texture_origin y=%d for a %dpx tile)" % [wall_data.texture_origin.y, wall_tex.get_height()], wall_tex.get_height() == 96 and wall_data.texture_origin.y == 32)
