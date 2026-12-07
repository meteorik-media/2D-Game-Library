extends Node
## Dialogue portraits: the look options, the animation states and the textbox in a real talk.
##   <godot> --headless res://tests/portrait_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _finish() -> void:
	print("
" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _ready() -> void:
	var view := PortraitView.new()
	add_child(view)
	view.set_look(PortraitLooks.default_look("someone"))
	for mood: String in PortraitView.MOODS:
		view._blink_in = 100.0  # no blink in the middle of the check
		view.set_mood(mood)
		for i in 5:
			view._process(0.2)
		_check("mood %s settles on its own eyes" % mood, view.eye_frame() == "face_%s" % mood)
	view.talking = true
	var shapes := {}
	for i in 30:
		view._process(0.2)
		shapes[view.mouth_frame()] = true
	_check("talking moves the mouth through open shapes", shapes.size() > 1 and not shapes.has("mouth_1"))
	view.set_mood("nonsense")
	_check("unknown mood is neutral", view.mood == "neutral")

	await get_tree().process_frame
	var maker := PortraitMaker.open("test_key")
	await get_tree().process_frame
	var before: String = maker.look["hair_color"]
	maker.step("hair_color", 1)
	_check("maker changes and saves a color", PortraitLooks.get_look("test_key")["hair_color"] != before)
	maker.step("accessory", 1)
	maker.step("hair", 1)
	maker.queue_free()
	view.queue_free()

	var world: Node = (load(TOPDOWN) as PackedScene).instantiate()
	add_child(world)
	await get_tree().process_frame
	world.get_node("YellowNPC").interact(world.get_node("Player"))
	var box: Node = null
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline and (box == null or box.portrait.mood != "happy"):
		await get_tree().process_frame
		box = get_tree().root.find_child("DialogicLayout_Portrait", true, false)
		if box != null:
			var layers := box.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return "portrait" in n)
			box = layers[0] if not layers.is_empty() else null
	_check("the portrait textbox shows the line's mood", box != null and box.portrait.mood == "happy")
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw if DisplayServer.get_name() != "headless" else get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("user://portrait_test.png")
	Dialogic.end_timeline(true)
	world.queue_free()
	await get_tree().create_timer(1.0).timeout
	_finish()
