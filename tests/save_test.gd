extends Node
## Save/load round trip (world, clock, player, inventory, defeated NPCs), the
## slot picker screen, the hotbar (default keys, HUD, using items) and that the
## pause menu frame hugs the Inventario tab.
##   <godot> --headless res://tests/save_test.tscn

var _failures := 0
var _potion: Item = ItemDb.get_item(&"health_potion")
var _key: Item = ItemDb.get_item(&"rusty_key")


func _ready() -> void:
	SaveStore.save_dir = "user://test_saves"
	_cleanup()

	await _test_hotbar()
	await _test_menu_frame()
	await _test_save_roundtrip()
	await _test_slot_screen()
	await _test_save_overwrite_confirm()
	await _test_delete_slot_and_new_game()
	_test_bad_files()

	_cleanup()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _cleanup() -> void:
	for i in SaveStore.SLOT_COUNT:
		SaveStore.delete_slot(i)
	SaveStore.pending = {}
	SaveStore.defeated.clear()


func _new_world(path := "res://scenes/worlds/topdown_world/topdown_world.tscn") -> Node:
	var world: Node = load(path).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame  # apply_pending() is deferred
	return world


func _fire_action(action: StringName) -> void:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


func _test_hotbar() -> void:
	# Physical keys: 1..9, 0, then the two keys after it (Minus/Equal = ' and ¿ on Latin American).
	var expected := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
	var ok := true
	for i in 12:
		ok = ok and Keybinds.get_binding_code(StringName("hotbar_%d" % (i + 1)), "key") == expected[i]
	_check("12 hotbar actions default to the number row, in a straight line from 1", ok)
	_check("all 12 hotbar actions are rebindable", Keybinds.REBINDABLE_BINDINGS.filter(func(b: Array) -> bool: return String(b[0]).begins_with("hotbar_")).size() == 12)

	Inventory.clear()
	Inventory.add(_potion, 2)
	var world := await _new_world()
	var player: Player = world.get_node("Player")
	var hud: HotbarHud = world.get_node("WorldChrome/HotbarHud")
	var slots := hud.find_children("*", "InventorySlot", true, false)
	_check("hotbar HUD shows 12 click-to-select slots", slots.size() == 12 and slots.all(func(s: InventorySlot) -> bool: return s.select_only and s.mouse_filter == Control.MOUSE_FILTER_STOP))
	_check("hotbar slots show their keys (1 .. )", slots[0]._hotkey_label.visible and slots[0]._hotkey_label.text == "1")

	player.take_damage(50)
	Inventory.set_active(3)
	_fire_action(&"hotbar_1")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("pressing hotbar_1 only SELECTS slot 1 -- the potion isn't used (hp %d, potions %d)" % [player.get_health().hp, Inventory.count_of(_potion)], Inventory.active_slot == 0 and player.get_health().hp == 50 and Inventory.count_of(_potion) == 2)
	_fire_action(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("interact then uses the selected potion (hp %d, potions left %d)" % [player.get_health().hp, Inventory.count_of(_potion)], player.get_health().hp == 90 and Inventory.count_of(_potion) == 1)
	_fire_action(&"hotbar_2")  # empty slot: nothing happens, no error
	await get_tree().process_frame

	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_menu_frame() -> void:
	var world := await _new_world()
	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	menu.open(&"inventario")
	await get_tree().process_frame
	await get_tree().process_frame
	var content: Control = menu.inventario_tab.get_parent()
	var row: Control = menu.inventario_tab.get_child(0)
	var wanted: Vector2 = row.get_combined_minimum_size()
	_check("Inventario content fits its area with no dead space (%s in %s)" % [wanted, content.size], absf(content.size.y - wanted.y) < 1.0 and absf(content.size.x - wanted.x) < 1.0)
	menu.close()
	world.queue_free()
	await get_tree().process_frame


func _test_save_roundtrip() -> void:
	Inventory.clear()
	Inventory.add(_potion, 3)
	Inventory.add(_key, 1)
	GameClock.set_state({"day": 3, "elapsed": 2.5})
	var world_a := await _new_world()
	var player: Player = world_a.get_node("Player")
	player.global_position = Vector2(200, 176)
	player.take_damage(35)
	world_a.get_node("HostileNPC").take_damage(999)
	_check("hostile defeat is reported for saving", SaveStore.defeated.has("HostileNPC"))
	Achievements.report(&"first_kill")
	_check("saving works", SaveStore.save_to_slot(1, world_a) and SaveStore.has_save(1) and not SaveStore.has_save(0))

	world_a.queue_free()
	await get_tree().process_frame
	# Wipe everything the save should restore.
	Inventory.clear()
	GameClock.set_state({"day": 1, "elapsed": 0.0})
	SaveStore.defeated.clear()
	Achievements.reset_save_state()

	SaveStore.pending = SaveStore.read_slot(1)  # what load_slot() stashes before the scene change
	var world_b := await _new_world()
	var player_b: Player = world_b.get_node("Player")
	_check("loaded: player position (%s)" % player_b.global_position, player_b.global_position.distance_to(Vector2(200, 176)) < 1.0)
	_check("loaded: player hp 65", player_b.get_health().hp == 65)
	_check("loaded: inventory (3 potions, 1 key)", Inventory.count_of(_potion) == 3 and Inventory.count_of(_key) == 1)
	_check("loaded: clock (day %d, %.1fh in)" % [GameClock.current_day, GameClock.elapsed_hours_today], GameClock.current_day == 3 and absf(GameClock.elapsed_hours_today - 2.5) < 0.05)  # the clock keeps ticking
	var hostile := world_b.get_node_or_null("HostileNPC")
	_check("loaded: the defeated hostile stays gone", hostile == null or hostile.is_queued_for_deletion())
	_check("loaded: the friendly NPC is untouched", world_b.get_node_or_null("NPC") != null)
	_check("loaded: this save's own achievement progress (first_kill)", Achievements.is_unlocked_for_save(&"first_kill"))
	_check("pending is consumed", SaveStore.pending.is_empty())

	player_b.take_damage(999)
	_check("can't save while defeated", not SaveStore.save_to_slot(2, world_b) and not SaveStore.has_save(2))

	world_b.queue_free()
	await get_tree().process_frame

	# A brand new game (no pending data) starts this save's own achievement
	# progress back at zero -- see SaveStore.apply_pending()'s fresh-start branch.
	SaveStore.pending = {}
	var world_c := await _new_world()
	_check("a fresh world (no pending data) resets this save's own achievement progress", not Achievements.is_unlocked_for_save(&"first_kill"))
	world_c.queue_free()
	await get_tree().process_frame

	Inventory.clear()
	Achievements.reset_save_state()


func _test_slot_screen() -> void:
	var screen := SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.LOAD)
	await get_tree().process_frame
	await get_tree().process_frame
	var buttons := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("Cargar"))
	_check("slot screen has one button per slot", buttons.size() == SaveStore.SLOT_COUNT)
	_check("Cargar is enabled only for the filled slot (slot 2)", buttons[0].disabled and not buttons[1].disabled and buttons[2].disabled)
	screen.close()
	await get_tree().process_frame


