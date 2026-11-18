extends Node
## Favor system: leveling math in isolation, plus an end-to-end pass through
## npc_intro_placeholder.dtl's real Dialogic choices (see NPC.gd's
## interact()) to prove a choice's `do Favor.add_favor(...)` call actually
## lands -- the whole reason Favor was ported in was to have something real
## to drive Dialogic's choice/call events with (see TODOs.txt).
##   <godot> --headless res://tests/favor_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _ready() -> void:
	_test_leveling_math()
	await _test_dialogue_choice_calls_favor()
	await _test_social_tab_ui()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_leveling_math() -> void:
	Favor.set_state({})

	Favor.add_favor("Test", 250.0)
	_check("250 points at 100/level lands on level 3, 50 leftover",
		Favor.get_level("Test") == 3 and is_equal_approx(Favor.get_points("Test"), 50.0))

	Favor.add_favor("Test", -30.0)
	_check("negative amount docks points without delevelling",
		Favor.get_level("Test") == 3 and is_equal_approx(Favor.get_points("Test"), 20.0))

	Favor.add_favor("Test", -1000.0)
	_check("points clamp at 0, never negative", is_equal_approx(Favor.get_points("Test"), 0.0))

	Favor.set_state({})
	Favor.add_level("Test", 2)
	_check("add_level jumps whole tiers and resets points",
		Favor.get_level("Test") == 3 and is_equal_approx(Favor.get_points("Test"), 0.0))

	var state := Favor.get_state()
	Favor.set_state({})
	_check("cleared state reads back to the level-1 default", Favor.get_level("Test") == 1)
	Favor.set_state(state)
	_check("set_state restores a prior snapshot", Favor.get_level("Test") == 3)

	Favor.set_state({})


## Drives NPC.interact() -> Dialogic exactly like a real Interact click,
## picks the first choice ("Ask what this place is", +20 favor per the
## timeline), and confirms Favor actually moved. Advancing uses the same
## `dialogic_action` signal a real click/Enter press feeds into (see
## subsystem_input.gd) -- emitted on a loop since skipping a still-revealing
## line and actually advancing a finished one are the same input.
func _test_dialogue_choice_calls_favor() -> void:
	Favor.set_state({})

	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var yellow: NPC = world.get_node("YellowNPC")
	var player: Node2D = world.get_node("Player")
	var overlay: CanvasLayer = world.get_node("WorldChrome/FavorDialogueOverlay")
	var was_flag: bool = DevTools.get_flag(&"show_favor")
	DevTools.set_flag(&"show_favor", true)
	# A plain local `bool` reassigned from inside the lambda below wouldn't
	# actually mutate this outer variable -- GDScript lambdas capture locals
	# by value (see TODOs.txt's own card_battler_test.gd/arcade_test.gd note
	# on this exact gotcha) -- a Dictionary is captured by reference instead.
	var flow := {"ended": false}
	Dialogic.timeline_ended.connect(func(): flow.ended = true, CONNECT_ONE_SHOT)

	yellow.interact(player)

	var choice_shown := await _advance_until(func() -> bool:
		return not get_tree().get_nodes_in_group("dialogic_choice_button").filter(func(b): return b.visible).is_empty()
	, 5.0)
	_check("the timeline reaches its choice screen", choice_shown)
	_check("the show_favor overlay is visible once someone's actually talking",
		overlay.visible and overlay.label.text.contains("Passerby"))

	# Choices.block_delay (0.2s default) ignores a selection made too soon
	# after the buttons appear -- wait it out first, same as a real player
	# would just by taking a moment to read the choices.
	await get_tree().create_timer(0.3).timeout
	Dialogic.Choices.select_choice(1)  # "Ask what this place is" -> +20

	# The Call event only runs once the branch's OWN Text line finishes
	# revealing and advances -- favor won't move on the very same frame.
	var favor_landed := await _advance_until(func() -> bool:
		return not is_equal_approx(Favor.get_points("Passerby"), 0.0)
	, 5.0)
	_check("picking the friendly choice runs its `do Favor.add_favor(...)` call",
		favor_landed and is_equal_approx(Favor.get_points("Passerby"), 20.0))
	_check("the overlay's own number updates live with it", overlay.label.text.contains("20"))

	var finished := await _advance_until(func() -> bool: return flow.ended, 5.0)
	_check("the timeline still reaches timeline_ended afterwards", finished)
	_check("favor is unaffected by the rest of the timeline",
		is_equal_approx(Favor.get_points("Passerby"), 20.0))
	_check("the overlay hides again once the conversation ends", not overlay.visible)

	DevTools.set_flag(&"show_favor", was_flag)
	world.queue_free()
	await get_tree().process_frame
	Favor.set_state({})


