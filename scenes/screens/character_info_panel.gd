class_name CharacterInfoPanel
extends PanelContainer
## Stardew-style "click a name, see a mini profile" panel: up to three sub-tabs --
## Info (an NPC's bio + Favor level/points, or -- for the player, `character_id
## == ""` -- HP/Gold/equipped defense), Gustos (the gift tag multipliers, see
## GiftScreen.TAG_MULTIPLIERS, plus the NPC's reactions to every item the
## player has ALREADY given them -- see NpcProfiles/Favor.known_gifts()) and
## Horario (the NPC's day plan, hidden until Favor level
## NpcProfiles.SCHEDULE_UNLOCK_LEVEL). Gustos/Horario don't exist in player
## mode -- gifting yourself makes no sense, and you know your own day. Used by
## PauseMenu's Social tab (per NPC) and its Inventario tab's own player
## button (see PauseMenu._show_character_panel()), which is exactly what
## reuses this same class for the player instead of a separate one. Both open a
## CharacterScreen, which hosts this panel as its right-hand content.

enum Tab { INFO, GUSTOS, HORARIO }

var character_id := ""  # "" = the player
var _tab := Tab.INFO
var _body_label: Label


## `view_size` is the scrolling text area's minimum size, `font_size`/`text_color`
## style its text -- CharacterScreen (the full-window Social view) passes bigger
## values than the small defaults.
func _init(id: String, view_size := Vector2(300.0, 200.0), font_size := 16, text_color: Color = UiKit.LOCKED) -> void:
	character_id = id
	add_theme_stylebox_override("panel", InventorySlot.box_style())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	body.add_child(tabs_row)

	var group := ButtonGroup.new()
	var info_button := UiKit.tab_button("Info")
	info_button.button_group = group
	info_button.button_pressed = true
	info_button.pressed.connect(_select_tab.bind(Tab.INFO))
	tabs_row.add_child(info_button)

	if character_id != "":
		var gustos_button := UiKit.tab_button("Gustos")
		gustos_button.button_group = group
		gustos_button.pressed.connect(_select_tab.bind(Tab.GUSTOS))
		tabs_row.add_child(gustos_button)

		var horario_button := UiKit.tab_button("Horario")
		horario_button.button_group = group
		horario_button.pressed.connect(_select_tab.bind(Tab.HORARIO))
		tabs_row.add_child(horario_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = view_size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_body_label = UiKit.body_text("", font_size, text_color)
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body_label.custom_minimum_size.x = view_size.x - 20.0
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	scroll.add_child(_body_label)


func _ready() -> void:
	if character_id != "":
		Favor.favor_changed.connect(_on_favor_changed)
		GameClock.hour_changed.connect(_on_hour_changed)
	_refresh()


func _select_tab(tab: Tab) -> void:
	_tab = tab
	_refresh()


func _on_favor_changed(_character_id: String = "", _new_level: int = 0) -> void:
	_refresh()


func _on_hour_changed(_hour: float) -> void:
	if _tab == Tab.HORARIO:
		_refresh()


func _refresh() -> void:
	if _tab == Tab.GUSTOS:
		_body_label.text = _gustos_text()
	elif _tab == Tab.HORARIO:
		_body_label.text = _horario_text()
	elif character_id == "":
		_body_label.text = _player_info_text()
	else:
		_body_label.text = _npc_info_text()


func _npc_info_text() -> String:
	var text := "%s\nNivel de Favor: %d (%.0f pts)" % [character_id, Favor.get_level(character_id), Favor.get_points(character_id)]
	var level := Favor.get_level(character_id)
	var b := NpcProfiles.birthday(character_id)
	if b > 0:
		if level >= NpcProfiles.BIRTHDAY_UNLOCK_LEVEL:
			text += "\nCumpleaños: día %d (cada %d días)" % [b, NpcProfiles.BIRTHDAY_CYCLE]
			if NpcProfiles.is_birthday_today(character_id):
				text += "\n¡Hoy es su cumpleaños! Un regalo vale el doble."
		else:
			text += "\nCumpleaños: ??? (Favor nivel %d)" % NpcProfiles.BIRTHDAY_UNLOCK_LEVEL
	var bio := NpcProfiles.bio(character_id, level)
	return text if bio == "" else "%s\n\n%s" % [text, bio]


func _player_info_text() -> String:
	var lines := PackedStringArray()
	lines.append(PauseMenu.PLAYER_NAME_PLACEHOLDER)
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("get_health"):
		var health: Health = player.get_health()
		lines.append("Vida: %d / %d" % [health.hp, health.max_hp])
	lines.append("Oro: %d" % Gold.value)
	lines.append("Defensa equipada: %d" % Inventory.equipped_defense())
	return "\n".join(lines)


## The shared tag-multiplier legend, then this NPC's reactions to the items the
## player has already given them (everything else stays a mystery until tried).
func _gustos_text() -> String:
	var lines := PackedStringArray()
	lines.append("Un regalo vale más según de dónde salió:")
	for tag in GiftScreen.TAG_ORDER:
		lines.append("  %s: x%.2f" % [Inventory.tag_label(tag), float(GiftScreen.TAG_MULTIPLIERS[tag])])
	lines.append("")

	var progress := NpcProfiles.discovery_progress(character_id)
	if progress.y > 0:
		lines.append("Gustos descubiertos: %d / %d%s" % [progress.x, progress.y, "  ★" if progress.x >= progress.y else ""])

	var known := Favor.known_gifts(character_id)
	for reaction in NpcProfiles.REACTION_ORDER:
		var names := PackedStringArray()
		for item in ItemDb.ALL:
			if known.get(String(item.id), "") == String(reaction):
				names.append(Loc.t(item.display_name))
		if not names.is_empty():
			lines.append("%s: %s" % [NpcProfiles.REACTION_LABELS[reaction], ", ".join(names)])
	if known.is_empty():
		lines.append("Aún no sabes qué le gusta. Regálale cosas para descubrirlo.")
	elif not NpcProfiles.is_fully_discovered(character_id):
		lines.append("Hay más por descubrir...")
	if Favor.get_level(character_id) >= NpcProfiles.HINT_UNLOCK_LEVEL:
		var hint := NpcProfiles.undiscovered_loved(character_id)
		if hint != &"":
			lines.append("Pista: algo que le encanta es «%s»." % Loc.t(ItemDb.get_item(hint).display_name))
	return "\n".join(lines)


func _horario_text() -> String:
	var level := Favor.get_level(character_id)
	if level < NpcProfiles.SCHEDULE_UNLOCK_LEVEL:
		return "Sube tu Favor con %s a nivel %d para conocer su horario. (Nivel actual: %d)" % [character_id, NpcProfiles.SCHEDULE_UNLOCK_LEVEL, level]
	var lines := NpcProfiles.schedule_lines(character_id)
	if lines.is_empty():
		return "No tiene un horario fijo."
	var text := ""
	if level >= NpcProfiles.NOW_UNLOCK_LEVEL:
		text = "Ahora: %s (%s)\n\n" % [NpcProfiles.current_activity(character_id), NpcProfiles.hour_label(GameClock.get_clock_hour())]
	return text + "Su día:\n" + "\n".join(lines)
