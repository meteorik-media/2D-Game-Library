extends Node
## Inventory data model (stacking, moving, merging, swapping, using), the
## slot UI's drag-and-drop entry points, and the Devtools give/clear buttons.
##   <godot> --headless res://tests/inventory_test.tscn

var _failures := 0
var _potion: Item = ItemDb.get_item(&"health_potion")
var _key: Item = ItemDb.get_item(&"rusty_key")
var _stone: Item = ItemDb.get_item(&"stone")


func _ready() -> void:
	_test_items_load()
	_test_add_and_stack()
	_test_move_merge_swap()
	_test_tags()
	_test_remove()
	await _test_slot_ui()
	await _test_use_heals_player()
	await _test_devtools_buttons()
	await _test_gold_and_zoom()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_items_load() -> void:
	_check("all placeholder items load with unique ids", ItemDb.ALL.size() == 27 and _potion != null and _key != null and _stone != null)


func _test_add_and_stack() -> void:
	Inventory.clear()
	_check("adding to an empty inventory uses slot 0", Inventory.add(_potion, 3) == 0 and Inventory.get_item(0) == _potion and Inventory.get_count(0) == 3)
	Inventory.add(_potion, 4)
	_check("same item stacks into the existing slot (7)", Inventory.get_count(0) == 7 and Inventory.is_empty(1))
	var cap: int = _potion.max_stack()
	Inventory.add(_potion, cap - 2)  # 7 + (cap - 2) overflows slot 0 by 5
	_check("overflow beyond max_stack (%d) spills to the next slot" % cap, Inventory.get_count(0) == cap and Inventory.get_count(1) == 5)
	_check("count_of sums every stack", Inventory.count_of(_potion) == cap + 5)

	Inventory.clear()
	for i in Inventory.SLOT_COUNT:
		Inventory.add(_key, 1)
	_check("a full inventory returns the leftover that didn't fit", Inventory.add(_key, 3) == 3)
	Inventory.clear()


func _test_move_merge_swap() -> void:
	Inventory.clear()
	Inventory.add(_potion, 6)
	Inventory.move(0, 5)
	_check("move into an empty slot", Inventory.is_empty(0) and Inventory.get_item(5) == _potion and Inventory.get_count(5) == 6)

	Inventory.add(_stone, 1)  # lands in slot 0
	Inventory.move(0, 5)
	_check("onto a different item swaps them", Inventory.get_item(0) == _potion and Inventory.get_item(5) == _stone)

	var cap: int = _potion.max_stack()
	Inventory.clear()
	Inventory.add(_potion, cap)  # slot 0 full
	Inventory.add(_potion, 4)  # slot 1 = 4
	Inventory.remove_at(0, 5)  # slot 0 = cap - 5
	Inventory.move(1, 0)
	_check("same item merges up to max_stack", Inventory.get_count(0) == cap - 1 and Inventory.is_empty(1))

	Inventory.clear()
	Inventory.add(_potion, cap)  # slot 0 full
	Inventory.add(_potion, 5)  # slot 1 = 5
	Inventory.move(1, 0)  # slot 0 is full
	_check("merge onto a full stack changes nothing", Inventory.get_count(0) == cap and Inventory.get_count(1) == 5)

	Inventory.remove_at(0, cap)
	Inventory.add(_potion, 5)  # ends up as one stack of 10 (merges into slot 1's 5, or fills slot 0 -- either way)
	Inventory.move(1, 0)  # 5 + 5 = 10, slot 1 emptied
	_check("merge that exactly fills empties the source", Inventory.get_count(0) == 10 and Inventory.is_empty(1))
	Inventory.clear()


