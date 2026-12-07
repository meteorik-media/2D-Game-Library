extends DialogicLayoutLayer
## Dialogic layer: a wooden box along the bottom with the text on the left and the speaker's
## portrait and name on the right. A line's mood comes from the timeline: "Name (happy): ...".

const HEIGHT := 320.0
const MARGIN := 20.0
const WOOD := Color("c98a4b")
const WOOD_DARK := Color("5a3320")
const PAPER := Color("f6dfae")

var portrait: PortraitView
var _text: DialogicNode_DialogText
var _portrait_column: VBoxContainer


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 200.0
	box.offset_right = -200.0
	box.offset_top = -HEIGHT - MARGIN
	box.offset_bottom = -MARGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", _style(WOOD, 12, 16.0))
	root.add_child(box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)

	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel", _style(PAPER, 4, 24.0))
	row.add_child(paper)

	_text = DialogicNode_DialogText.new()
	_text.textbox_root = box
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", WOOD_DARK)
	_text.add_theme_font_size_override("normal_font_size", 32)
	paper.add_child(_text)

	_portrait_column = VBoxContainer.new()
	_portrait_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_column)

	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _style(PAPER, 4, 0.0))
	_portrait_column.add_child(frame)
	portrait = PortraitView.new()
	frame.add_child(portrait)

	var name_label := DialogicNode_NameLabel.new()
	name_label.use_character_color = false
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", WOOD_DARK)
	name_label.add_theme_font_size_override("font_size", 28)
	_portrait_column.add_child(name_label)

	_portrait_column.hide()
	Dialogic.Text.about_to_show_text.connect(_on_line)


func _on_line(info: Dictionary) -> void:
	var character: DialogicCharacter = info.get("character")
	_portrait_column.visible = character != null
	if character == null:
		return
	# Shared timelines speak as one character: the NPC being talked to decides the face.
	var key := Favor.talking_to if Favor.talking_to != "" else character.get_identifier()
	portrait.set_look(PortraitLooks.get_look(key))
	var wanted := String(info.get("portrait", "")).trim_prefix("(").trim_suffix(")")
	portrait.set_mood(wanted if wanted != "" else "neutral")


func _process(_delta: float) -> void:
	if portrait != null:
		portrait.talking = _text.revealing


static func _style(color: Color, border: int, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = WOOD_DARK
	style.set_border_width_all(border)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(maxf(padding, border))
	return style
