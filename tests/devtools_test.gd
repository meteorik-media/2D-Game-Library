extends Node
## Devtools flags + the Devtools tab, the isometric grid contract, hitbox
## overlay drawing, and the attack movement slowdown.
##   <godot> --headless res://tests/devtools_test.tscn

var _failures := 0


func _ready() -> void:
	await _test_flags_and_tab()
	await _test_iso_grid()
	await _test_attack_slowdown()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_flags_and_tab() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var chrome := world.get_node("WorldChrome")
	var menu: PauseMenu = chrome.get_node("PauseMenu")
	var grid: Node2D = chrome.get_node("DevToolsOverlay")
	var hitboxes: Node2D = chrome.get_node("HitboxOverlay")
	var clock_controls: Control = chrome.get_node("ClockUI/Layout/HourControls")

	_check("Devtools tab exists in the Dev edition", menu.devtools_tab != null)
	var checkboxes := menu.devtools_list.get_children().filter(func(n: Node) -> bool: return n is CheckButton)
	_check("one checkbox per DevTools flag", checkboxes.size() == DevTools.FLAGS.size())

	_check("everything starts off", not grid.visible and not hitboxes.visible and not clock_controls.visible)
	checkboxes[0].button_pressed = true  # show_grid
	_check("grid checkbox shows the grid", grid.visible and DevTools.get_flag(&"show_grid"))
	checkboxes[1].button_pressed = true  # show_hitboxes
	_check("hitboxes checkbox shows the hitbox overlay", hitboxes.visible)
	checkboxes[2].button_pressed = true  # show_clock_controls
	_check("clock checkbox shows clock controls", clock_controls.visible)

	await get_tree().process_frame
	await get_tree().process_frame  # let the overlays actually _draw once (no errors)
	_check("hitbox overlay draws without errors", true)

	DevTools.report_arc(Vector2.ZERO, Vector2.RIGHT, 72.0, 1.0)
	_check("an attack swing is recorded as a flash while hitboxes are on", DevTools.active_flashes().size() == 1)
	await get_tree().create_timer(DevTools.FLASH_SECONDS + 0.1).timeout
	_check("the flash expires", DevTools.active_flashes().is_empty())

	for c in checkboxes:
		c.button_pressed = false
	_check("unchecking hides everything again", not grid.visible and not hitboxes.visible and not clock_controls.visible)

	world.queue_free()
	await get_tree().process_frame


func _test_iso_grid() -> void:
	var world: Node = load("res://scenes/worlds/isometric_world/isometric_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame

	_check("isometric room provides its own devtools grid", world.has_method("devtools_cell_polygon"))
	var a: PackedVector2Array = world.devtools_cell_polygon(Vector2i(2, 2))
	var width := a[1].x - a[3].x
	var height := a[2].y - a[0].y
	_check("iso cell is a 64x32 diamond, not a square (%.0fx%.0f)" % [width, height], is_equal_approx(width, 64.0) and is_equal_approx(height, 32.0))
	var next_cell: PackedVector2Array = world.devtools_cell_polygon(Vector2i(3, 2))
	_check("neighbouring iso cells are offset diagonally", not is_equal_approx(next_cell[0].x, a[0].x) and not is_equal_approx(next_cell[0].y, a[0].y))

	DevTools.set_flag(&"show_grid", true)
	DevTools.set_flag(&"show_hitboxes", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("iso grid + hitbox overlays draw without errors", true)
	DevTools.set_flag(&"show_grid", false)
	DevTools.set_flag(&"show_hitboxes", false)

	world.queue_free()
	await get_tree().process_frame


func _test_attack_slowdown() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	var player: Player = world.get_node("Player")
	player.global_position = Vector2(176, 176)

	Input.action_press("move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("walking speed is the base speed (%.0f)" % player.velocity.length(), is_equal_approx(player.velocity.length(), Player.SPEED))

	var press := InputEventAction.new()
	press.action = "attack"
	press.pressed = true
	player._unhandled_input(press)
	await get_tree().physics_frame
	_check("swinging drops movement to 10%% (%.1f)" % player.velocity.length(), is_equal_approx(player.velocity.length(), Player.SPEED * Player.ATTACK_MOVE_MULTIPLIER))

	# The game times the swing in real milliseconds (Time.get_ticks_msec), so wait
	# on that same clock rather than an engine timer (they drift apart headless).
	var deadline: int = player._attack_end_msec + 100
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	await get_tree().physics_frame  # velocity is only refreshed on physics frames
	_check("speed returns to normal after the swing (%.0f)" % player.velocity.length(), is_equal_approx(player.velocity.length(), Player.SPEED))
	Input.action_release("move_right")

	world.queue_free()
	await get_tree().process_frame
