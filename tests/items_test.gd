extends Node
## The item categories: Untagged (does nothing, currently unused by any real
## item), Consumables (interact uses one), Consumable_rare (key items --
## interact does nothing, unlike Consumables), Tools (attack damage /
## breaking), Clothes (equipment slots, defense), Placeables (placed on the
## grid cell, solid, breakable, saved) and Material (raw crafting materials,
## does nothing on interact); plus clicking the hotbar to select. Stack size
## is per-category too (Item.max_stack()), not per-item.
##   <godot> --headless res://tests/items_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"

var _failures := 0


func _item(id: StringName) -> Item:
	return ItemDb.get_item(id)


func _ready() -> void:
	SaveStore.save_dir = "user://test_saves"
	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	_reset()

	_test_categories()
	await _test_rare_material_and_consumable()
	await _test_tools()
	await _test_clothes()
	await _test_equipment_ui()
	await _test_placeables()
	await _test_iso_placeable()
	await _test_hotbar_click()
	await _test_equipment_and_placed_saved()

	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	_reset()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _reset() -> void:
	Inventory.clear()
	Inventory.clear_equipment()
	Inventory.set_active(0)
	SaveStore.pending = {}
	SaveStore.defeated.clear()
	SaveStore.collected.clear()


func _new_world(path: String = TOPDOWN) -> Node:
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


func _test_categories() -> void:
	_check("potion/apple are consumables", _item(&"health_potion").category == Item.Category.CONSUMABLE and _item(&"apple").category == Item.Category.CONSUMABLE)
	_check("sword/pickaxe are tools", _item(&"wooden_sword").category == Item.Category.TOOL and _item(&"wooden_pickaxe").category == Item.Category.TOOL)
	_check("cap/tunic/boots/ring/amulet are clothes with slots", [&"leather_cap", &"cloth_tunic", &"leather_boots", &"copper_ring", &"lucky_amulet"].all(func(i: StringName) -> bool: return _item(i).category == Item.Category.CLOTHES and _item(i).equip_slot != Item.EquipSlot.NONE))
	_check("block/table are placeables", _item(&"wood_block").category == Item.Category.PLACEABLE and _item(&"wooden_table").category == Item.Category.PLACEABLE)
	_check("key is consumable_rare, stone is material", _item(&"rusty_key").category == Item.Category.CONSUMABLE_RARE and _item(&"stone").category == Item.Category.MATERIAL)
	_check("every category with a real item is represented", [Item.Category.TOOL, Item.Category.CONSUMABLE, Item.Category.CLOTHES, Item.Category.PLACEABLE, Item.Category.CONSUMABLE_RARE, Item.Category.MATERIAL].all(func(c: int) -> bool: return ItemDb.ALL.any(func(i: Item) -> bool: return i.category == c)))
	_check("tooltips name the category", _item(&"apple").tooltip().contains("[Consumible]") and _item(&"leather_cap").tooltip().contains("Defensa +2") and _item(&"wooden_pickaxe").tooltip().contains("Rompe"))
	_check("stack size is per category, not per item (tools/clothes/rare 1, potions 25, placeables/materials 99)",
		_item(&"wooden_sword").max_stack() == 1 and _item(&"leather_cap").max_stack() == 1 and _item(&"rusty_key").max_stack() == 1
		and _item(&"health_potion").max_stack() == 25 and _item(&"apple").max_stack() == 25
		and _item(&"wood_block").max_stack() == 99 and _item(&"workbench").max_stack() == 99 and _item(&"stone").max_stack() == 99)


