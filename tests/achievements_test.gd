extends Node
## Achievements (both the account-wide Steam-style list AND the per-save one
## layered under it -- see autoload/achievements.gd's own doc comment):
## report()/is_unlocked() idempotency, persistence to its own storage file
## (separate from SaveStore entirely), progress() for both boolean and
## numeric achievements, the signal-driven auto-unlocks (Gold/Favor/
## GameClock/Inventory), the clear_all_minigames auto-derivation once the
## last of the 6 individual minigame achievements lands, the unlock toast it
## spawns, and the SAVE-scoped state (is_unlocked_for_save()/set_save_state()/
## get_save_state_list()/reset_save_state()) SaveStore round-trips through a
## save file. Item.opens_achievements/opens_minimap PlacedObject wiring (the
## south room pedestals) and AchievementsScreen's two Scopes are covered in
## tests/rooms_test.gd instead, not duplicated here.
##   <godot> --headless res://tests/achievements_test.tscn

var _failures := 0


func _ready() -> void:
	Achievements.storage_path = "user://test_achievements.json"
	_reset()

	_test_report_and_is_unlocked()
	_test_progress_boolean()
	_test_persistence_round_trip()
	_test_gold_signal_unlock()
	_test_favor_signal_unlock()
	_test_day_started_signal_unlock()
	_test_equipment_signal_unlock()
	_test_clear_all_minigames_auto_derives()
	_test_report_sets_save_state_too()
	_test_save_state_round_trips()
	_test_reset_save_state_clears_only_save_not_global()
	_test_save_can_lag_behind_an_already_global_unlock()
	await _test_unlock_spawns_a_toast()

	_reset()
	# Let the unlock jingle finish: quitting mid-playback leaks its
	# AudioStreamPlayback instances ("ObjectDB instances were leaked at exit",
	# intermittently).
	await get_tree().create_timer(1.0).timeout
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


## Clears BOTH in-memory state and the test storage file -- every test starts
## from a genuinely empty slate, same as how bed_test.gd isolates SaveStore.
func _reset() -> void:
	Achievements._state = {}
	Achievements._save_state = {}
	Achievements._coliseo_best_seconds = 0.0
	if FileAccess.file_exists(Achievements.storage_path):
		DirAccess.remove_absolute(Achievements.storage_path)
	Gold.set_value(0)
	Favor.set_state({})
	GameClock.set_state({"day": 1, "elapsed": 0.0})


func _test_report_and_is_unlocked() -> void:
	_check("starts locked", not Achievements.is_unlocked(&"craft_first"))
	Achievements.report(&"craft_first")
	_check("report() unlocks it", Achievements.is_unlocked(&"craft_first"))
	_check("unlocked_count reflects it", Achievements.unlocked_count() == 1)

	var fire_count := {"n": 0}
	var counter := func(_id: StringName) -> void: fire_count["n"] += 1
	Achievements.unlocked.connect(counter)
	Achievements.report(&"craft_first")  # already unlocked -- must no-op
	Achievements.unlocked.disconnect(counter)
	_check("reporting an already-unlocked achievement is a no-op (no duplicate signal)", fire_count["n"] == 0)

	_reset()


func _test_progress_boolean() -> void:
	_check("a boolean achievement reads 0/1 while locked", Achievements.progress(&"craft_first") == Vector2i(0, 1))
	Achievements.report(&"craft_first")
	_check("...and 1/1 once unlocked", Achievements.progress(&"craft_first") == Vector2i(1, 1))

	# Unlocked globally but NOT in this save (e.g. earned in another save slot):
	# the per-save view must still read 0/1.
	Achievements.reset_save_state()
	_check("for_save: 0/1 when only unlocked globally", Achievements.progress(&"craft_first", true) == Vector2i(0, 1))
	Achievements.set_save_state([&"craft_first"])
	_check("for_save: 1/1 once this save has it", Achievements.progress(&"craft_first", true) == Vector2i(1, 1))
	_reset()


