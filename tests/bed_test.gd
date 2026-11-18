extends Node
## The bed's sleep confirmation (SleepConfirmScreen, opened by
## PlacedObject.interact()'s `sleeps` branch -- see rooms_test.gd for the
## fixture spawn + interact-targeting wiring itself, not duplicated here):
## Sí skips to the next day and autosaves, Cancelar/closing does neither.
## Also SaveStore's active_slot tracking (loaded-or-last-manually-saved slot,
## reset at every session boundary) and its save-file backup rotation (a
## corrupt/interrupted write shouldn't cost the whole slot).
##   <godot> --headless res://tests/bed_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _ready() -> void:
	SaveStore.save_dir = "user://test_saves"
	_cleanup()

	await _test_sleep_confirm_screen()
	_test_active_slot_tracking()
	await _test_backup_rotation()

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
	SaveStore.active_slot = 0


func _new_world() -> Node:
	var world: Node = load(TOPDOWN).instantiate()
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


func _find_button(root: Node, text: String) -> Button:
	return root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text).front()


func _test_sleep_confirm_screen() -> void:
	GameClock.set_state({"day": 3, "elapsed": 5.0})
	var world := await _new_world()
	var player: Player = world.get_node("Player")

	# Cancelar: nothing happens, and the confirmation goes away.
	var screen := SleepConfirmScreen.open(player)
	await get_tree().process_frame
	_check("opening locks player movement", player._movement_locked)
	var cancel := _find_button(screen, "Cancelar")
	_check("shows a Sí and a Cancelar button", _find_button(screen, "Sí") != null and cancel != null)
	cancel.pressed.emit()
	await get_tree().process_frame
	_check("Cancelar closes it with no side effects (still day 3, 5h in)", get_tree().get_nodes_in_group("sleep_confirm_screen").is_empty() and GameClock.current_day == 3 and absf(GameClock.elapsed_hours_today - 5.0) < 0.05)
	_check("Cancelar unlocks movement again", not player._movement_locked)
	_check("Cancelar doesn't autosave", not SaveStore.has_save(SaveStore.active_slot))

	# ui_cancel (Esc) closes it the exact same way as Cancelar.
	SleepConfirmScreen.open(player)
	await get_tree().process_frame
	_fire_action(&"ui_cancel")
	# The injected event is delivered on a later frame than the one it was
	# sent in, so wait (bounded) for the screen to actually close.
	for i in 10:
		await get_tree().process_frame
		if get_tree().get_nodes_in_group("sleep_confirm_screen").is_empty():
			break
	_check("Esc (ui_cancel) closes it too, same as Cancelar", get_tree().get_nodes_in_group("sleep_confirm_screen").is_empty() and GameClock.current_day == 3)

	# Sí: skips to the next day AND autosaves.
	SleepConfirmScreen.open(player)
	await get_tree().process_frame
	var yes := _find_button(get_tree().get_nodes_in_group("sleep_confirm_screen")[0], "Sí")
	yes.pressed.emit()
	await get_tree().process_frame
	_check("Sí skips to the next day (day 4, reset to the day's start)", GameClock.current_day == 4 and GameClock.elapsed_hours_today < 0.05)
	_check("Sí closes the confirmation and unlocks movement", get_tree().get_nodes_in_group("sleep_confirm_screen").is_empty() and not player._movement_locked)
	_check("Sí autosaves to SaveStore.active_slot", SaveStore.has_save(SaveStore.active_slot) and SaveStore.read_slot(SaveStore.active_slot).get("clock", {}).get("day") == 4)

	world.queue_free()
	await get_tree().process_frame
	GameClock.set_state({"day": 1, "elapsed": 0.0})


## active_slot is the loaded slot by default, or whichever slot got manually
## saved to instead if that happened this session -- and resets to
## 0 at every session boundary (MainMenu's own _ready()) so a stale slot from
## a PREVIOUS playthrough can't leak into a fresh one. load_slot() itself
## isn't exercised here -- it calls change_scene_to_file(), which would tear
## down this whole test run (same reason no other test file calls it either,
## see TODOs.txt's own note on worlds_smoke_test.gd) -- but it sets
## active_slot with the exact same one-line assignment save_to_slot() does,
## so that half is covered by the save_to_slot() checks below instead.
func _test_active_slot_tracking() -> void:
	_check("active_slot defaults to 0", SaveStore.active_slot == 0)

	SaveStore.active_slot = 1  # simulates having just loaded slot 2 (index 1)
	_check("simulating a load: active_slot reflects the loaded slot", SaveStore.active_slot == 1)

	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	SaveStore.save_to_slot(2, world)
	_check("manually saving elsewhere DURING the session overrides the loaded slot", SaveStore.active_slot == 2)
	world.queue_free()

	var menu: Control = load("res://scenes/main_menu/main_menu.tscn").instantiate()
	add_child(menu)
	_check("returning to MainMenu resets active_slot to the default (session boundary)", SaveStore.active_slot == 0)
	menu.queue_free()


## A corrupt or interrupted write shouldn't cost the whole slot -- every
## save_to_slot() call (autosave included, since autosave() is just that same
## method) rolls whatever was already there into a `.old` backup FIRST (see
## its own comment), and read_slot() falls back to that backup if the primary
## is missing or unreadable.
func _test_backup_rotation() -> void:
	SaveStore.delete_slot(0)  # a clean slate -- _test_sleep_confirm_screen() already left a save here
	GameClock.set_state({"day": 5, "elapsed": 0.0})
	var world := await _new_world()

	SaveStore.save_to_slot(0, world)
	_check("first save: no backup yet (nothing to roll over)", not FileAccess.file_exists(SaveStore.slot_backup_path(0)))

	GameClock.set_state({"day": 6, "elapsed": 0.0})
	SaveStore.save_to_slot(0, world)
	_check("second save: the FIRST save's content rolled into the backup file", FileAccess.file_exists(SaveStore.slot_backup_path(0)))

	var backup_json := JSON.new()
	backup_json.parse(FileAccess.get_file_as_string(SaveStore.slot_backup_path(0)))
	_check("...and the backup really is the OLDER save (day 5, not 6)", (backup_json.data as Dictionary).get("clock", {}).get("day") == 5)
	_check("the primary file itself is the newer save (day 6)", SaveStore.read_slot(0).get("clock", {}).get("day") == 6)

	# Corrupt the primary -- read_slot() should fall back to the (day 5) backup.
	var f := FileAccess.open(SaveStore.slot_path(0), FileAccess.WRITE)
	f.store_string("{ not valid json")
	f.close()
	_check("a corrupt primary falls back to the backup instead of losing the slot", SaveStore.read_slot(0).get("clock", {}).get("day") == 5)

	SaveStore.delete_slot(0)
	_check("delete_slot() removes the backup too, not just the primary", not FileAccess.file_exists(SaveStore.slot_path(0)) and not FileAccess.file_exists(SaveStore.slot_backup_path(0)))

	world.queue_free()
	await get_tree().process_frame
	GameClock.set_state({"day": 1, "elapsed": 0.0})
