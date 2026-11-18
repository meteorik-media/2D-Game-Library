class_name MinigameLauncher
extends CanvasLayer
## The screen an arcade machine (a PlacedObject whose Item.minigame_id is
## set) opens on Interact -- pauses the whole world like PauseMenu (so the
## day/night clock, NPCs, everything else freezes while you play), shows the
## minigame's own content, and unpauses back to the arcade room on close.
## Phase 3+ minigames extend _build_content() per minigame_id -- the pause/
## open/close/reward plumbing here is shared so each minigame only has to be
## the minigame.
##
## Reward: win(amount) adds Gold and shows feedback -- a minigame calls it
## on ITS OWN win condition (see MINIGAMES for what's wired up so far).

## Human-readable name per minigame_id, shown as the screen's title. All 6
## planned machines are placed in the arcade room from Phase 2 onward (see
## the world scripts) so the room reads as finished even though most of
## these still fall through to _build_content()'s "coming soon" placeholder
## until their own phase lands.
const MINIGAMES := {
	&"placeholder": "Arcade (en construcción)",
	&"shooter": "Color Shooter",
	&"match3": "Match-3",
	&"tower_defense": "Defensa de Torres",
	&"runner": "Runner",
	&"card_battler": "Duelo de Cartas",
	&"clash": "High Value Target",
}
## Fullscreen, not a small window -- every minigame gets the whole viewport
## (minus this margin) to work with, landscape included (see ArcadeShooter's
## side tray).
const SCREEN_MARGIN := 48.0

var minigame_id: StringName
var content: Control  # whatever _build_content() built -- a minigame can read/replace it
## Set by open() from the launching world's own grid_is_isometric() -- the
## standing rule for every minigame's visuals: isometric world, isometric
## board; top-down world, top-down board (see GridSkin).
var isometric := false

var _feedback_label: Label
var _feedback_timer: Timer


## Opens `minigame_id` for `player`. Refuses (returns null) for an unknown
## id -- a machine's Item.minigame_id should always be a real MINIGAMES key.
## `isometric` picks the board shape (see GridSkin) -- the caller already
## knows its own world's shape (PlacedObject caches it from grid_is_isometric()
## at spawn time), which is more reliable than guessing it back from
## get_tree().current_scene (not always the world -- e.g. inside a test).
static func open(id: StringName, player: Node, isometric: bool = false) -> MinigameLauncher:
	if not MINIGAMES.has(id):
		push_warning("MinigameLauncher: unknown minigame_id %s" % id)
		return null
	var existing := player.get_tree().get_first_node_in_group("minigame_launcher")
	if existing != null:
		return existing as MinigameLauncher
	var screen := MinigameLauncher.new()
	screen.minigame_id = id
	screen.isometric = isometric
	player.get_tree().current_scene.add_child(screen)
	return screen


func _ready() -> void:
	add_to_group("minigame_launcher")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 45
	get_tree().paused = true

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow clicks so nothing behind it reacts
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = SCREEN_MARGIN
	panel.offset_top = SCREEN_MARGIN
	panel.offset_right = -SCREEN_MARGIN
	panel.offset_bottom = -SCREEN_MARGIN
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())
	add_child(panel)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)

	body.add_child(_build_header())

	# In a ScrollContainer so a minigame laid out for the base 1920x1080 never
	# gets clipped/unreachable on a smaller logical viewport (a bigger GUI
	# scale): it scrolls instead. A game that already fits is unaffected.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	content = _build_content()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.custom_minimum_size.y = 24.0
	UiKit.tag_text(_feedback_label)
	body.add_child(_feedback_label)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.wait_time = 2.0
	_feedback_timer.timeout.connect(func() -> void: _feedback_label.text = "")
	add_child(_feedback_timer)


func _input(event: InputEvent) -> void:
	# "interact" is the RIGHT mouse button, so closing on it abandoned a run on any
	# stray right-click; only Esc/pause or the Cerrar button close the screen.
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiKit.label(MINIGAMES[minigame_id], 28, UiKit.ACCENT))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var close_button := UiKit.button("Cerrar", 18)
	close_button.custom_minimum_size = Vector2(100, 36)
	close_button.pressed.connect(close)
	row.add_child(close_button)
	return row


## Dispatches to the real minigame's own content builder per minigame_id
## (see MINIGAMES) -- anything not implemented yet falls through to
## _build_placeholder_content(), Phase 2's own proof that pause/open/close/
## reward works end to end before any real minigame exists.
func _build_content() -> Control:
	match minigame_id:
		&"shooter":
			var shooter := ArcadeShooter.new(isometric)
			shooter.cleared.connect(func(reward: int) -> void: win(reward))
			return shooter
		&"match3":
			var match3 := ArcadeMatch3.new(isometric)
			match3.cleared.connect(func(reward: int) -> void: win(reward))
			return match3
		&"tower_defense":
			var tower_defense := ArcadeTowerDefense.new(isometric)
			tower_defense.cleared.connect(func(reward: int) -> void: win(reward))
			return tower_defense
		&"runner":
			var runner := ArcadeRunner.new(isometric)
			runner.cleared.connect(func(reward: int) -> void: win(reward))
			return runner
		&"card_battler":
			var card_battler := ArcadeCardBattler.new(isometric)
			card_battler.cleared.connect(func(reward: int) -> void: win(reward))
			return card_battler
		&"clash":
			var clash := ArcadeClash.new(isometric)
			clash.cleared.connect(func(reward: int) -> void: win(reward))
			return clash
	return _build_placeholder_content()


func _build_placeholder_content() -> Control:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(UiKit.body_text("Este minijuego todavía no existe -- por ahora solo la maquinita y esta pantalla.", 18, UiKit.LOCKED))
	var win_button := UiKit.button("Simular victoria (+10 oro)")
	win_button.pressed.connect(win.bind(10))
	box.add_child(win_button)
	return box


## Adds Gold, shows feedback, and reports this minigame's own achievement --
## call this from a minigame's own win condition, then close() (or let the
## player close manually to see it).
func win(amount: int) -> void:
	Gold.add(amount)
	_show_feedback(Loc.t("¡Ganaste! +%d oro") % amount)
	if Achievements.MINIGAME_ACHIEVEMENTS.has(minigame_id):
		Achievements.report(Achievements.MINIGAME_ACHIEVEMENTS[minigame_id])


func _show_feedback(text: String) -> void:
	_feedback_label.text = text
	_feedback_timer.start()


func close() -> void:
	get_tree().paused = false
	queue_free()
