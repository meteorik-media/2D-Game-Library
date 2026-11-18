extends Node
## Repeatable Dialogic "chat" (see NPC.chat_timeline_path/_has_met,
## dialogic/timelines/npc_chat_placeholder.dtl): the FIRST Interact plays
## timeline_path's one-shot intro; every one after plays chat_timeline_path
## instead, granting a small Favor trickle capped at once per in-game day
## (Favor.add_favor_once_per_day()) so it can't be farmed by re-chatting.
##   <godot> --headless res://tests/chat_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const CHAT_TIMELINE := "res://dialogic/timelines/npc_chat_placeholder.dtl"
const CHAT_FAVOR := 5.0

var _failures := 0


func _ready() -> void:
	Favor.set_state({})

	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var yellow: NPC = world.get_node("YellowNPC")
	var player: Node2D = world.get_node("Player")

	# First Interact: the one-shot intro (has choices) -- pick the neutral
	# one so it leaves Favor untouched, isolating the chat's own effect below.
	await _talk(yellow, player)
	_check("first Interact plays the one-shot intro", Dialogic.current_timeline.resource_path == yellow.timeline_path)
	await _advance_past_choice(3)  # "Say nothing and step back" -- neutral
	await _wait_until_ended()
	_check("the neutral intro choice leaves favor untouched", is_equal_approx(Favor.get_points("Passerby"), 0.0))

	# Second Interact, same in-game day: chat instead of the intro, +5 favor.
	await _talk(yellow, player)
	_check("a later Interact plays the repeatable chat instead", Dialogic.current_timeline.resource_path == CHAT_TIMELINE)
	await _wait_until_ended()
	_check("chatting grants the flat trickle", is_equal_approx(Favor.get_points("Passerby"), CHAT_FAVOR))

	# Third Interact, STILL the same day: capped, no further favor.
	await _talk(yellow, player)
	await _wait_until_ended()
	_check("chatting again the same day doesn't grant it twice", is_equal_approx(Favor.get_points("Passerby"), CHAT_FAVOR))

	# A new in-game day: the trickle is available again.
	GameClock.current_day += 1
	await _talk(yellow, player)
	await _wait_until_ended()
	_check("a new day resets the cap", is_equal_approx(Favor.get_points("Passerby"), CHAT_FAVOR * 2.0))

	world.queue_free()
	await get_tree().process_frame
	Favor.set_state({})

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _talk(yellow: NPC, player: Node2D) -> void:
	yellow.interact(player)
	await get_tree().process_frame


func _advance_past_choice(button_index: int) -> void:
	await _advance_until(func() -> bool:
		return not get_tree().get_nodes_in_group("dialogic_choice_button").filter(func(b): return b.visible).is_empty()
	, 5.0)
	await get_tree().create_timer(0.3).timeout  # Choices.block_delay
	Dialogic.Choices.select_choice(button_index)


func _wait_until_ended() -> void:
	# A plain local `bool` reassigned from inside the lambda below wouldn't
	# actually mutate this outer variable -- GDScript lambdas capture locals
	# by value (see card_battler_test.gd/arcade_test.gd's own note on this).
	var flow := {"ended": false}
	Dialogic.timeline_ended.connect(func(): flow.ended = true, CONNECT_ONE_SHOT)
	await _advance_until(func() -> bool: return flow.ended, 5.0)


func _advance_until(done: Callable, timeout_sec: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if done.call():
			return true
		Dialogic.Inputs.dialogic_action.emit()
		await get_tree().process_frame
	return done.call()


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1
