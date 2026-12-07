extends CanvasLayer
## Devtool-only readout, sitting just above the Dialogic textbox, showing
## whichever character is currently speaking's Favor as a flat number (no
## bar/icon on purpose -- the point is to *see the exact number
## move* when a dialogue choice's `do Favor.add_favor(...)` call runs, e.g.
## npc_intro_placeholder.dtl's three answers -- friendly/rude/neutral -- so
## the effect of a correct/incorrect/neutral answer is legible while testing).
## Gated by DevTools' "show_favor" flag (Devtools tab, dev builds only) AND
## only while Dialogic actually has someone talking.

var label: Label
var _current_character_id := ""


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 1.0
	panel.offset_left = -160.0
	panel.offset_right = 160.0
	panel.offset_bottom = -360.0  # just above where the portrait textbox sits
	panel.offset_top = panel.offset_bottom - 40.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)

	visible = false
	DevTools.changed.connect(_on_devtools_changed)
	Dialogic.Text.text_started.connect(_on_text_started)
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	Favor.favor_changed.connect(_on_favor_changed)


func _on_devtools_changed(flag: StringName, value: bool) -> void:
	if flag == &"show_favor":
		_update_visibility()


func _on_text_started(info: Dictionary) -> void:
	var character: DialogicCharacter = info.get("character")
	_current_character_id = character.get_identifier() if character else ""
	_refresh()
	_update_visibility()


func _on_timeline_ended() -> void:
	_current_character_id = ""
	_update_visibility()


func _on_favor_changed(character_id: String, _new_level: int) -> void:
	if character_id == _current_character_id:
		_refresh()


func _update_visibility() -> void:
	visible = DevTools.get_flag(&"show_favor") and _current_character_id != ""


func _refresh() -> void:
	if _current_character_id == "":
		return
	label.text = "Favor %s: %.0f pts (Lv %d)" % [
		_current_character_id, Favor.get_points(_current_character_id), Favor.get_level(_current_character_id)]