## Saving into an already-occupied slot asks "¿Sobrescribir?" first instead of
## overwriting immediately -- Cancelar backs out untouched, Sí actually saves.
func _test_save_overwrite_confirm() -> void:
	Inventory.clear()
	var world := await _new_world()
	_check("slot 0 starts with a real save to overwrite", SaveStore.save_to_slot(0, world))
	var first_saved_at: String = SaveStore.read_slot(0).get("saved_at", "")

	var screen := SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.SAVE)
	await get_tree().process_frame
	await get_tree().process_frame
	var guardar := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Guardar")
	_check("every slot shows a plain Guardar button before pressing one", guardar.size() == SaveStore.SLOT_COUNT)
	guardar[0].pressed.emit()
	await get_tree().process_frame

	var cancelar := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Cancelar")
	_check("pressing Guardar on a filled slot asks to confirm instead of saving immediately", cancelar.size() == 1 and SaveStore.read_slot(0).get("saved_at", "") == first_saved_at)

	cancelar[0].pressed.emit()
	await get_tree().process_frame
	guardar = screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Guardar")
	_check("Cancelar backs out untouched, the row goes back to a plain Guardar button", guardar.size() == SaveStore.SLOT_COUNT and SaveStore.read_slot(0).get("saved_at", "") == first_saved_at)

	guardar[0].pressed.emit()
	await get_tree().process_frame
	var si := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Sí")
	_check("confirming shows exactly one Sí button", si.size() == 1)
	si[0].pressed.emit()
	await get_tree().process_frame
	_check("confirming with Sí actually saves (status message + back to a plain Guardar row)",
			screen._status.text == "Partida guardada." and screen.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Guardar"))

	screen.close()
	await get_tree().process_frame
	world.queue_free()
	await get_tree().process_frame
	Inventory.clear()


func _test_bad_files() -> void:
	DirAccess.make_dir_recursive_absolute(SaveStore.save_dir)
	var f := FileAccess.open(SaveStore.slot_path(2), FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	_check("a corrupt save file reads as empty instead of crashing", SaveStore.read_slot(2).is_empty())
	SaveStore.delete_slot(1)
	_check("delete_slot empties the slot", not SaveStore.has_save(1))


## The slot screen's Borrar button (asks "¿Borrar?" first, only enabled on a
## filled slot) and SaveStore.start_new_game() wiping the autoload state a
## previous run left behind.
func _test_delete_slot_and_new_game() -> void:
	var world := await _new_world()
	SaveStore.save_to_slot(0, world)
	var screen := SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.LOAD)
	await get_tree().process_frame
	await get_tree().process_frame
	var borrar := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Borrar")
	_check("one Borrar button per slot, enabled only where a save exists", borrar.size() == SaveStore.SLOT_COUNT and not borrar[0].disabled and borrar[2].disabled)
	borrar[0].pressed.emit()
	await get_tree().process_frame
	_check("Borrar asks to confirm first, the save is still there", SaveStore.has_save(0))
	var cancelar := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Cancelar")
	cancelar[0].pressed.emit()
	await get_tree().process_frame
	borrar = screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Borrar")
	borrar[0].pressed.emit()
	await get_tree().process_frame
	var si := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Sí")
	si[0].pressed.emit()
	await get_tree().process_frame
	_check("confirming with Sí deletes the slot (and its backup)", not SaveStore.has_save(0) and not FileAccess.file_exists(SaveStore.slot_backup_path(0)))
	screen.close()
	await get_tree().process_frame
	world.queue_free()
	await get_tree().process_frame

	Gold.set_state({"value": 99})
	Favor.add_favor("Passerby", 50.0)
	Inventory.add(ItemDb.get_item(&"apple"), 3)
	GameClock.add_days(4)
	SaveStore.start_new_game()
	_check("start_new_game() resets gold, favor, inventory and the clock",
		Gold.value == 0 and Favor.get_points("Passerby") == 0.0 and Inventory.count_of(ItemDb.get_item(&"apple")) == 0 and GameClock.current_day == 1)
