class_name InventoryPanel
extends Node
## Owns the Minecraft-style cursor-carry interaction for the Inventario tab:
## a floating "cursor" that follows the mouse, shared by the InventorySlot
## grid AND the EquipmentSlot column (equipping is just placing into a
## different kind of slot) -- the exact same click/right-click/drag-paint/
## double-click rules as CraftingScreen's own cursor (see its class doc for
## the full writeup); this is the SAME feature, ported to the regular
## inventory too, since Godot's native Control drag-and-drop it
## used to run on can't coexist with drag-paint (its own drag machinery
## swallows the hover events painting depends on) and had gone flaky in
## practice anyway.
##
## Built once by PauseMenu (which stays resident, see its own class doc), not
## rebuilt per open. A slot only ever emits `pressed`/`hovered`; every actual
## item move still goes through Inventory's own methods -- same separation of
## concerns the old native-drag version had, just click-driven instead of
## OS-drag-driven.
##
## Every ingredient physically LEAVES Inventory the instant it lands on the
## cursor (Inventory.remove_at()/take_equipped()) and comes back via
## return_cursor_to_inventory() (menu close, or switching tabs) or
## drop_cursor_to_world() (clicking PauseMenu's backdrop, i.e. outside the
## whole window) -- nothing is ever silently lost, same convention as
## CraftingScreen closing.

var _inv_slots: Array[InventorySlot] = []
var _equipment_slots: Array[EquipmentSlot] = []

var _cursor_item: Item = null
var _cursor_count := 0
## The cursor's origin tag (see Inventory.TAG_*) -- carried alongside
## _cursor_item/_cursor_count so a stack's origin survives being picked up
## and placed elsewhere. Always "" while holding something off an equipment
## slot, which doesn't track origin at all.
var _cursor_tag: StringName = &""

## Drag-paint state (see CraftingScreen's class doc): -1 when idle, else
## whichever mouse button started it. `_drag_slots` is every distinct
## [String kind ("inventory"/"equipment"), int index] pair crossed so far, in
## visit order; `_drag_seen` mirrors it as a Dictionary for O(1) dedup.
var _drag_button := -1
var _drag_slots: Array = []
var _drag_seen: Dictionary = {}

var _cursor_visual: PanelContainer
var _cursor_swatch: ColorRect
var _cursor_letter: Label
var _cursor_count_label: Label


func _ready() -> void:
	_build_cursor_visual()


func _process(_delta: float) -> void:
	if _cursor_item != null:
		_cursor_visual.position = get_viewport().get_mouse_position() + Vector2(10, 10)


## Release can land anywhere -- outside every slot, outside the panel, even
## outside the window -- so it's caught globally here, not per-slot.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == _drag_button:
		_end_drag()


func build_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = Inventory.COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for i in Inventory.SLOT_COUNT:
		var slot := InventorySlot.new(i)
		slot.pressed.connect(_on_inventory_pressed)
		slot.hovered.connect(_on_inventory_hovered)
		grid.add_child(slot)
		_inv_slots.append(slot)
	return grid


