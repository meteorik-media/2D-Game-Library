extends Node
## Phase 2 arcade infra: Item.unbreakable/minigame_id, PlacedObject's interact
## hook + fixture flag (and SaveStore.snapshot() skipping fixtures),
## MinigameLauncher's pause/open/win/close, and GridSkin's board-cell math.
##   <godot> --headless res://tests/arcade_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0


func _ready() -> void:
	Inventory.clear()
	Inventory.set_active(0)
	Gold.set_state({"value": 0})
	SaveStore.pending = {}

	_test_item_fields()
	await _test_unbreakable()
	await _test_interact_and_launcher()
	await _test_nearest_target_wins_over_most_recent()
	await _test_isometric_nearest_target_wins_over_most_recent()
	await _test_fixture_not_saved()
	_test_grid_skin()

	Inventory.clear()
	Gold.set_state({"value": 0})
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _fire_action(action: StringName) -> void:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


func _test_item_fields() -> void:
	var machine := ItemDb.get_item(&"arcade_machine_placeholder")
	_check("arcade machine item: unbreakable + a real minigame_id", machine != null and machine.unbreakable and machine.minigame_id == &"placeholder")
	var block := ItemDb.get_item(&"wood_block")
	_check("a normal placeable stays unaffected", not block.unbreakable and block.minigame_id == &"")


func _test_unbreakable() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Player = world.get_node("Player")
	var combat: PlayerCombat = player._combat
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 5, 5))
	var block := PlacedObject.spawn(world, ItemDb.get_item(&"wood_block"), world.room_cell("main", 6, 5))

	Inventory.add(ItemDb.get_item(&"wooden_pickaxe"), 1)
	Inventory.set_active(0)

	player.global_position = machine.global_position + Vector2(-16, 0)
	player.sprite.play_animation("Idle", "east")
	for i in 3:
		combat.attack()
	_check("unbreakable machine survives a can_break tool's swing", is_instance_valid(machine) and not machine.is_queued_for_deletion())
	_check("an ordinary block still breaks", block.is_queued_for_deletion())

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_interact_and_launcher() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var player: Player = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 5, 5), true)
	_check("fixture flag set on a world-spawned machine", machine.fixture)

	player.global_position = machine.global_position + Vector2(-16, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("walking near the machine makes it the current interact target", player._current_target_npc() == machine)

	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame  # Input.parse_input_event() needs a couple frames to land here
	var launchers := get_tree().get_nodes_in_group("minigame_launcher")
	_check("Interact near a machine opens MinigameLauncher", launchers.size() == 1)
	_check("opening it pauses the tree", get_tree().paused)

	var launcher := launchers[0] as MinigameLauncher
	var gold_before := Gold.value
	launcher.win(10)
	_check("win() adds gold", Gold.value == gold_before + 10)
	launcher.close()
	_check("close() unpauses and frees the screen", not get_tree().paused and launcher.is_queued_for_deletion())

	world.queue_free()
	await get_tree().process_frame


## Regression for Phase 4.1(1): two arcade machines close together (see
## ArcadeMachines.LAYOUT) have overlapping INTERACT_RADIUS proximity areas,
## so both can have the player in range at once. Interact used to just pick
## whichever one entered _nearby_npcs LAST -- this pins the player right next
## to one machine while making the other "enter range" afterwards, and
## checks the near one still wins.
func _test_nearest_target_wins_over_most_recent() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Player = world.get_node("Player")
	var near_machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 5, 5), true)
	var far_machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 7, 5), true)
	player.global_position = near_machine.global_position + Vector2(4, 0)

	player.set_nearby_npc(near_machine, true)
	player.set_nearby_npc(far_machine, true)  # entered range "later" than near_machine
	_check("Interact targets whichever machine is actually closest, not whichever entered range last",
			player._current_target_npc() == near_machine)

	world.queue_free()
	await get_tree().process_frame


## Same regression as _test_nearest_target_wins_over_most_recent(), but for
## IsoPlayerMover -- its own _current_target_npc() was found to still have
## the old "most recently entered" `.back()` behavior (a leftover, separate
## copy of the same method that the original Phase 4.1 fix missed), found
## while wiring up the overworld's own jump ability. Fixed to mirror
## Player's own nearest-distance version.
func _test_isometric_nearest_target_wins_over_most_recent() -> void:
	var world: Node = load(ISOMETRIC).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: IsoPlayerMover = world.get_node("Player")
	var near_machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 5, 5), true)
	var far_machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 7, 5), true)
	player.global_position = near_machine.global_position + Vector2(4, 0)

	player.set_nearby_npc(near_machine, true)
	player.set_nearby_npc(far_machine, true)  # entered range "later" than near_machine
	_check("Isometric: Interact targets whichever machine is actually closest, not whichever entered range last",
			player._current_target_npc() == near_machine)

	world.queue_free()
	await get_tree().process_frame


func _test_fixture_not_saved() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	PlacedObject.spawn(world, ItemDb.get_item(&"wood_block"), world.room_cell("main", 5, 5), false)  # player-placed
	PlacedObject.spawn(world, ItemDb.get_item(&"arcade_machine_placeholder"), world.room_cell("main", 6, 5), true)  # world fixture

	var data := SaveStore.snapshot(world)
	var placed: Array = data.get("placed", [])
	_check("snapshot() saves a player-placed object but skips a world fixture",
			placed.size() == 1 and placed[0]["id"] == "wood_block")

	world.queue_free()
	await get_tree().process_frame


func _test_grid_skin() -> void:
	var square := GridSkin.cell_polygon(0, 0, 32.0, false)
	_check("top-down cell: 4 points, axis-aligned square", square.size() == 4 and square[0].x == square[3].x and square[0].y == square[1].y)

	var diamond := GridSkin.cell_polygon(0, 0, 64.0, true)
	_check("iso cell: 4 points", diamond.size() == 4)
	var width := diamond[1].x - diamond[3].x
	var height := diamond[2].y - diamond[0].y
	_check("iso cell: width is 2x height, matching the hub's 64x32 tiles", absf(width - 2.0 * height) < 0.01)

	var td_size := GridSkin.board_size(5, 5, 32.0, false)
	_check("top-down board size: cols*cell_size x rows*cell_size", td_size == Vector2(160, 160))

	var step_col := GridSkin.cell_center(1, 0, 64.0, true) - GridSkin.cell_center(0, 0, 64.0, true)
	var step_row := GridSkin.cell_center(0, 1, 64.0, true) - GridSkin.cell_center(0, 0, 64.0, true)
	_check("iso: moving one column or one row steps the same on-screen distance", absf(step_col.length() - step_row.length()) < 0.01)