func _test_persistence_round_trip() -> void:
	Achievements.report(&"first_kill")
	Achievements.report(&"first_purchase")
	_check("writes to storage_path on report()", FileAccess.file_exists(Achievements.storage_path))

	# Simulate a fresh boot: wipe in-memory state and reload from disk.
	Achievements._state = {}
	_check("in-memory state really is empty before reload", not Achievements.is_unlocked(&"first_kill"))
	Achievements._load()
	_check("reload brings back every unlock", Achievements.is_unlocked(&"first_kill") and Achievements.is_unlocked(&"first_purchase"))
	_check("...and nothing that was never unlocked", not Achievements.is_unlocked(&"craft_first"))
	_reset()


func _test_gold_signal_unlock() -> void:
	_check("starts locked", not Achievements.is_unlocked(&"gold_100"))
	Gold.add(60)
	_check("60 gold isn't enough yet", not Achievements.is_unlocked(&"gold_100"))
	_check("progress reads 60/100", Achievements.progress(&"gold_100") == Vector2i(60, 100))
	Gold.add(40)
	_check("hitting 100 gold unlocks it via Gold.changed, with no direct report() call needed", Achievements.is_unlocked(&"gold_100"))
	_reset()


func _test_favor_signal_unlock() -> void:
	_check("starts locked", not Achievements.is_unlocked(&"favor_max"))
	Favor.add_level("npc_a", Favor.MAX_LEVEL - 2)  # level 1 -> MAX_LEVEL - 1
	_check("not yet at max level", not Achievements.is_unlocked(&"favor_max"))
	Favor.add_level("npc_a", 1)  # -> MAX_LEVEL
	_check("reaching MAX_LEVEL with any character unlocks it via Favor.favor_changed", Achievements.is_unlocked(&"favor_max"))
	_check("progress reads MAX_LEVEL/MAX_LEVEL", Achievements.progress(&"favor_max") == Vector2i(Favor.MAX_LEVEL, Favor.MAX_LEVEL))
	_reset()


func _test_day_started_signal_unlock() -> void:
	_check("starts locked", not Achievements.is_unlocked(&"first_sleep"))
	GameClock.set_state({"day": 1, "elapsed": 0.0})
	_check("day_started firing for day 1 itself (e.g. GameClock's own _ready()) does NOT unlock it", not Achievements.is_unlocked(&"first_sleep"))
	GameClock.add_days(1)
	_check("advancing past day 1 unlocks it via GameClock.day_started", Achievements.is_unlocked(&"first_sleep"))
	_reset()


func _test_equipment_signal_unlock() -> void:
	_check("starts locked", not Achievements.is_unlocked(&"first_equip"))
	Inventory.equipment_changed.emit()
	_check("Inventory.equipment_changed unlocks it", Achievements.is_unlocked(&"first_equip"))
	_reset()


func _test_clear_all_minigames_auto_derives() -> void:
	var all_ids: Array = Achievements.MINIGAME_ACHIEVEMENTS.values()
	for i in all_ids.size() - 1:
		Achievements.report(all_ids[i])
	_check("clear_all_minigames stays locked until the LAST individual one lands", not Achievements.is_unlocked(&"clear_all_minigames"))
	_check("clear_all_minigames progress reflects how many are in so far", Achievements.progress(&"clear_all_minigames") == Vector2i(all_ids.size() - 1, all_ids.size()))

	Achievements.report(all_ids[all_ids.size() - 1])
	_check("reporting the LAST individual minigame auto-unlocks clear_all_minigames too", Achievements.is_unlocked(&"clear_all_minigames"))
	_reset()


func _test_report_sets_save_state_too() -> void:
	_check("starts locked (save scope)", not Achievements.is_unlocked_for_save(&"craft_first"))
	Achievements.report(&"craft_first")
	_check("report() unlocks it for both scopes at once", Achievements.is_unlocked(&"craft_first") and Achievements.is_unlocked_for_save(&"craft_first"))
	_check("unlocked_count_for_save reflects it", Achievements.unlocked_count_for_save() == 1)
	_reset()