func build_equipment_column(first_slot: int, count: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	for i in count:
		var slot := EquipmentSlot.new(first_slot + i)
		slot.pressed.connect(_on_equipment_pressed)
		column.add_child(slot)
		_equipment_slots.append(slot)
	return column


func _on_inventory_pressed(index: int, button: int, double: bool) -> void:
	# A double left click (of ANY two slots, within DOUBLE_CLICK_MS -- see
	# InventorySlot) while the cursor already holds something (the first
	# click of the pair just picked it up) gathers every matching stack in
	# the bag onto it, up to max_stack -- Minecraft's own "quick collect".
	if double and button == MOUSE_BUTTON_LEFT and _cursor_item != null:
		_collect_matching_into_cursor()
		_refresh_cursor_visual()
		return
	_on_slot_pressed("inventory", index, button)


func _on_inventory_hovered(index: int) -> void:
	_on_slot_hovered("inventory", index)


func _on_equipment_pressed(index: int) -> void:
	_on_slot_pressed("equipment", index, MOUSE_BUTTON_LEFT)


## A mouse button went down on a slot. An empty cursor is always a plain
## pick-up (immediate). Otherwise this STARTS a drag: right places one right
## away (same as a plain right click would); left waits for _end_drag() so a
## plain click still degrades to the existing whole-stack-move/swap rule.
func _on_slot_pressed(kind: String, index: int, button: int) -> void:
	var right := button == MOUSE_BUTTON_RIGHT
	if _cursor_item == null:
		match kind:
			"inventory":
				_click_inventory_slot(index, right)
			"equipment":
				_click_equipment_slot(index, right)
		_refresh_cursor_visual()
		return

	_drag_button = button
	_drag_slots = [[kind, index]]
	_drag_seen = {"%s:%d" % [kind, index]: true}
	if right:
		_place_cursor_amount(kind, index, 1)
	_refresh_cursor_visual()


## The mouse entered a new slot while a button is still held from
## _on_slot_pressed() -- extends the drag. Right-drag paints immediately
## (one per NEW slot); left-drag just records it, resolved on release.
func _on_slot_hovered(kind: String, index: int) -> void:
	if _drag_button == -1:
		return
	var key := "%s:%d" % [kind, index]
	if _drag_seen.has(key):
		return
	_drag_seen[key] = true
	_drag_slots.append([kind, index])
	if _drag_button == MOUSE_BUTTON_RIGHT:
		_place_cursor_amount(kind, index, 1)
		_refresh_cursor_visual()


## The drag button was released. A single-slot "drag" (a plain click)
## replays the exact same whole-stack-move/swap rule a click has always had;
## a real multi-slot left-drag splits whatever the cursor still holds into
## equal parts across every slot it crossed. Right-drags already placed
## everything as they went, so there's nothing left to do for them.
func _end_drag() -> void:
	if _drag_button == -1:
		return
	if _drag_button == MOUSE_BUTTON_LEFT:
		if _drag_slots.size() == 1:
			var only: Array = _drag_slots[0]
			match only[0]:
				"inventory":
					_click_inventory_slot(only[1], false)
				"equipment":
					_click_equipment_slot(only[1], false)
		elif _cursor_item != null:
			var per := _cursor_count / _drag_slots.size()
			if per > 0:
				for pair: Array in _drag_slots:
					_place_cursor_amount(pair[0], pair[1], per)
	_drag_button = -1
	_drag_slots.clear()
	_drag_seen.clear()
	_refresh_cursor_visual()


## Left click: move a WHOLE stack on/off the cursor (swapping if the slot
## holds a different item, OR the same item with a different origin tag --
## two origins never merge, see Inventory.move()'s own doc comment). Right
## click: pick up HALF (rounded up, empty cursor) or place exactly ONE (held
## cursor). Identical rules to CraftingScreen's own _click_inventory_slot().
func _click_inventory_slot(index: int, right: bool) -> void:
	var slot_item := Inventory.get_item(index)
	var slot_count := Inventory.get_count(index)
	var slot_tag := Inventory.get_tag(index)

	if _cursor_item == null:
		if slot_item == null:
			return
		var take := (ceili(slot_count / 2.0) if right else slot_count)
		Inventory.remove_at(index, take)
		_cursor_item = slot_item
		_cursor_count = take
		_cursor_tag = slot_tag
		return

	var same_stack := slot_item == _cursor_item and slot_tag == _cursor_tag
	if slot_item != null and not same_stack:
		if right:
			return  # right click never swaps -- only place-one onto empty/matching
		Inventory.remove_at(index, slot_count)
		Inventory.place_at(index, _cursor_item, _cursor_count, _cursor_tag)
		_cursor_item = slot_item
		_cursor_count = slot_count
		_cursor_tag = slot_tag
		return

	_place_cursor_amount("inventory", index, 1 if right else _cursor_count)


## Left click only -- right-clicking an EquipmentSlot always means "take it
## off" and is handled inline there, never touching the cursor (see its own
## _gui_input()). An empty cursor picks up what's worn; a held cursor equips
## it here if it fits (a matching piece already worn comes back onto the
## cursor, a swap). Equipment slots don't track origin, so the cursor's tag
## is always cleared going in either direction.
func _click_equipment_slot(eslot: int, right: bool) -> void:
	if right:
		return
	if _cursor_item == null:
		var worn := Inventory.take_equipped(eslot)
		if worn == null:
			return
		_cursor_item = worn
		_cursor_count = 1
		_cursor_tag = &""
		return
	_place_cursor_amount("equipment", eslot, 1)


## Places up to `amount` of the CURSOR's item (and its tag) into `kind`/
## `index` (an equipment slot ignores `amount` beyond 1 -- clothes are always
## 1-stacks, and never carry a tag). A mismatched item -- or, in the
## inventory, the same item with a different tag -- is silently skipped,
## matching Minecraft not letting you paint over an occupied, incompatible
## slot. Shared by a plain right click, each new slot a right-drag paints,
## and a left-drag's even split on release.
func _place_cursor_amount(kind: String, index: int, amount: int) -> void:
	if _cursor_item == null or amount <= 0:
		return
	match kind:
		"inventory":
			var slot_item := Inventory.get_item(index)
			if slot_item != null and (slot_item != _cursor_item or Inventory.get_tag(index) != _cursor_tag):
				return
			var not_placed := Inventory.place_at(index, _cursor_item, amount, _cursor_tag)
			_cursor_count -= (amount - not_placed)
		"equipment":
			var result := Inventory.equip_cursor_item(index, _cursor_item)
			if not result["accepted"]:
				return
			_cursor_count -= 1
			var previous: Item = result.get("previous")
			if previous != null:
				_cursor_item = previous
				_cursor_count = 1
				_cursor_tag = &""
	if _cursor_count <= 0:
		_cursor_item = null
		_cursor_count = 0
		_cursor_tag = &""


## Minecraft's "quick collect": tops the cursor's stack up (to max_stack)
## from every bag slot holding the same item AND tag (two origins never
## merge, see Inventory.move()), in slot order.
func _collect_matching_into_cursor() -> void:
	if _cursor_item == null:
		return
	for i in Inventory.SLOT_COUNT:
		if _cursor_count >= _cursor_item.max_stack():
			break
		if Inventory.get_item(i) != _cursor_item or Inventory.get_tag(i) != _cursor_tag:
			continue
		var room := _cursor_item.max_stack() - _cursor_count
		var take := mini(room, Inventory.get_count(i))
		if take <= 0:
			continue
		Inventory.remove_at(i, take)
		_cursor_count += take


## Clicking outside every slot (PauseMenu's backdrop, i.e. outside the whole
## window) while the cursor holds something throws it into the world at the
## player's feet -- same as Minecraft dropping a held stack outside the
## inventory window.
func drop_cursor_to_world() -> void:
	_cancel_drag()
	if _cursor_item == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player):
		ItemPickup.spawn_dropped(player.get_parent(), _cursor_item, _cursor_count, player.global_position, false, _cursor_tag)
	_cursor_item = null
	_cursor_count = 0
	_cursor_tag = &""
	_refresh_cursor_visual()


