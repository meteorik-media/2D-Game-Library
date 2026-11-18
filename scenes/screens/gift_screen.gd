class_name GiftScreen
extends CanvasLayer
## Opened by the `gift` action (see player.gd/iso_player_mover.gd's
## _unhandled_input(), _nearby_giftable_npcs()) for every nearby NPC with a
## non-empty favor_id (NPC.can_receive_gifts()) -- not just the closest one:
## if more than one giftable NPC is in range the screen should let you
## pick which, right there in the "Regalar a
## X" section, rather than always defaulting to whichever is closest. Lists
## every (item, origin tag) stack the player currently owns (same "only what
## you actually have" idea as ShopScreen's Vender mode) with a Regalar
## button; giving one away removes 1 from that specific stack and calls
## Favor.add_favor(_current_npc.favor_id, favor) where `favor` is GIFT_FAVOR
## scaled by TAG_MULTIPLIERS[the stack's tag] -- a first cut at "not every
## gift is worth the same" (a self-found/crafted/hard-won item reads as more
## thoughtful than one just bought), same regardless of WHICH item or NPC
## for now (real per-item/per-NPC preferences are still TODO, see
## TODOs.txt). The SAME item from two different origins (Inventory stacks
## by (item, tag) -- see its own move()'s doc comment on why they never
## merge) shows as two separate rows, each with its own Favor amount and an
## origin label (Inventory.tag_label()) so they're told apart. Modelled
## closely on ShopScreen/ShopStockRow -- same dim backdrop + centered panel +
## scrollable list + timed feedback label shape, just simpler (no buy/sell
## toggle, no category tabs).

## Flat favor gained per gift before TAG_MULTIPLIERS scales it (see class doc
## above).
const GIFT_FAVOR := 15.0
## Multiplier on GIFT_FAVOR by the gifted stack's origin (Inventory.get_tag(),
## see its TAG_* consts) -- "" (bought/starting/unknown) is the baseline.
const TAG_MULTIPLIERS := {
	&"": 1.0,
	&"crafted": 1.5,
	&"looted": 1.25,
	&"mob_drop": 2.0,
}
## Every tag GiftScreen lists a row for, in display order (untagged first).
const TAG_ORDER: Array[StringName] = [&"", &"crafted", &"looted", &"mob_drop"]
const PANEL_WIDTH := 480.0
const LIST_HEIGHT := 300.0

var _npcs: Array[NPC] = []
var _current_npc: NPC
var _player: Node

var _title_label: Label
var _npc_buttons: Dictionary  # NPC -> Button, only populated when _npcs.size() > 1
var _list_container: VBoxContainer
var _feedback_label: Label
var _feedback_timer: Timer


## Opens the gift screen for `npcs` (closest first, see
## Player._nearby_giftable_npcs()) and `player`, inside the first npc's
## scene. Defaults to gifting npcs[0] (the closest) until the player picks a
## different one from the selector row (only shown when npcs.size() > 1).
static func open(npcs: Array[NPC], player: Node) -> GiftScreen:
	var existing := npcs[0].get_tree().get_first_node_in_group("gift_screen")
	if existing != null:
		return existing as GiftScreen
	var screen := GiftScreen.new()
	screen._npcs = npcs
	screen._current_npc = npcs[0]
	screen._player = player
	npcs[0].get_tree().current_scene.add_child(screen)
	if player != null and player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


func _ready() -> void:
	add_to_group("gift_screen")
	layer = 40

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow clicks so nothing attacks/interacts behind it
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_build_panel())

	Inventory.changed.connect(_on_state_changed)
	_rebuild_list()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("gift") or event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_gift_screen()


