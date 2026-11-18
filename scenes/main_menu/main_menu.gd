extends Control

## Both scenes below are load()ed on demand, NOT preload()ed: a preload makes this
## script hold a PackedScene whose scripts reference back into the menu flow, a
## reference cycle Godot never frees -- it showed up as hundreds of "ObjectDB
## instances were leaked at exit" after tests/screens_smoke_test.tscn built this
## screen.
const CHOOSE_WORLD_TYPE_SCENE := "res://scenes/screens/choose_world_type_screen.tscn"
const OPTIONS_SCENE := "res://scenes/screens/options_screen.tscn"

@onready var background: ColorRect = $Background
@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton
@onready var options_button: Button = $CenterContainer/VBoxContainer/OptionsButton
@onready var quit_button: Button = $CenterContainer/VBoxContainer/QuitButton


func _ready() -> void:
	# Every path back to this screen (quitting from Pausa, the defeat
	# overlay's own Quit, or the very first launch) is a session boundary --
	# reset SaveStore's own "which slot autosave uses" tracking here so a
	# stale slot from a PREVIOUS playthrough can never leak into a fresh one
	# that hasn't loaded or saved anything yet (see SaveStore.active_slot's
	# own doc comment).
	SaveStore.active_slot = 0

	# Button text is authored directly on main_menu.tscn (Spanish source),
	# not built through UiKit.button() -- translate it explicitly here.
	Loc.bind(play_button, play_button.text)
	Loc.bind(options_button, options_button.text)
	Loc.bind(quit_button, quit_button.text)

	# Same reasoning: these 3 buttons (and Background/TitleLabel below) were
	# authored directly on main_menu.tscn as plain engine-default nodes,
	# never routed through UiKit -- so this whole screen only ever picked up
	# a theme's look BY ACCIDENT, the moment OptionsStore.set_theme() first
	# ran UiKit.retheme_tree() over the live tree (see the identical gap this
	# fixed for ClockUI's buttons in clock_hud.gd). Styling them here makes
	# every theme's look present from the very first frame instead of only
	# after a live switch, and tags them so future switches keep working via
	# retheme_tree()'s generic Button sweep -- no bespoke listener needed for
	# these three specifically.
	for b in [play_button, options_button, quit_button]:
		UiKit.style_button(b)

	# "Cargar partida" sits right under Jugar.
	var load_button := UiKit.button("Cargar partida")
	play_button.get_parent().add_child(load_button)
	play_button.get_parent().move_child(load_button, play_button.get_index() + 1)
	load_button.pressed.connect(func() -> void: SaveSlotsScreen.open_screen(SaveSlotsScreen.Mode.LOAD))
	UiKit.add_hover_scale(load_button)

	# "Logros" sits under Cargar partida -- the GLOBAL (Steam-style,
	# account-wide) list, not any one save's own progress (that's the south
	# room pedestal's job instead, see AchievementsScreen's two Scopes).
	var achievements_button := UiKit.button("Logros")
	play_button.get_parent().add_child(achievements_button)
	play_button.get_parent().move_child(achievements_button, load_button.get_index() + 1)
	achievements_button.pressed.connect(func() -> void: AchievementsScreen.open_global(get_tree()))
	UiKit.add_hover_scale(achievements_button)

	# No-op today (no music asset exists yet, see Audio.MAIN_THEME_PATH) --
	# ready to just start working the moment one does.
	Audio.play_main_theme()

	play_button.pressed.connect(_on_play_pressed)
	options_button.pressed.connect(_on_options_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	for b in [play_button, options_button, quit_button]:
		UiKit.add_hover_scale(b)

	# Background/TitleLabel aren't a Button or a UiKit.label()-tagged Label,
	# so retheme_tree()'s generic sweep never reaches them -- same exception
	# PauseMenu's own Panel/Backdrop needed its own _apply_theme_chrome() for.
	_apply_theme_chrome()
	OptionsStore.theme_changed.connect(_on_theme_changed)


## BG is identical across all 3 themes today (a shared dark charcoal), so
## this is a no-op visually right now -- kept for correctness/one-source-of-
## truth in case that ever changes, same as ClockUI's Panel was left alone
## rather than reskinned to the (very different, cream-in-Cozy) PANEL_BG,
## which would look wrong floating over the game world.
func _apply_theme_chrome() -> void:
	background.color = UiKit.BG
	title_label.add_theme_color_override("font_color", UiKit.ACCENT)


func _on_theme_changed(_theme: String) -> void:
	_apply_theme_chrome()


func _on_play_pressed() -> void:
	var screen: ChooseWorldTypeScreen = ScreenBase.open(load(CHOOSE_WORLD_TYPE_SCENE).instantiate())
	screen.world_chosen.connect(_on_world_chosen)


func _on_world_chosen(scene_path: String) -> void:
	SaveStore.start_new_game()
	get_tree().change_scene_to_file(scene_path)


func _on_options_pressed() -> void:
	ScreenBase.open(load(OPTIONS_SCENE).instantiate())


func _on_quit_pressed() -> void:
	get_tree().quit()