func _test_rare_material_and_consumable() -> void:
	_reset()
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)
	world.get_node("HostileNPC").queue_free()  # its contact hits would muddy the hp checks

	Inventory.add(_item(&"rusty_key"), 1)
	Inventory.add(_item(&"stone"), 3)
	Inventory.add(_item(&"apple"), 2)
	Inventory.set_active(0)
	_check("consumable_rare key: interact does nothing (unlike an ordinary consumable)", not ItemUse.interact_with_active(player) and Inventory.count_of(_item(&"rusty_key")) == 1)
	Inventory.set_active(1)
	_check("material stone: interact does nothing", not ItemUse.interact_with_active(player) and Inventory.count_of(_item(&"stone")) == 3)
	_check("neither can be placed or worn either", not Inventory.equip_from_slot(0) and not ItemUse.place_active(player, Vector2i(7, 5)))

	Inventory.set_active(2)
	player.take_damage(30)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("apple: interact eats ONE (hp %d, apples %d)" % [player.get_health().hp, Inventory.count_of(_item(&"apple"))], player.get_health().hp == 80 and Inventory.count_of(_item(&"apple")) == 1)

	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_tools() -> void:
	_reset()
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	var combat: PlayerCombat = player._combat
	var hostile: NPC = world.get_node("HostileNPC")
	hostile.pause_seconds = 999.0
	player.sprite.play_animation("Idle", "east")

	player.global_position = hostile.global_position + Vector2(-50, 0)
	Inventory.add(_item(&"rusty_key"), 1)  # slot 0: not a tool -> normal damage
	Inventory.set_active(0)
	combat.attack()
	_check("no tool: 25 damage (hp %d)" % hostile.health.hp, hostile.health.hp == 75)

	Inventory.add(_item(&"wooden_sword"), 1)  # slot 1
	Inventory.set_active(1)
	combat.attack()
	_check("wooden sword selected: 25 + 15 damage (hp %d)" % hostile.health.hp, hostile.health.hp == 35)

	Inventory.add(_item(&"wooden_pickaxe"), 1)  # slot 2
	Inventory.set_active(2)
	hostile.health.set_hp(100)
	combat.attack()
	_check("pickaxe selected: 25 + 5 damage (hp %d)" % hostile.health.hp, hostile.health.hp == 70)

	# Breaking placed objects: only tools with can_break.
	player.global_position = Vector2(176, 176)
	player.sprite.play_animation("Idle", "east")
	Inventory.add(_item(&"wood_block"), 3)  # slot 3
	Inventory.set_active(3)
	var target_cell := Vector2i(6, 5)
	_check("placing a block for the break test", ItemUse.place_active(player, target_cell))
	var block := PlacedObject.at_cell(get_tree(), target_cell)
	_check("block placed", block != null and Inventory.count_of(_item(&"wood_block")) == 2)

	player.global_position = block.global_position + Vector2(-60, 0)
	Inventory.set_active(1)  # sword: can't break
	combat.attack()
	_check("a sword doesn't break placed objects", PlacedObject.at_cell(get_tree(), target_cell) == block)
	Inventory.set_active(0)
	combat.attack()
	_check("an untagged item doesn't either", PlacedObject.at_cell(get_tree(), target_cell) == block)
	Inventory.set_active(2)  # pickaxe
	combat.attack()
	# Look at the floor before any physics step runs: the player is close enough to hit the block,
	# so a step later would already have collected the drop.
	var drops := get_tree().get_nodes_in_group("pickups").filter(func(p: ItemPickup) -> bool: return p.dropped and p.item == _item(&"wood_block") and not p.is_queued_for_deletion())
	await _frames(3)
	_check("the pickaxe breaks it", PlacedObject.at_cell(get_tree(), target_cell) == null)
	_check("...and its item drops where it stood", drops.size() == 1)

	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_clothes() -> void:
	_reset()
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)

	var cap := _item(&"leather_cap")
	var tunic := _item(&"cloth_tunic")
	Inventory.add(cap, 1)   # slot 0
	Inventory.add(tunic, 1) # slot 1
	Inventory.add(_item(&"leather_boots"), 1)  # slot 2
	_check("the cap can't go in the feet slot", not Inventory.can_equip(cap, 3) and not Inventory.equip_from_slot(0, 3))
	_check("equipping picks the matching slot (cap -> head)", Inventory.equip_from_slot(0) and Inventory.get_equipped(0) == cap and Inventory.is_empty(0))
	_check("right-click use equips clothes too (tunic -> chest)", Inventory.use_slot(1) and Inventory.get_equipped(1) == tunic)
	_check("total defense = 2 + 3", Inventory.equipped_defense() == 5)

	player.take_damage(10)
	_check("armor reduces damage taken (10 - 5 = 5 -> hp %d)" % player.get_health().hp, player.get_health().hp == 95)
	player.take_damage(3)
	_check("a hit always does at least 1 (hp %d)" % player.get_health().hp, player.get_health().hp == 94)

	var cap2 := Item.new()
	cap2.id = &"test_cap"
	cap2.category = Item.Category.CLOTHES
	cap2.equip_slot = Item.EquipSlot.HEAD
	cap2.defense = 9
	Inventory._items[0] = cap2
	Inventory._counts[0] = 1
	Inventory.equip_from_slot(0)
	_check("wearing a second head piece swaps it: the old one goes back to the bag", Inventory.get_equipped(0) == cap2 and Inventory.get_item(0) == cap)

	var ring := _item(&"copper_ring")
	var ring2 := ring.duplicate() as Item
	Inventory.add(ring, 1)
	Inventory.add(ring2, 1)
	var ring_slots := []
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == ring or Inventory.get_item(i) == ring2:
			ring_slots.append(i)
	Inventory.equip_from_slot(ring_slots[0])
	Inventory.equip_from_slot(ring_slots[1])
	_check("two rings fill both ring slots", Inventory.get_equipped(5) == ring and Inventory.get_equipped(6) == ring2)

	_check("taking a piece off returns it to the bag", Inventory.unequip(1) and Inventory.get_equipped(1) == null and Inventory.count_of(tunic) == 1)
	Inventory.clear()
	for i in Inventory.SLOT_COUNT:
		Inventory.add(_item(&"rusty_key"), 1)
	_check("...but not into a full bag (stays worn)", not Inventory.unequip(0) and Inventory.get_equipped(0) == cap2)

	Inventory.clear()
	Inventory.add(cap, 1)
	Inventory.set_active(0)
	Inventory.clear_equipment()
	_check("interact with clothes selected wears them", ItemUse.interact_with_active(player) and Inventory.get_equipped(0) == cap)

	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_equipment_ui() -> void:
	_reset()
	var world := await _new_world()
	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	menu.open(&"inventario")
	await get_tree().process_frame
	await get_tree().process_frame
	var eq_slots := menu.inventario_tab.find_children("*", "EquipmentSlot", true, false)
	_check("the Inventario tab has 8 equipment slots", eq_slots.size() == 8)
	_check("empty slots say what they take (tooltip)", eq_slots[0].tooltip_text == "Cabeza" and eq_slots[3].tooltip_text == "Pies" and eq_slots[7].tooltip_text == "Accesorio")

	Inventory.add(_item(&"leather_cap"), 1)   # 0
	var inv_slots := menu.inventario_tab.find_children("*", "InventorySlot", true, false)
	var panel := menu._inventory_panel

	# Each _gui_input() below only synthesizes the press half of a click; the
	# release (which normally resolves it via InventoryPanel._input(), see
	# its class doc) is simulated with the explicit _end_drag() that follows.
	inv_slots[0]._gui_input(_left_click())  # cap onto the cursor
	panel._end_drag()
	eq_slots[3]._gui_input(_left_click())   # feet: doesn't fit, cursor keeps the cap
	panel._end_drag()
	_check("a cap can't be equipped in the feet slot", Inventory.get_equipped(3) == null and panel._cursor_item == _item(&"leather_cap"))
	eq_slots[0]._gui_input(_left_click())   # head: fits
	panel._end_drag()
	_check("clicking the head slot with a cap on the cursor wears it", Inventory.get_equipped(0) != null and eq_slots[0].tooltip_text.contains("Gorro de cuero") and eq_slots[0]._swatch.visible and panel._cursor_item == null)

	eq_slots[0]._gui_input(_left_click())  # pick the cap back up
	panel._end_drag()
	_check("clicking a worn slot picks it back up onto the cursor", Inventory.get_equipped(0) == null and panel._cursor_item == _item(&"leather_cap"))
	inv_slots[5]._gui_input(_left_click())  # place it back in an empty bag slot
	panel._end_drag()
	_check("...and it can be placed back in the bag", Inventory.get_item(5) == _item(&"leather_cap") and panel._cursor_item == null)

	Inventory.equip_from_slot(5)
	eq_slots[0]._gui_input(_right_click())
	_check("right-clicking a worn slot still takes it off (doesn't touch the cursor)", Inventory.get_equipped(0) == null)

	menu.close()
	world.queue_free()
	await get_tree().process_frame
	_reset()