func close_gift_screen() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)

	body.add_child(_build_header())
	if _npcs.size() > 1:
		body.add_child(_build_npc_selector())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_list_container = VBoxContainer.new()
	_list_container.add_theme_constant_override("separation", 8)
	_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_container)

	_feedback_label = Label.new()
	_feedback_label.custom_minimum_size.y = 24.0
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 18)
	UiKit.tag_text(_feedback_label)
	body.add_child(_feedback_label)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.wait_time = 2.0
	_feedback_timer.timeout.connect(_clear_feedback)
	add_child(_feedback_timer)

	return panel


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_title_label = UiKit.label(_header_title(), 28, UiKit.ACCENT)
	row.add_child(_title_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var close := UiKit.button("Cerrar", 18)
	close.custom_minimum_size = Vector2(100, 36)
	close.pressed.connect(close_gift_screen)
	row.add_child(close)

	return row


func _header_title() -> String:
	return "Regalar a %s" % _current_npc.favor_id


## Only built when more than one giftable NPC is in range -- picking one just
## switches _current_npc (the item list itself never changes, it's always
## "what you own"); no rebuild needed beyond the title and the pressed state.
func _build_npc_selector() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	_npc_buttons.clear()
	for npc in _npcs:
		var b := UiKit.tab_button(npc.favor_id)
		b.button_group = group
		b.button_pressed = (npc == _current_npc)
		b.pressed.connect(_select_npc.bind(npc))
		row.add_child(b)
		_npc_buttons[npc] = b
	return row


func _select_npc(npc: NPC) -> void:
	_current_npc = npc
	_title_label.text = _header_title()


func _on_state_changed(_a = null, _b = null) -> void:
	_rebuild_list()


## Full rebuild rather than per-row refresh, same call as ShopScreen's own
## _rebuild_list() -- the list is short enough that it's free, and it stays
## correct across gifts/inventory changes with no extra bookkeeping. One row
## per (item, tag) combination actually owned (see class doc above), item
## order first (ItemDb.ALL, a stable order) then TAG_ORDER within an item.
func _rebuild_list() -> void:
	for child in _list_container.get_children():
		child.queue_free()

	var any_row := false
	for item in ItemDb.ALL:
		for tag in TAG_ORDER:
			var owned := _count_of_tagged(item, tag)
			if owned <= 0:
				continue
			var row := GiftStockRow.new(item, owned, _favor_for(tag), "Regalar", tag)
			row.action_pressed.connect(_on_gift_pressed)
			_list_container.add_child(row)
			any_row = true

	if not any_row:
		_list_container.add_child(UiKit.body_text("No tienes nada para regalar.", 18, UiKit.LOCKED))


## How much of `item` is held with exactly `tag` as its origin (a DIFFERENT
## tag never counts -- see Inventory.move()'s doc comment on why origins
## never merge).
func _count_of_tagged(item: Item, tag: StringName) -> int:
	var total := 0
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item and Inventory.get_tag(i) == tag:
			total += Inventory.get_count(i)
	return total


func _favor_for(tag: StringName) -> float:
	return GIFT_FAVOR * float(TAG_MULTIPLIERS.get(tag, 1.0))


func _on_gift_pressed(item: Item, tag: StringName) -> void:
	var slot := _find_slot_with(item, tag)
	if slot == -1:
		return
	Inventory.remove_at(slot, 1)
	var reaction := NpcProfiles.reaction(_current_npc.favor_id, item.id)
	var favor := _favor_for(tag) * float(NpcProfiles.REACTION_MULTIPLIERS[reaction])
	var birthday := NpcProfiles.is_birthday_today(_current_npc.favor_id)
	if birthday:
		favor *= NpcProfiles.BIRTHDAY_MULTIPLIER
	Favor.record_gift(_current_npc.favor_id, item.id, reaction)
	Favor.add_favor(_current_npc.favor_id, favor)
	_show_feedback(Loc.t("Le diste %s a %s: %s (%+.0f favor).") % [Loc.t(item.display_name), _current_npc.favor_id, Loc.t(NpcProfiles.REACTION_LABELS[reaction]), favor] + (Loc.t(" ¡Cumpleaños!") if birthday else ""))


func _find_slot_with(item: Item, tag: StringName) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item and Inventory.get_tag(i) == tag:
			return i
	return -1


func _show_feedback(text: String) -> void:
	_feedback_label.text = text
	_feedback_timer.start()


func _clear_feedback() -> void:
	_feedback_label.text = ""
