class_name PortraitMaker
extends CanvasLayer
## Small character maker for a dialogue portrait: one "<  value  >" row per option, no sliders.
## Every change is saved at once (PortraitLooks).

const LAYER := 30
const LABELS := {"hair": "Peinado", "hair_color": "Color de pelo", "skin_color": "Piel",
	"accessory": "Accesorio", "accessory_color": "Color de accesorio", "mood": "EmociÃ³n"}

var key := ""
var look := {}
var preview: PortraitView
var _values := {}


static func open(character_key: String) -> PortraitMaker:
	var maker := PortraitMaker.new()
	maker.key = character_key
	(Engine.get_main_loop() as SceneTree).root.add_child(maker)
	return maker


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	look = PortraitLooks.get_look(key)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 620.0
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	preview = PortraitView.new()
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(preview)
	preview.set_look(look)
	for field: String in LABELS:
		if _unused(field):
			continue
		var row := HBoxContainer.new()
		column.add_child(row)
		var title := Label.new()
		title.text = Loc.t(LABELS[field])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		row.add_child(_button("<", step.bind(field, -1)))
		var value := Label.new()
		value.custom_minimum_size.x = 160.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.text = look.get(field, preview.mood)
		_values[field] = value
		row.add_child(value)
		row.add_child(_button(">", step.bind(field, 1)))
	var back := _button(Loc.t("Volver"), queue_free)
	column.add_child(back)
	back.grab_focus()


## Hair and accessory (and their colours) have nothing to show until their art exists.
func _unused(field: String) -> bool:
	if field.begins_with("hair"):
		return PortraitLooks.HAIR.size() < 2
	if field.begins_with("accessory"):
		return PortraitLooks.ACCESSORY.size() < 2
	return false


func step(field: String, direction: int) -> void:
	var options: Array = PortraitView.MOODS if field == "mood" else PortraitLooks.OPTIONS[field]
	var current: String = preview.mood if field == "mood" else look[field]
	var next: String = options[posmod(options.find(current) + direction, options.size())]
	if field == "mood":
		preview.set_mood(next)
	else:
		look[field] = next
		preview.set_look(look)
		PortraitLooks.set_look(key, look)
	if _values.has(field):
		_values[field].text = next


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button
