extends Node
## Crafting: CraftRecipe/CraftDb's shaped-match rule (translate-anywhere,
## exact-elsewhere-empty, no rotation/mirroring), the Workbench fixture
## (Item.opens_crafting, PlacedObject.interact() -> CraftingScreen,
## ShopFixtures spawning it in both worlds), and CraftingScreen's own
## Minecraft-style cursor click rules (left = whole stack, right = half to
## pick up / one to place).
##   <godot> --headless res://tests/crafting_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0


func _ready() -> void:
	Inventory.clear()
	Inventory.set_active(0)

	_test_item_fields()
	_test_shaped_match()
	await _test_workbench_fixture_and_interact()
	await _test_isometric_workbench_fixture()
	await _test_interact_priority_over_placement()
	await _test_cursor_click_rules()
	await _test_drag_paint()

	Inventory.clear()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _find_slot_with(item: Item) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item:
			return i
	return -1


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
	var workbench := ItemDb.get_item(&"workbench")
	_check("workbench item: unbreakable + opens_crafting, no minigame_id",
		workbench != null and workbench.unbreakable and workbench.opens_crafting and workbench.minigame_id == &"")
	var wood := ItemDb.get_item(&"wood")
	_check("wood is a raw MATERIAL, like stone", wood != null and wood.category == Item.Category.MATERIAL)


func _test_shaped_match() -> void:
	var empty_grid: Array[StringName] = []
	empty_grid.resize(16)
	empty_grid.fill(&"")

	var square := empty_grid.duplicate()
	square[5] = &"stone"; square[6] = &"stone"; square[9] = &"stone"; square[10] = &"stone"
	var found := CraftDb.find_match(square, 4)
	_check("a 2x2 stone square anywhere in the grid matches stone_block",
		found.get("recipe") != null and found["recipe"].id == &"stone_block" and found["offset"] == Vector2i(1, 1))

	var moved_square := empty_grid.duplicate()
	moved_square[0] = &"stone"; moved_square[1] = &"stone"; moved_square[4] = &"stone"; moved_square[5] = &"stone"
	var found_moved := CraftDb.find_match(moved_square, 4)
	_check("the same shape at a different offset still matches (translate-anywhere)",
		found_moved.get("recipe") != null and found_moved["recipe"].id == &"stone_block" and found_moved["offset"] == Vector2i.ZERO)

	var wrong_shape := empty_grid.duplicate()
	wrong_shape[0] = &"stone"; wrong_shape[1] = &"stone"; wrong_shape[2] = &"stone"; wrong_shape[3] = &"stone"
	var found_wrong := CraftDb.find_match(wrong_shape, 4)
	_check("4 stone in a ROW (not a square) does NOT match stone_block -- shape matters, not just count",
		found_wrong.get("recipe") == null)

	var stray := square.duplicate()
	stray[0] = &"stone"
	var found_stray := CraftDb.find_match(stray, 4)
	_check("a stray extra ingredient elsewhere in the grid blocks the match (Minecraft's own rule)",
		found_stray.get("recipe") == null)

	var pickaxe := empty_grid.duplicate()
	pickaxe[0] = &"stone"; pickaxe[1] = &"stone"; pickaxe[2] = &"stone"
	pickaxe[5] = &"wood"; pickaxe[9] = &"wood"
	var found_pickaxe := CraftDb.find_match(pickaxe, 4)
	_check("the asymmetric 3x3 pickaxe shape matches too",
		found_pickaxe.get("recipe") != null and found_pickaxe["recipe"].id == &"wooden_pickaxe")


func _test_workbench_fixture_and_interact() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var fixtures := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"workbench")
	_check("the world spawns exactly one workbench fixture", fixtures.size() == 1)

	var workbench := fixtures[0] as PlacedObject
	_check("it's a fixture (world-spawned, not player-placed)", workbench.fixture)

	var player: Player = world.get_node("Player")
	player.global_position = workbench.global_position + Vector2(-16, 0)
	# A busy scene (every NPC, all 6 arcade machines, north-room loot/mobs,
	# the vendor, both teleport doors, all already ticking) takes the physics
	# server a handful of frames to actually pair a fixture that's existed
	# since frame 0 with a body that just teleported next to it -- 2 frames
	# (enough in arcade_test.gd's lighter setup) isn't reliably enough here.
	for _i in 8:
		await get_tree().physics_frame
	_check("walking near the workbench makes it the current interact target", player._current_target_npc() == workbench)

	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	var screens := get_tree().get_nodes_in_group("crafting_screen")
	_check("Interact near the workbench opens CraftingScreen", screens.size() == 1)
	_check("it locks player movement (doesn't pause the tree, unlike a minigame)",
		player.get("_movement_locked") == true and not get_tree().paused)

	if not screens.is_empty():
		(screens[0] as CraftingScreen).close_screen()
		await get_tree().process_frame
	_check("closing unlocks player movement", player.get("_movement_locked") == false)

	world.queue_free()
	await get_tree().process_frame