## The Social tab (Stardew-style): clicking a name opens its
## Info/Gustos panel (see CharacterInfoPanel); the Inventario tab's own
## reserved player button reuses the exact same panel in player mode.
func _test_social_tab_ui() -> void:
	Favor.set_state({})
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var menu: PauseMenu = world.get_node("WorldChrome/PauseMenu")
	menu.open(&"social")
	await get_tree().process_frame

	_check("Social lists a button per known character", menu._social_buttons.has("Passerby") and menu._social_buttons.has("Wanderer"))

	_check("an NPC's Social row shows hearts equal to its Favor level (fresh: 1)", menu._social_hearts["Passerby"].filled == 1)
	menu._show_character_panel("Passerby")
	var screen := get_tree().get_first_node_in_group(&"character_screen") as CharacterScreen
	_check("clicking a name opens a full-window CharacterScreen with hearts", screen != null and screen._hearts != null and screen._hearts.filled == 1)
	_check("clicking a name switches to the Social tab and opens its Info panel",
		menu.social_tab.visible and menu._character_panel.character_id == "Passerby" and menu._character_panel._tab == CharacterInfoPanel.Tab.INFO)
	_check("Info shows the character's Favor level", menu._character_panel._body_label.text.contains("Passerby"))
	_check("an NPC's panel has Info, Gustos and Horario tabs", menu._character_panel.find_children("*", "Button", true, false).size() == 3)

	menu._character_panel._select_tab(CharacterInfoPanel.Tab.GUSTOS)
	_check("its Gustos tab lists the tag multipliers (crafted/looted/mob-drop all worth more than bought)",
		menu._character_panel._body_label.text.contains("Crafteado") and menu._character_panel._body_label.text.contains("Botín"))

	_check("Gustos hides every reaction until that item is given", menu._character_panel._body_label.text.contains("Aún no sabes"))
	Favor.record_gift("Passerby", &"apple", NpcProfiles.reaction("Passerby", &"apple"))
	menu._character_panel._refresh()
	_check("...then shows the one given, under its reaction",
		menu._character_panel._body_label.text.contains("Le encanta: Manzana") and not menu._character_panel._body_label.text.contains("Anillo"))

	menu._character_panel._select_tab(CharacterInfoPanel.Tab.HORARIO)
	_check("Horario is locked below Favor level 3", menu._character_panel._body_label.text.contains("nivel 3"))
	Favor.add_level("Passerby", 2)
	_check("...and shows the day plan at level 3 (live, on favor_changed)",
		menu._character_panel._body_label.text.contains("05:00") and menu._character_panel._body_label.text.contains("Te sigue"))

	_check("Horario has no live 'Ahora' line before level 4", not menu._character_panel._body_label.text.contains("Ahora:"))
	Favor.add_level("Passerby", 1)
	_check("...and gets one at level 4", menu._character_panel._body_label.text.contains("Ahora:"))
	menu._character_panel._select_tab(CharacterInfoPanel.Tab.GUSTOS)
	_check("Gustos at level 4 hints one undiscovered loved item (apple is already known)",
		menu._character_panel._body_label.text.contains("Pista") and menu._character_panel._body_label.text.contains("Anillo de cobre"))
	_check("Gustos shows discovery progress", menu._character_panel._body_label.text.contains("Gustos descubiertos: 1 / 8"))
	menu._character_panel._select_tab(CharacterInfoPanel.Tab.INFO)
	_check("Info shows the birthday and all four bio tiers' lines up to level 4",
		menu._character_panel._body_label.text.contains("Cumpleaños: día 12") and menu._character_panel._body_label.text.contains("por las mañanas"))
	for id: StringName in NpcProfiles.opinion_items("Passerby"):
		Favor.record_gift("Passerby", id, NpcProfiles.reaction("Passerby", id))
	menu._refresh_social_buttons()
	_check("discovering every opinion marks the Social button with a star", menu._social_names["Passerby"].text.contains("★"))
	var saved_day := GameClock.current_day
	GameClock.current_day = 12
	_check("birthday detection follows the day cycle", NpcProfiles.is_birthday_today("Passerby") and not NpcProfiles.is_birthday_today("Wanderer"))
	GameClock.current_day = 12 + NpcProfiles.BIRTHDAY_CYCLE
	_check("...and repeats every cycle", NpcProfiles.is_birthday_today("Passerby"))
	GameClock.current_day = saved_day

	_check("loved gifts are worth more, hated ones dock Favor",
		NpcProfiles.REACTION_MULTIPLIERS[NpcProfiles.reaction("Passerby", &"copper_ring")] > 1.0
		and NpcProfiles.REACTION_MULTIPLIERS[NpcProfiles.reaction("Passerby", &"wood")] < 0.0
		and NpcProfiles.reaction("Passerby", &"bed") == NpcProfiles.REACTION_NEUTRAL)

	_check("Esc closes the CharacterScreen but the pause menu stays open on Social",
		await _esc_closes(screen) and menu.visible and menu.social_tab.visible)

	menu._show_character_panel("")
	_check("the player's screen has no hearts", (get_tree().get_first_node_in_group(&"character_screen") as CharacterScreen)._hearts == null)
	_check("the Inventario tab's player button (same _show_character_panel()) opens player mode",
		menu._character_panel.character_id == "" and menu._character_panel._body_label.text.contains("Oro"))
	_check("...with no Gustos/Horario tabs (gifting yourself doesn't apply)", menu._character_panel.find_children("*", "Button", true, false).size() == 1)

	(get_tree().get_first_node_in_group(&"character_screen") as CharacterScreen).close()
	await get_tree().process_frame
	menu.close()
	world.queue_free()
	await get_tree().process_frame
	Favor.set_state({})


## Fires Esc and reports whether `screen` went away because of it.
func _esc_closes(screen: CharacterScreen) -> bool:
	for pressed in [true, false]:
		var e := InputEventAction.new()
		e.action = &"toggle_pause"
		e.pressed = pressed
		Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	return not is_instance_valid(screen) or screen.is_queued_for_deletion()


## Emits the advance input on a loop until `done` is true or `timeout_sec` passes.
func _advance_until(done: Callable, timeout_sec: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if done.call():
			return true
		Dialogic.Inputs.dialogic_action.emit()
		await get_tree().process_frame
	return done.call()