## Origin tags (Inventory.TAG_*, see its own doc comment): two stacks of the
## SAME item but DIFFERENT tags never merge -- add()/place_at()/move() all
## treat that as "different stacks" (same rule as truly different items).
func _test_tags() -> void:
	Inventory.clear()
	_check("a fresh slot is untagged", Inventory.add(_potion, 3) == 0 and Inventory.get_tag(0) == &"")

	Inventory.add(_potion, 2, Inventory.TAG_CRAFTED)
	_check("a crafted stack of the same item does NOT merge into the untagged one", Inventory.get_count(0) == 3 and Inventory.get_item(1) == _potion and Inventory.get_tag(1) == Inventory.TAG_CRAFTED and Inventory.get_count(1) == 2)
	Inventory.add(_potion, 1, Inventory.TAG_CRAFTED)
	_check("...but does merge into an existing SAME-tag stack", Inventory.get_count(1) == 3 and Inventory.is_empty(2))

	_check("place_at refuses a mismatched tag into an occupied slot", Inventory.place_at(0, _potion, 1, Inventory.TAG_CRAFTED) == 1 and Inventory.get_count(0) == 3)
	_check("place_at accepts the matching tag", Inventory.place_at(0, _potion, 1, &"") == 0 and Inventory.get_count(0) == 4)

	Inventory.move(1, 5)
	_check("moving into an empty slot carries the tag along", Inventory.get_tag(5) == Inventory.TAG_CRAFTED and Inventory.is_empty(1))
	Inventory.move(0, 5)
	_check("same item, different tag: move() SWAPS them instead of merging", Inventory.get_item(0) == _potion and Inventory.get_tag(0) == Inventory.TAG_CRAFTED and Inventory.get_item(5) == _potion and Inventory.get_tag(5) == &"")

	var data := Inventory.to_data()
	Inventory.clear()
	_check("clear() resets tags too", Inventory.get_tag(0) == &"")
	Inventory.from_data(data)
	_check("from_data() restores tags", Inventory.get_tag(0) == Inventory.TAG_CRAFTED and Inventory.get_tag(5) == &"")

	Inventory.clear()
	Inventory.from_data([{"id": "health_potion", "count": 2}])  # an older save, no "tag" key at all
	_check("an older save with no \"tag\" key just comes back untagged", Inventory.get_tag(0) == &"")
	Inventory.clear()


func _test_remove() -> void:
	Inventory.clear()
	Inventory.add(_stone, 5)
	_check("remove_at returns how many were removed", Inventory.remove_at(0, 2) == 2 and Inventory.get_count(0) == 3)
	_check("removing more than held clamps and empties the slot", Inventory.remove_at(0, 99) == 3 and Inventory.is_empty(0))
	_check("removing from an empty slot is a no-op", Inventory.remove_at(0, 1) == 0)


func _test_slot_ui() -> void:
	Inventory.clear()
	var panel := InventoryPanel.new()
	add_child(panel)
	var grid := panel.build_grid()
	add_child(grid)
	await get_tree().process_frame
	_check("grid builds one slot per inventory slot", grid.get_child_count() == Inventory.SLOT_COUNT)

	Inventory.add(_potion, 3)
	var slot: InventorySlot = grid.get_child(0)
	_check("slot shows the count and a tooltip once filled", slot.tooltip_text.begins_with("Poción de vida") and slot._count_label.visible and slot._count_label.text == "3")
	_check("empty slot has no tooltip", grid.get_child(1).tooltip_text == "")
	_check("an untagged stack shows no origin badge or tooltip line", not slot._tag_badge.visible and not slot.tooltip_text.contains("Origen"))

	Inventory.add(_key, 1, Inventory.TAG_CRAFTED)  # slot 1 (potions already fill slot 0)
	var tagged_slot: InventorySlot = grid.get_child(1)
	_check("a crafted stack shows its origin badge, colored per tag, and a tooltip line",
		tagged_slot._tag_badge.visible and tagged_slot._tag_badge_rect.color == Inventory.tag_color(Inventory.TAG_CRAFTED) and tagged_slot.tooltip_text.contains("Crafteado"))
	Inventory.clear()
	Inventory.add(_potion, 3)

	# A plain click is press-then-release with no drag in between; a real
	# click always delivers both, but a synthesized _gui_input() here is
	# only the press half, so _end_drag() (normally fired by the release,
	# caught globally in InventoryPanel._input()) is called explicitly --
	# same convention CraftingScreen's own tests use.
	slot._gui_input(_left_click())
	panel._end_drag()
	_check("clicking a filled slot picks the whole stack up onto the cursor", Inventory.is_empty(0) and panel._cursor_item == _potion and panel._cursor_count == 3)

	var target: InventorySlot = grid.get_child(4)
	target._gui_input(_left_click())
	panel._end_drag()
	_check("clicking an empty slot places the whole stack, and the UI follows", Inventory.get_count(4) == 3 and target._count_label.text == "3" and not slot._letter.visible and panel._cursor_item == null)

	grid.queue_free()
	panel.queue_free()
	Inventory.clear()