## Regression test: Interact must win over placing the
## held item, even the instant you walk up (before ProximityArea's own
## body_entered signal has necessarily fired -- see _current_target_npc()'s
## own doc comment in player.gd/iso_player_mover.gd for the physics-settling
## race this used to lose to). Deliberately does NOT wait several physics
## frames here (unlike the sibling test above) -- that's exactly the case
## this covers.
func _test_interact_priority_over_placement() -> void:
	Inventory.clear()
	var block := ItemDb.get_item(&"wood_block")
	Inventory.add(block, 5)
	Inventory.set_active(0)

	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var workbench := (world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"workbench"))[0] as PlacedObject
	var player: Player = world.get_node("Player")
	player.global_position = workbench.global_position + Vector2(-16, 0)
	_check("the workbench is the interact target immediately, holding a placeable or not", player._current_target_npc() == workbench)

	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	var screens := get_tree().get_nodes_in_group("crafting_screen")
	_check("Interact opens the workbench instead of placing the held block", screens.size() == 1 and Inventory.count_of(block) == 5)
	if not screens.is_empty():
		(screens[0] as CraftingScreen).close_screen()
		await get_tree().process_frame

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_isometric_workbench_fixture() -> void:
	var world: Node = load(ISOMETRIC).instantiate()
	add_child(world)
	await get_tree().process_frame

	var fixtures := world.get_tree().get_nodes_in_group("placed").filter(
		func(n: Node) -> bool: return (n as PlacedObject).item.id == &"workbench")
	_check("the isometric world also spawns exactly one workbench fixture", fixtures.size() == 1)

	world.queue_free()
	await get_tree().process_frame


## Drives CraftingScreen's own click handler directly (same style as
## gift_test.gd calling screen._on_gift_pressed()) rather than synthesizing
## real mouse events -- exercises the exact same code a click would.
func _test_cursor_click_rules() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	Inventory.clear()
	var stone := ItemDb.get_item(&"stone")
	var wood := ItemDb.get_item(&"wood")
	Inventory.add(stone, 4)
	var stone_slot := 0
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == stone:
			stone_slot = i
			break

	var screen := CraftingScreen.open(player)
	await get_tree().process_frame

	# Regression: "interact" IS right-click (mouse-only, see
	# Keybinds) -- a real right-click anywhere used to close the whole screen
	# via CraftingScreen._input() firing before a slot's own _gui_input() ever
	# saw it, so the right-click "split" gesture itself instantly closed the
	# menu. Fire the actual action (not _on_slot_clicked(), which bypasses
	# _input() entirely and wouldn't have caught this) and confirm it's
	# still open.
	_fire_action(&"interact")
	await get_tree().process_frame
	_check("a right-click (the split gesture's own button) does NOT close CraftingScreen",
		is_instance_valid(screen) and not screen.is_queued_for_deletion())

	# Right-click "ease of use": pick up half the inventory stack, then place
	# it one at a time into 4 separate grid cells -- not a single
	# whole-stack drag/drop.
	screen._on_slot_clicked("inventory", stone_slot, true)
	_check("right-click on a 4-stack picks up half (2) onto the cursor", screen._cursor_item == stone and screen._cursor_count == 2)
	screen._on_slot_clicked("grid", 0, true)
	screen._on_slot_clicked("grid", 1, true)
	_check("right-clicking two grid cells places one stone each, emptying the cursor",
		screen._grid_items[0] == stone and screen._grid_counts[0] == 1 and
		screen._grid_items[1] == stone and screen._grid_counts[1] == 1 and
		screen._cursor_item == null)

	# Left-click: pick up the REMAINING whole stack (2 left in the inventory
	# slot) and place it as a whole stack too.
	screen._on_slot_clicked("inventory", stone_slot, false)
	_check("left-click on the remaining 2-stack picks up all of it", screen._cursor_item == stone and screen._cursor_count == 2)
	screen._on_slot_clicked("grid", 4, false)
	screen._on_slot_clicked("grid", 4, true)  # split: keep 1 in cell 4, 1 back on the cursor
	_check("cell 4 got the whole stack then gave one back out via right-click",
		screen._grid_items[4] == stone and screen._grid_counts[4] == 1 and screen._cursor_count == 1)
	screen._on_slot_clicked("grid", 5, true)
	_check("the last one lands in cell 5, completing the 2x2 stone_block shape",
		screen._grid_items[5] == stone and screen._grid_counts[5] == 1 and screen._cursor_item == null)

	_check("Inventory is fully drained of stone -- every unit is accounted for in the grid", Inventory.count_of(stone) == 0)

	var output_before := screen._output_recipe
	_check("the output preview shows the matched stone_block recipe",
		output_before != null and output_before.id == &"stone_block")

	screen._on_slot_clicked("output", 0, false)
	_check("clicking the output crafts it onto the cursor", screen._cursor_item == ItemDb.get_item(&"stone_block") and screen._cursor_count == 1)
	_check("the crafted output is tagged TAG_CRAFTED", screen._cursor_tag == Inventory.TAG_CRAFTED)
	_check("crafting consumed exactly 1 stone from each of the 4 pattern cells, emptying them",
		screen._grid_items[0] == null and screen._grid_items[1] == null and screen._grid_items[4] == null and screen._grid_items[5] == null)

	# Closing with the crafted item still on the cursor returns it to Inventory.
	screen.close_screen()
	await get_tree().process_frame
	_check("closing the screen returns the crafted item on the cursor to Inventory",
		Inventory.count_of(ItemDb.get_item(&"stone_block")) == 1)
	_check("...and its TAG_CRAFTED origin survives the round trip",
		Inventory.get_tag(_find_slot_with(ItemDb.get_item(&"stone_block"))) == Inventory.TAG_CRAFTED)

	# A second pass proves a wood ingredient left in the grid also survives close().
	var screen2 := CraftingScreen.open(player)
	await get_tree().process_frame
	Inventory.add(wood, 1)
	var wood_slot := 0
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == wood:
			wood_slot = i
			break
	screen2._on_slot_clicked("inventory", wood_slot, false)
	screen2._on_slot_clicked("grid", 2, false)
	_check("wood placed in a grid cell leaves the inventory", Inventory.count_of(wood) == 0)
	screen2.close_screen()
	await get_tree().process_frame
	_check("closing with an untouched ingredient in the grid also returns it", Inventory.count_of(wood) == 1)

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


