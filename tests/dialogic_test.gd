extends Node
## Regression test for a scare in TODOs.txt: a fresh Dialogic.start() looked
## like its dialogue TEXT never rendered (name label showed, RichTextLabel
## stayed at 0 characters). Turned out not to be a bug -- Dialogic.start()
## on the "join Passerby" placeholder timeline runs the textbox's own show
## animation plus the character's join slide-in (event_character.gd's default
## animation_length, 0.5s) before the first Text event ever calls
## reveal_text() -- checking get_total_character_count() immediately (or
## within the same frame) legitimately sees 0, for under a second, which is
## what the original report caught. This test proves it resolves well inside
## a generous timeout instead of hanging forever.
##   <godot> --headless res://tests/dialogic_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const TIMEOUT_SEC := 3.0

var _failures := 0


func _ready() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var yellow: NPC = world.get_node("YellowNPC")
	var player: Node2D = world.get_node("Player")

	yellow.interact(player)

	var deadline := Time.get_ticks_msec() + int(TIMEOUT_SEC * 1000.0)
	var text_node: RichTextLabel = null
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var nodes := get_tree().get_nodes_in_group("dialogic_dialog_text")
		if nodes.size() > 0 and nodes[0].get_total_character_count() > 0:
			text_node = nodes[0]
			break

	_check("dialogue text renders within %.0fs of interact()" % TIMEOUT_SEC, text_node != null)
	if text_node:
		_check("name label shows the joined character", _name_label_text() == "Passerby")

	# Stop the still-running conversation and free the world first: quitting
	# mid-dialogue leaves its timers/tweens alive ("ObjectDB instances were
	# leaked at exit", intermittently).
	Dialogic.end_timeline(true)
	world.queue_free()
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout  # let any typing-sound playback finish
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _name_label_text() -> String:
	var nodes := get_tree().get_nodes_in_group("dialogic_name_label")
	return nodes[0].text if nodes.size() > 0 else ""


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1