## Closing the menu (or switching away from the Inventario tab) with
## something on the cursor puts it back in the bag -- nothing is ever
## silently lost.
func return_cursor_to_inventory() -> void:
	_cancel_drag()
	if _cursor_item == null:
		return
	var leftover := Inventory.add(_cursor_item, _cursor_count, _cursor_tag)
	if leftover > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player != null and is_instance_valid(player):
			ItemPickup.spawn_dropped(player.get_parent(), _cursor_item, leftover, player.global_position, false, _cursor_tag)
	_cursor_item = null
	_cursor_count = 0
	_cursor_tag = &""
	_refresh_cursor_visual()


func _cancel_drag() -> void:
	_drag_button = -1
	_drag_slots.clear()
	_drag_seen.clear()


func _build_cursor_visual() -> void:
	_cursor_visual = PanelContainer.new()
	_cursor_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_visual.custom_minimum_size = Vector2(40, 40)
	_cursor_visual.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	_cursor_visual.add_theme_stylebox_override("panel", sb)
	add_child(_cursor_visual)

	_cursor_swatch = ColorRect.new()
	_cursor_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_swatch.custom_minimum_size = Vector2(32, 32)
	_cursor_visual.add_child(_cursor_swatch)

	_cursor_letter = Label.new()
	_cursor_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cursor_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cursor_letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cursor_letter.add_theme_font_size_override("font_size", 16)
	_cursor_visual.add_child(_cursor_letter)

	_cursor_count_label = Label.new()
	_cursor_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cursor_count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_cursor_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cursor_count_label.add_theme_font_size_override("font_size", UiKit.TEXT_SIZE)
	_cursor_count_label.add_theme_constant_override("outline_size", 4)
	_cursor_count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_cursor_visual.add_child(_cursor_count_label)


func _refresh_cursor_visual() -> void:
	_cursor_visual.visible = _cursor_item != null
	if _cursor_item == null:
		return
	_cursor_swatch.color = _cursor_item.color
	_cursor_letter.text = Loc.t(_cursor_item.display_name).left(1).to_upper()
	_cursor_count_label.text = (str(_cursor_count) if _cursor_count > 1 else "")
