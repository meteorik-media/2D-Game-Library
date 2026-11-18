extends Node
## Sprint detection (hold Shift / double-tap) and NPC step pacing vs the
## player's walk speed.
##   <godot> --headless res://tests/movement_test.tscn

var _failures := 0


func _ready() -> void:
	_test_sprint_hold()
	_test_sprint_double_tap()
	await _test_npc_pace()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _tap(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _test_sprint_hold() -> void:
	var s := SprintDetector.new()
	Input.action_press("sprint")
	_check("holding sprint while idle doesn't sprint", not s.is_sprinting())
	Input.action_press("move_right")
	_check("sprint + move sprints", s.is_sprinting())
	Input.action_release("sprint")
	_check("releasing sprint stops it", not s.is_sprinting())
	Input.action_release("move_right")


func _test_sprint_double_tap() -> void:
	var s := SprintDetector.new()
	Input.action_press("move_right")
	s.handle_event(_tap("move_right"))
	_check("single tap doesn't sprint", not s.is_sprinting())
	s.handle_event(_tap("move_right"))
	_check("double tap sprints", s.is_sprinting())
	Input.action_release("move_right")
	_check("releasing movement ends double-tap sprint", not s.is_sprinting())
	Input.action_press("move_right")
	_check("next fresh press doesn't sprint", not s.is_sprinting())
	Input.action_release("move_right")


func _test_npc_pace() -> void:
	var actor := GridActor.new()
	add_child(actor)
	var cell := func(c: Vector2i) -> Vector2: return Vector2(c) * 64.0
	actor.setup(Vector2i.ZERO, cell, func(_c: Vector2i) -> bool: return true)

	var expected := 64.0 / Player.SPEED
	actor.try_step(Vector2i(1, 0))
	await get_tree().create_timer(expected * 0.5).timeout
	_check("NPC still mid-step at half the walking time", actor.is_moving())
	await get_tree().create_timer(expected * 0.75).timeout
	_check("NPC finished its 64px step in ~64/Player.SPEED s (%.2fs)" % expected, not actor.is_moving())