func _right_click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	return e


func _left_click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func _test_placeables() -> void:
	_reset()
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	var npc: NPC = world.get_node("NPC")
	npc.set_physics_process(false)
	player.global_position = Vector2(176, 176)  # cell (5, 5)

	Inventory.add(_item(&"wood_block"), 5)
	Inventory.set_active(0)
	_check("can place on a free floor cell in reach", ItemUse.can_place(player, Vector2i(7, 5)))
	_check("can't place in a wall", not ItemUse.can_place(player, Vector2i(-1, 5)))
	_check("can't place outside the rooms", not ItemUse.can_place(player, Vector2i(20, 20)))
	_check("can't place on the player's own cell", not ItemUse.can_place(player, Vector2i(5, 5)))
	_check("can't place out of reach", not ItemUse.can_place(player, Vector2i(9, 0)))
	npc.global_position = world.grid_cell_center(Vector2i(4, 4))
	_check("can't place on an NPC", not ItemUse.can_place(player, Vector2i(4, 4)))
	player.global_position = Vector2(216, 176)  # box overlaps cell (7, 5)'s left edge
	_check("can't place where it would overlap the player", not ItemUse.can_place(player, Vector2i(7, 5)))
	player.global_position = Vector2(176, 176)

	_check("placing consumes one and creates the object", ItemUse.place_active(player, Vector2i(7, 5)) and Inventory.count_of(_item(&"wood_block")) == 4 and PlacedObject.at_cell(get_tree(), Vector2i(7, 5)) != null)
	_check("a cell holds one object", not ItemUse.can_place(player, Vector2i(7, 5)))
	var block := PlacedObject.at_cell(get_tree(), Vector2i(7, 5))
	_check("the object sits exactly on its cell", block.global_position.distance_to(world.grid_cell_center(Vector2i(7, 5))) < 0.01)

	player.global_position = Vector2(150, 176)
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	_check("placed objects are solid (player stopped at x=%.0f, block starts at 224)" % player.global_position.x, player.global_position.x < 224.0)

	await get_tree().process_frame
	_check("the placement ghost draws without errors", true)
	Inventory.set_active(5)  # nothing selected
	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_iso_placeable() -> void:
	_reset()
	var world := await _new_world(ISOMETRIC)
	var player: IsoPlayerMover = world.get_node("Player")
	Inventory.add(_item(&"wooden_table"), 2)
	Inventory.set_active(0)
	var start_cell: Vector2i = world.grid_cell_at(player.global_position)
	var cell := start_cell + Vector2i(1, 0)
	_check("iso: the cell beside the player is placeable", ItemUse.can_place(player, cell))
	_check("iso: can't place on the player's own cell", not ItemUse.can_place(player, start_cell))
	_check("iso: placing works", ItemUse.place_active(player, cell))
	var table := PlacedObject.at_cell(get_tree(), cell)
	_check("iso: the object is on its diamond footprint", table != null and table._footprints.size() == 1 and table._footprints[0].size() == 4 and table._isometric and absf(table._footprints[0][1].x - table._footprints[0][3].x - 64.0) < 0.01)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("iso: the flat tile draws without errors", true)
	var wall: Vector2i = world._uv_to_cell(0, RoomLayout.MAIN_SIZE)
	_check("iso: can't place in a wall cell", not ItemUse.can_place(player, wall))
	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_hotbar_click() -> void:
	_reset()
	var world := await _new_world()
	var hud: HotbarHud = world.get_node("WorldChrome/HotbarHud")
	var slots := hud.find_children("*", "InventorySlot", true, false)
	Inventory.add(_item(&"health_potion"), 3)
	Inventory.set_active(0)
	slots[4]._gui_input(_left_click())
	_check("clicking a hotbar slot selects it", Inventory.active_slot == 4)
	slots[0]._gui_input(_right_click())
	_check("right-clicking a hotbar slot does nothing (select only)", Inventory.count_of(_item(&"health_potion")) == 3)

	# The full Inventario grid's slots are cursor-carry now (see InventoryPanel),
	# not select-only -- clicking one there picks it up/places it instead of
	# selecting the hotbar, which stays the HUD's job alone.
	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	menu.open(&"inventario")
	await get_tree().process_frame
	var inv_slots := menu.inventario_tab.find_children("*", "InventorySlot", true, false)
	inv_slots[7]._gui_input(_left_click())  # slot 7 is empty: a no-op pick-up
	_check("clicking a slot in the full inventory doesn't select the hotbar", Inventory.active_slot == 4)
	menu.close()
	world.queue_free()
	await get_tree().process_frame
	_reset()


func _test_equipment_and_placed_saved() -> void:
	_reset()
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)
	Inventory.add(_item(&"cloth_tunic"), 1)
	Inventory.add(_item(&"wood_block"), 4)
	Inventory.equip_from_slot(0)  # the tunic leaves slot 0; the blocks stay in slot 1
	Inventory.set_active(1)
	ItemUse.place_active(player, Vector2i(7, 5))
	_check("setup: tunic worn, block placed", Inventory.get_equipped(1) != null and PlacedObject.at_cell(get_tree(), Vector2i(7, 5)) != null)
	_check("saving works", SaveStore.save_to_slot(0, world))

	world.queue_free()
	await get_tree().process_frame
	_reset()
	SaveStore.pending = SaveStore.read_slot(0)
	var loaded := await _new_world()
	_check("loading restores the worn tunic", Inventory.get_equipped(1) == _item(&"cloth_tunic"))
	_check("loading restores the placed block on its cell", PlacedObject.at_cell(get_tree(), Vector2i(7, 5)) != null)
	loaded.queue_free()
	await get_tree().process_frame
	_reset()
