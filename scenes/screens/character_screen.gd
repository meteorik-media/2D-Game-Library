class_name CharacterScreen
extends ScreenBase
## The full-window profile view opened from the Pausa menu's Social tab (and the
## Inventario tab's "Ver info de jugador" button, see
## PauseMenu._show_character_panel()): a portrait stand-in with the name and
## Favor hearts on the left, and the Info/Gustos/Horario tabs (CharacterInfoPanel)
## filling the right. Esc (or Volver) closes it back to the pause menu still open
## underneath; a second Esc is then the pause menu's own.
##
## Like SaveSlotsScreen it lives in its own CanvasLayer set to PROCESS_MODE_ALWAYS
## (the pause menu is a CanvasLayer too, and the tree is paused while it's open).
## Player mode (`character_id == ""`) has no hearts and only the Info tab.

const LAYER := 25
const MAX_SIZE := Vector2(1500.0, 860.0)
const PORTRAIT_SIZE := Vector2(340.0, 340.0)
const PORTRAIT_SCALE := 4.0  # on top of CharacterSprite.DISPLAY_SCALE
const HEARTS_SIZE := 40.0
const GROUP := &"character_screen"

var character_id := ""  # "" = the player
var info_panel: CharacterInfoPanel

var _hearts: HeartsRow
var _level_label: Label


## Opens (or replaces) the screen for `id`. Returns it; `closed` fires on close.
static func open_screen(id: String) -> CharacterScreen:
	for existing in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(GROUP):
		existing.remove_from_group(GROUP)
		existing.get_parent().queue_free()
	var screen := CharacterScreen.new()
	screen.character_id = id
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(screen)
	Engine.get_main_loop().root.add_child(layer)
	screen.closed.connect(layer.queue_free)
	return screen


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	var viewport_size := get_viewport_rect().size
	var panel_size := Vector2(minf(MAX_SIZE.x, viewport_size.x - 120.0), minf(MAX_SIZE.y, viewport_size.y - 120.0))
	build_panel(panel_size)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	body.add_child(row)
	_build_left_column(row)

	# The right column soaks up whatever width the portrait column leaves.
	var right_width := maxf(panel_size.x - PORTRAIT_SIZE.x - 36.0 - 120.0, 360.0)
	var right_height := maxf(panel_size.y - 280.0, 260.0)
	info_panel = CharacterInfoPanel.new(character_id, Vector2(right_width, right_height), 22, UiKit.TEXT)
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info_panel)

	add_back_button()
	if character_id != "":
		Favor.favor_changed.connect(_on_favor_changed)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Adds the column to `parent` FIRST: the portrait's CharacterSprite only runs its
## _ready() (sprite frames, scale defaults) once it's inside the live tree.
func _build_left_column(parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size.x = PORTRAIT_SIZE.x
	parent.add_child(column)

	column.add_child(_build_portrait())

	var name_text := character_id if character_id != "" else PauseMenu.PLAYER_NAME_PLACEHOLDER
	var name_label := UiKit.label(name_text, 34, UiKit.ACCENT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	var portrait_button := UiKit.button(Loc.t("Retrato"), 18, true)
	portrait_button.pressed.connect(func() -> void: PortraitMaker.open(character_id if character_id != "" else "player"))
	column.add_child(portrait_button)

	if character_id != "":
		_hearts = HeartsRow.new(HEARTS_SIZE)
		_hearts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(_hearts)
		_level_label = UiKit.label("", 20, UiKit.LOCKED)
		_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(_level_label)
		_refresh_hearts()


## No portrait art exists yet (see SYSTEMS.md's "Deliberately deferred"), so the
## stand-in is the character's overworld sprite, spinning, in the NPC's own tint.
func _build_portrait() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = PORTRAIT_SIZE
	frame.add_theme_stylebox_override("panel", InventorySlot.box_style())

	var sprite := CharacterSprite.new()
	sprite.identifier = PauseMenu.PREVIEW_IDENTIFIER
	sprite.tint = PauseMenu.PREVIEW_TINT if character_id == "" else NpcProfiles.tint(character_id)
	# Read by CharacterSprite._ready() (which also resets scale/position), so it has to
	# be set BEFORE the sprite enters the tree -- unlike a bare `scale =`.
	sprite.display_scale_multiplier = PORTRAIT_SCALE
	frame.add_child(sprite)  # attached before play_animation(), see PauseMenu._build_character_preview()
	sprite.play_animation("Rotate", "")
	# CharacterSprite is a Node2D, PanelContainer only lays out Controls: centre it by hand.
	var center_sprite := func() -> void: sprite.position = frame.size / 2.0
	frame.resized.connect(center_sprite)
	sprite.ready.connect(center_sprite)  # its own _ready() resets position, and can run after ours
	return frame


func _on_favor_changed(changed_id: String = "", _new_level: int = 0) -> void:
	if changed_id == character_id:
		_refresh_hearts()


func _refresh_hearts() -> void:
	var level := Favor.get_level(character_id)
	_hearts.filled = level
	_hearts.progress = Favor.get_points(character_id) / Favor.POINTS_PER_LEVEL if level < Favor.MAX_LEVEL else 0.0
	if level >= Favor.MAX_LEVEL:
		_level_label.text = Loc.t("Nivel de Favor %d / %d") % [level, Favor.MAX_LEVEL]
	else:
		_level_label.text = Loc.t("Nivel de Favor %d / %d  ·  %.0f / %.0f") % [level, Favor.MAX_LEVEL, Favor.get_points(character_id), Favor.POINTS_PER_LEVEL]