func _left_click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func _test_use_heals_player() -> void:
	Inventory.clear()
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var player: Player = world.get_node("Player")

	Inventory.add(_potion, 2)
	_check("using a potion at full health does nothing (not consumed)", not Inventory.use_slot(0) and Inventory.get_count(0) == 2)
	player.take_damage(60)  # 40 left
	_check("using a potion heals 40 and consumes one", Inventory.use_slot(0) and player._combat.health.hp == 80 and Inventory.get_count(0) == 1)
	Inventory.add(_key, 1)
	_check("non-consumables can't be used", not Inventory.use_slot(1))

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_devtools_buttons() -> void:
	Inventory.clear()
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	var buttons := menu.devtools_list.get_children().filter(func(n: Node) -> bool: return n is Button and not n is CheckButton)
	_check("Devtools tab has the give/clear/gold buttons", buttons.size() == 3)
	buttons[0].pressed.emit()
	_check("give test items adds every item", ItemDb.ALL.all(func(i: Item) -> bool: return Inventory.count_of(i) > 0))
	buttons[1].pressed.emit()
	_check("clear empties the inventory", Inventory.is_empty(0))

	world.queue_free()
	await get_tree().process_frame


func _test_gold_and_zoom() -> void:
	Gold.set_value(0)
	Gold.add(50)
	_check("gold: add", Gold.value == 50)
	_check("gold: spending more than you have is refused and changes nothing", not Gold.spend(80) and Gold.value == 50 and not Gold.can_afford(51))
	_check("gold: spending what you have works", Gold.spend(20) and Gold.value == 30)
	Gold.set_state({"value": 7})
	_check("gold: state round-trips", Gold.get_state()["value"] == 7 and Gold.value == 7)

	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var hud: CanvasLayer = world.get_node("WorldChrome/GoldUI")
	Gold.add(5)
	_check("gold: the HUD shows the amount", hud.label.text == "00012")
	var zoom: CanvasLayer = world.get_node("WorldChrome/ZoomUI")
	var camera: Camera2D = world.get_node("Player/Camera2D")
	var before := camera.zoom.x
	zoom.zoom_by(0.2)
	_check("zoom: + zooms in", camera.zoom.x > before)
	for i in 20:
		zoom.zoom_by(-0.2)
	_check("zoom: - stops at the minimum (%.1f)" % camera.zoom.x, is_equal_approx(camera.zoom.x, zoom.ZOOM_MIN))
	for i in 20:
		zoom.zoom_by(0.2)
	_check("zoom: + stops at the maximum", is_equal_approx(camera.zoom.x, zoom.ZOOM_MAX))
	_check("zoom: the buttons move the persisted world zoom", is_equal_approx(OptionsStore.world_zoom, zoom.ZOOM_MAX))
	OptionsStore.set_world_zoom(OptionsStore.DEFAULT_WORLD_ZOOM)  # don't leave the test's zoom in the real options.cfg
	world.queue_free()
	await get_tree().process_frame
	Gold.set_value(0)
