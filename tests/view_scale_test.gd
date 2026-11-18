extends Node
## The two view options: the GUI scale (Window.content_scale_factor, 4 fixed
## steps) and the separate world zoom, with the world cameras compensated so
## the GUI scale never changes the world's own size -- plus the scroll safety
## nets that keep tall panels reachable on the smaller logical viewport a
## bigger GUI scale leaves. Restores both options at the end (they persist).
##   <godot> --headless res://tests/view_scale_test.tscn

var _failures := 0


func _ready() -> void:
	OptionsStore.set_ui_scale(OptionsStore.DEFAULT_UI_SCALE)
	OptionsStore.set_world_zoom(OptionsStore.DEFAULT_WORLD_ZOOM)

	_check("defaults: 100% GUI, world zoom 1.6", is_equal_approx(OptionsStore.ui_scale, 1.0) and is_equal_approx(OptionsStore.world_zoom, 1.6))
	_check("default camera zoom is exactly the old hardcoded 1.6", is_equal_approx(OptionsStore.camera_zoom().x, 1.6))

	var camera := Camera2D.new()
	add_child(camera)
	camera.make_current()
	await get_tree().process_frame

	OptionsStore.set_ui_scale(1.5)
	_check("the GUI scale drives content_scale_factor", is_equal_approx(get_tree().root.content_scale_factor, 1.5))
	_check("...and the current camera is compensated (1.6 / 1.5) so the world keeps its size", is_equal_approx(camera.zoom.x, 1.6 / 1.5))

	OptionsStore.set_ui_scale(1.1)
	_check("a scale outside the fixed steps is ignored", is_equal_approx(OptionsStore.ui_scale, 1.5))

	OptionsStore.set_world_zoom(1.0)
	_check("the world zoom is its own option: the camera follows it live", is_equal_approx(camera.zoom.x, 1.0 / 1.5) and is_equal_approx(OptionsStore.ui_scale, 1.5))
	OptionsStore.set_world_zoom(99.0)
	_check("the world zoom clamps to its max", is_equal_approx(OptionsStore.world_zoom, OptionsStore.WORLD_ZOOM_MAX))
	OptionsStore.set_world_zoom(-5.0)
	_check("...and to its min", is_equal_approx(OptionsStore.world_zoom, OptionsStore.WORLD_ZOOM_MIN))

	OptionsStore.set_world_zoom(1.2)
	var late := Camera2D.new()
	add_child(late)
	_check("a camera entering the tree later gets the saved zoom too", is_equal_approx(late.zoom.x, 1.2 / 1.5))

	# Persistence: wipe the in-memory values, reload from disk.
	OptionsStore.ui_scale = 1.0
	OptionsStore.world_zoom = 1.6
	OptionsStore._load()
	_check("both options round-trip through options.cfg", is_equal_approx(OptionsStore.ui_scale, 1.5) and is_equal_approx(OptionsStore.world_zoom, 1.2))

	# Opciones shows both controls, reflecting the current values.
	var box := VBoxContainer.new()
	add_child(box)
	OptionsScreen.build_controls(box)
	var scale_buttons: Array = box.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.ends_with("%"))
	_check("Opciones has one button per GUI scale step", scale_buttons.size() == OptionsStore.UI_SCALES.size())
	_check("...with the current one pressed", scale_buttons.filter(func(b: Button) -> bool: return b.button_pressed).map(func(b: Button) -> String: return b.text) == ["150%"])
	var zoom_sliders: Array = box.find_children("*", "HSlider", true, false).filter(func(s: HSlider) -> bool: return is_equal_approx(s.max_value, OptionsStore.WORLD_ZOOM_MAX) and s.min_value < 1.0)
	_check("...and a world-zoom slider at the current zoom", zoom_sliders.size() == 1 and is_equal_approx((zoom_sliders[0] as HSlider).value, 1.2))
	box.queue_free()

	# A tall ScreenBase panel scrolls instead of overflowing the (now smaller) viewport.
	var options: OptionsScreen = load("res://scenes/screens/options_screen.tscn").instantiate()
	add_child(options)
	await get_tree().process_frame
	await get_tree().process_frame
	var viewport_h := options.get_viewport_rect().size.y
	# Force a panel taller than any viewport, whatever size this run's window is.
	for n in 60:
		options.body.add_child(UiKit.label("filler %d" % n))
	await get_tree().process_frame
	await get_tree().process_frame
	_check("a tall panel's scroll area is capped to the viewport", options._scroll.custom_minimum_size.y <= viewport_h - 100.0)
	_check("...while the content inside is taller than it (so it scrolls)", options.body.get_combined_minimum_size().y > options._scroll.custom_minimum_size.y)
	options.queue_free()

	OptionsStore.set_ui_scale(1.0)
	OptionsStore.set_world_zoom(OptionsStore.DEFAULT_WORLD_ZOOM)
	_check("restored to the defaults", is_equal_approx(get_tree().root.content_scale_factor, 1.0) and is_equal_approx(camera.zoom.x, 1.6))

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1
