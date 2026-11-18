extends CanvasLayer
## The "-" / "+" camera zoom buttons, bottom-right. They move the persisted
## world zoom (OptionsStore.world_zoom, also a slider in Opciones), which the
## current Camera2D (the player's, in both worlds) follows. Hidden during
## Dialogic dialogue.

const ZOOM_MIN := OptionsStore.WORLD_ZOOM_MIN
const ZOOM_MAX := OptionsStore.WORLD_ZOOM_MAX
const ZOOM_STEP := 0.2
const BUTTON_SIZE := Vector2(32, 32)


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -82.0
	row.offset_right = -12.0
	row.offset_top = -44.0
	row.offset_bottom = -12.0
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(row)

	for step: float in [-ZOOM_STEP, ZOOM_STEP]:
		var button := Button.new()
		button.text = "-" if step < 0.0 else "+"
		button.custom_minimum_size = BUTTON_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(zoom_by.bind(step))
		row.add_child(button)

	Dialogic.timeline_started.connect(_on_dialogue_started)
	Dialogic.timeline_ended.connect(_on_dialogue_ended)


func zoom_by(step: float) -> void:
	OptionsStore.set_world_zoom(OptionsStore.world_zoom + step)


func _on_dialogue_started() -> void:
	visible = false


func _on_dialogue_ended() -> void:
	visible = true