func _test_save_state_round_trips() -> void:
	Achievements.report(&"first_kill")
	Achievements.report(&"first_purchase")
	var saved_list := Achievements.get_save_state_list()
	_check("get_save_state_list holds exactly what was reported this save", saved_list.size() == 2)

	Achievements._save_state = {}
	_check("in-memory save state really is empty before restoring", not Achievements.is_unlocked_for_save(&"first_kill"))
	Achievements.set_save_state(saved_list)
	_check("set_save_state restores every id from the list", Achievements.is_unlocked_for_save(&"first_kill") and Achievements.is_unlocked_for_save(&"first_purchase"))
	# Global list is untouched by any of this -- it only ever changes via report().
	_check("global state is untouched by set_save_state", Achievements.is_unlocked(&"first_kill") and Achievements.is_unlocked(&"first_purchase"))
	_reset()


func _test_reset_save_state_clears_only_save_not_global() -> void:
	Achievements.report(&"craft_first")
	Achievements.reset_save_state()
	_check("reset_save_state clears the per-save flag (a brand new game)", not Achievements.is_unlocked_for_save(&"craft_first"))
	_check("...but the global (Steam-style) unlock stays permanent", Achievements.is_unlocked(&"craft_first"))
	_reset()


## The exact "Stardew per-save stats feed a Steam global list that never
## re-locks" scenario: an achievement already unlocked forever
## in a PREVIOUS save starts back at 0 in a brand new one, and reaching the
## same condition again in the new save catches its OWN save-state up
## without re-firing the unlock signal/toast (see report()'s own doc comment).
func _test_save_can_lag_behind_an_already_global_unlock() -> void:
	Achievements.report(&"gold_100")  # "previous save" reaches it
	Achievements.reset_save_state()  # "new game" starts
	_check("a fresh save starts at 0 even though it's already globally unlocked", not Achievements.is_unlocked_for_save(&"gold_100"))
	_check("...but the global list still shows it unlocked", Achievements.is_unlocked(&"gold_100"))

	var fire_count := {"n": 0}
	var counter := func(_id: StringName) -> void: fire_count["n"] += 1
	Achievements.unlocked.connect(counter)
	Achievements.report(&"gold_100")  # the new save reaches the same condition
	Achievements.unlocked.disconnect(counter)
	_check("catching up the new save's own progress does NOT re-fire the unlock signal", fire_count["n"] == 0)
	_check("...but the new save's own state DOES catch up", Achievements.is_unlocked_for_save(&"gold_100"))
	_reset()


## Achievements.unlocked spawns an AchievementToast straight onto
## get_tree().root (see its _show_toast()) -- confirms one actually appears
## and is a real AchievementToast, not that its fade/sound timing (covered
## by eye in the scratch preview, not worth a slow real-time test here).
func _test_unlock_spawns_a_toast() -> void:
	# Every earlier test's report() call queued its own deferred toast spawn
	# (see Achievements._show_toast()) but this is the test run's FIRST
	# `await`, so none of that backlog has flushed yet -- let it flush and
	# sweep it away first, so "before" genuinely starts at 0.
	await get_tree().process_frame
	await get_tree().process_frame
	for n in get_tree().root.get_children():
		if n is AchievementToast:
			n.queue_free()
	await get_tree().process_frame

	var before := get_tree().root.get_children().filter(func(n: Node) -> bool: return n is AchievementToast).size()
	Achievements.report(&"craft_first")
	# The toast spawns via call_deferred (see Achievements._show_toast()'s own
	# doc comment on why) -- 2 frames to be safely past both the deferred-call
	# flush and the toast's own setup().
	await get_tree().process_frame
	await get_tree().process_frame
	var toasts := get_tree().root.get_children().filter(func(n: Node) -> bool: return n is AchievementToast)
	_check("unlocking an achievement spawns exactly one new AchievementToast on the tree root", toasts.size() == before + 1)
	for t in toasts:
		(t as Node).queue_free()
	await get_tree().process_frame
	_reset()