## Drag-painting across several slots (a follow-up after the one-
## click-per-cell version): right-drag places ONE per slot as the mouse
## crosses it; left-drag defers to release, then splits the held stack into
## equal parts across every slot crossed. Drives CraftingScreen's own
## _on_slot_pressed()/_on_slot_hovered()/_end_drag() directly (what a real
## press/mouse-motion/release would call) rather than _on_slot_clicked(),
## which only ever simulates a single, non-dragged click.
func _test_drag_paint() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	Inventory.clear()
	var stone := ItemDb.get_item(&"stone")
	Inventory.add(stone, 6)
	var stone_slot := 0
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == stone:
			stone_slot = i
			break

	var screen := CraftingScreen.open(player)
	await get_tree().process_frame

	# Left-drag: pick up the whole 6-stack, then drag across 3 empty grid
	# cells and release -- each should get an equal third (2).
	screen._on_slot_pressed("inventory", stone_slot, MOUSE_BUTTON_LEFT)
	_check("left-press on a filled slot with an empty cursor picks up the whole stack",
		screen._cursor_item == stone and screen._cursor_count == 6 and screen._drag_button == -1)

	screen._on_slot_pressed("grid", 0, MOUSE_BUTTON_LEFT)
	_check("pressing a slot with the cursor already full STARTS a left-drag instead of moving anything yet",
		screen._drag_button == MOUSE_BUTTON_LEFT and screen._cursor_count == 6 and screen._grid_items[0] == null)
	screen._on_slot_hovered("grid", 1)
	screen._on_slot_hovered("grid", 2)
	screen._on_slot_hovered("grid", 0)  # re-crossing the start cell must not double-count it
	_check("dragging over 3 cells (a re-cross doesn't add a 4th) tracks exactly 3", screen._drag_slots.size() == 3)

	screen._end_drag()
	_check("releasing a left-drag splits the stack into equal parts across every cell it crossed",
		screen._grid_items[0] == stone and screen._grid_counts[0] == 2 and
		screen._grid_items[1] == stone and screen._grid_counts[1] == 2 and
		screen._grid_items[2] == stone and screen._grid_counts[2] == 2 and
		screen._cursor_item == null and screen._drag_button == -1)

	# Right-drag: pick up a fresh stack, then drag across 3 different empty
	# cells -- each gets exactly ONE, placed as the drag actually crosses it
	# (not deferred to release like left-drag).
	Inventory.add(stone, 3)
	screen._on_slot_clicked("inventory", stone_slot, false)  # plain left click: pick up the fresh 3-stack
	_check("cursor now holds the fresh 3-stack", screen._cursor_item == stone and screen._cursor_count == 3)

	screen._on_slot_pressed("grid", 4, MOUSE_BUTTON_RIGHT)
	_check("a right-drag's OWN starting cell gets its one immediately, same as a plain right click would",
		screen._grid_items[4] == stone and screen._grid_counts[4] == 1 and screen._cursor_count == 2)
	screen._on_slot_hovered("grid", 5)
	_check("crossing a 2nd cell mid-drag places one there too, right away", screen._grid_items[5] == stone and screen._grid_counts[5] == 1 and screen._cursor_count == 1)
	screen._on_slot_hovered("grid", 6)
	_check("crossing a 3rd cell places the cursor's last one, emptying it", screen._grid_items[6] == stone and screen._grid_counts[6] == 1 and screen._cursor_item == null)
	screen._on_slot_hovered("grid", 4)  # re-crossing the already-painted start cell again
	_check("re-crossing an already-painted cell (and an empty cursor) doesn't add a 2nd unit there", screen._grid_counts[4] == 1)

	screen._end_drag()
	_check("ending a right-drag is a no-op -- it already placed everything as it went", screen._drag_button == -1)

	screen.close_screen()
	await get_tree().process_frame
	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()
