class_name CraftingScreen
extends CanvasLayer
## The screen a Workbench (a PlacedObject whose Item.opens_crafting is true --
## see ShopFixtures) opens on Interact: a 4x4 SHAPED crafting grid
## (Minecraft-style -- a recipe must match both the right ingredients AND
## their exact relative layout, see CraftDb.find_match()) plus a mirror of the
## player's own inventory to pull ingredients from.
##
## Interaction is the standard Minecraft crafting-grid feel, not the
## Inventario tab's drag-and-drop (see InventorySlot): left click picks up or
## places a WHOLE stack onto/from a floating "cursor" that follows the mouse;
## right click picks up HALF a stack (rounded up) with an empty cursor, or
## places exactly ONE with a held cursor -- so filling several grid cells one
## at a time from a single inventory stack takes one right click per cell
## instead of dragging the whole stack in.
##
## Holding a button down and dragging across several slots (cursor already
## holding something) paints all of them in one motion -- a follow-up after
## the one-click-per-cell version: right-drag places ONE in
## each slot as the mouse passes over it (immediately, same rule as a single
## right click); left-drag defers until release, then splits the held stack
## into equal parts across every slot it crossed (a plain click, i.e. only
## one slot ever "crossed", degrades to the existing whole-stack-move
## behaviour for free). `_on_slot_pressed()` starts the gesture,
## `_on_slot_hovered()` extends it, `_end_drag()` resolves it.
##
## Every ingredient physically LEAVES Inventory the moment it's picked up
## onto the cursor or dropped in a grid cell, and comes back on close() (or
## drops in the world if Inventory has no room) -- nothing is "reserved",
## same as Minecraft's own crafting table.
##
## The cursor and every grid cell also carry an origin TAG alongside their
## item/count (see Inventory.TAG_* consts) -- an ingredient picked up from
## Inventory keeps whatever tag it already had, and crafted OUTPUT is always
## tagged Inventory.TAG_CRAFTED, so a stack merges/swaps as one unit with
## its tag (same rule Inventory.move() uses): the crafted output won't
## silently merge onto a same-item stack of some OTHER origin already on the
## cursor. GiftScreen is what actually reads a stack's tag (a gift's Favor
## is worth more from some origins than others).
##
## Built fresh every time (static open() spawns it, close_screen() frees it).
## Doesn't pause the tree (day/night, NPCs, etc. keep going) -- just locks
## player movement, same as ShopScreen/GiftScreen (standing at a fixture, not
## a full-screen minigame).

const GRID_SIZE := 4
const CELL_COUNT := GRID_SIZE * GRID_SIZE
const PANEL_WIDTH := 620.0
const INVENTORY_LIST_HEIGHT := 220.0

var _player: Node

var _grid_items: Array = []   # Item or null, CELL_COUNT entries
var _grid_counts: Array = []  # int, CELL_COUNT entries
var _grid_tags: Array = []    # StringName, CELL_COUNT entries (see Inventory.TAG_*)
var _cursor_item: Item = null
var _cursor_count := 0
var _cursor_tag: StringName = &""

var _output_recipe: CraftRecipe
var _output_offset := Vector2i.ZERO

## Drag-paint state (see the class doc comment): -1 when no drag is active,
## else whichever mouse button started it. `_drag_slots` is every distinct
## [kind, index] pair the drag has crossed, in visit order; `_drag_seen`
## mirrors it as a Dictionary for O(1) dedup.
var _drag_button := -1
var _drag_slots: Array = []
var _drag_seen: Dictionary = {}

var _grid_slots: Array[CraftingSlot] = []
var _inv_slots: Array[CraftingSlot] = []
var _output_slot: CraftingSlot
var _cursor_visual: PanelContainer
var _cursor_swatch: ColorRect
var _cursor_letter: Label
var _cursor_count_label: Label
var _feedback_label: Label
var _feedback_timer: Timer


## Opens the crafting screen for `player`, inside the world's own scene.
static func open(player: Node) -> CraftingScreen:
	var existing := player.get_tree().get_first_node_in_group("crafting_screen")
	if existing != null:
		return existing as CraftingScreen
	var screen := CraftingScreen.new()
	screen._player = player
	player.get_tree().current_scene.add_child(screen)
	if player != null and player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


func _ready() -> void:
	add_to_group("crafting_screen")
	layer = 40
	_grid_items.resize(CELL_COUNT)
	_grid_items.fill(null)
	_grid_counts.resize(CELL_COUNT)
	_grid_counts.fill(0)
	_grid_tags.resize(CELL_COUNT)
	_grid_tags.fill(&"")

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

	_build_cursor_visual()

	Inventory.changed.connect(_refresh_inventory_slots)
	_refresh_all()


func _process(_delta: float) -> void:
	if _cursor_item != null:
		_cursor_visual.position = get_viewport().get_mouse_position() + Vector2(10, 10)


## Deliberately does NOT close on "interact" like ShopScreen/GiftScreen do --
## "interact" IS right-click (see Keybinds/project.godot: mouse-only, no
## keyboard binding), which every CraftingSlot also uses for its own
## pick-up-half/place-one gesture. _input() fires before a Control's own
## _gui_input(), so treating "interact" as a close trigger here would close
## the screen on every single right-click split instead of ever reaching the
## slot (a real bug, found via testing). Esc (ui_cancel/toggle_pause) and the Cerrar
## button are the only ways to close this one.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_screen()
		return
	# Caught globally (not per-slot) because release can land anywhere --
	# outside every slot, outside the panel, even outside the window.
	if event is InputEventMouseButton and not event.pressed and event.button_index == _drag_button:
		_end_drag()


func close_screen() -> void:
	_return_all_to_inventory()
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()


## Every grid cell and whatever's on the cursor goes back to Inventory (drops
## in the world if it doesn't fit) -- same as closing a Minecraft crafting
## table, nothing is ever silently lost.
func _return_all_to_inventory() -> void:
	for i in CELL_COUNT:
		if _grid_items[i] != null:
			_return_stack(_grid_items[i], _grid_counts[i], _grid_tags[i])
			_grid_items[i] = null
			_grid_counts[i] = 0
			_grid_tags[i] = &""
	if _cursor_item != null:
		_return_stack(_cursor_item, _cursor_count, _cursor_tag)
		_cursor_item = null
		_cursor_count = 0
		_cursor_tag = &""


func _return_stack(item: Item, count: int, tag: StringName = &"") -> void:
	var leftover := Inventory.add(item, count, tag)
	if leftover > 0 and _player != null and is_instance_valid(_player):
		ItemPickup.spawn_dropped(_player.get_parent(), item, leftover, _player.global_position, false, tag)


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)

	body.add_child(_build_header())
	body.add_child(UiKit.body_text(
		"Click: todo el montón. Click derecho: de a uno. Arrastrando: derecho pone uno en cada celda, izquierdo reparte en partes iguales.",
		16, UiKit.LOCKED))
	body.add_child(_build_grid_row())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = INVENTORY_LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var inv_grid := GridContainer.new()
	inv_grid.columns = Inventory.COLUMNS
	inv_grid.add_theme_constant_override("h_separation", 8)
	inv_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(inv_grid)
	for i in Inventory.SLOT_COUNT:
		var slot := CraftingSlot.new("inventory", i)
		slot.pressed.connect(_on_slot_pressed)
		slot.hovered.connect(_on_slot_hovered)
		inv_grid.add_child(slot)
		_inv_slots.append(slot)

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
	row.add_child(UiKit.label("Banco de trabajo", 28, UiKit.ACCENT))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var close_button := UiKit.button("Cerrar", 18)
	close_button.custom_minimum_size = Vector2(100, 36)
	close_button.pressed.connect(close_screen)
	row.add_child(close_button)
	return row


func _build_grid_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var grid := GridContainer.new()
	grid.columns = GRID_SIZE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in CELL_COUNT:
		var slot := CraftingSlot.new("grid", i)
		slot.pressed.connect(_on_slot_pressed)
		slot.hovered.connect(_on_slot_hovered)
		grid.add_child(slot)
		_grid_slots.append(slot)
	row.add_child(grid)

	row.add_child(UiKit.label("->", 28, UiKit.LOCKED))

	_output_slot = CraftingSlot.new("output", 0)
	_output_slot.pressed.connect(_on_slot_pressed)
	row.add_child(_output_slot)

	return row


## Convenience for a plain, no-drag click (press + immediate release on the
## SAME slot) -- what tests call directly to simulate one without
## synthesizing real mouse events. Real presses go through
## _on_slot_pressed(), which starts a drag instead when the cursor already
## holds something; this just closes that drag out again right away.
func _on_slot_clicked(kind: String, index: int, right: bool) -> void:
	_on_slot_pressed(kind, index, MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT)
	_end_drag()


## A mouse button went down on a slot. Output always resolves immediately
## (never drags). An empty cursor is always a plain pick-up (also immediate
## -- dragging only ever moves what the cursor ALREADY holds). Otherwise
## this STARTS a drag: right places one right away (same as a plain right
## click would); left waits for _end_drag() so a plain click still degrades
## to the existing whole-stack-move/swap behaviour.
func _on_slot_pressed(kind: String, index: int, button: int) -> void:
	if kind == "output":
		_take_output()
		_refresh_all()
		return

	var right := button == MOUSE_BUTTON_RIGHT
	if _cursor_item == null:
		match kind:
			"inventory":
				_click_inventory_slot(index, right)
			"grid":
				_click_grid_cell(index, right)
		_refresh_all()
		return

	_drag_button = button
	_drag_slots = [[kind, index]]
	_drag_seen = {"%s:%d" % [kind, index]: true}
	if right:
		_place_cursor_amount(kind, index, 1)
	_refresh_all()


## The mouse entered a new slot while a button is still held from
## _on_slot_pressed() -- extends the drag. Right-drag paints immediately
## (one per NEW slot); left-drag just records it, resolved on release by
## _end_drag().
func _on_slot_hovered(kind: String, index: int) -> void:
	if _drag_button == -1 or kind == "output":
		return
	var key := "%s:%d" % [kind, index]
	if _drag_seen.has(key):
		return
	_drag_seen[key] = true
	_drag_slots.append([kind, index])
	if _drag_button == MOUSE_BUTTON_RIGHT:
		_place_cursor_amount(kind, index, 1)
		_refresh_all()


## The drag button was released (see _input()). A single-slot "drag" (a
## plain click) replays the exact same whole-stack-move/swap rule a click
## has always had; a real multi-slot left-drag instead splits whatever the
## cursor still holds into equal parts across every slot it crossed (any
## slot holding a different item just gets skipped by _place_cursor_amount,
## same as it would for a single right-click). Right-drags already placed
## everything as they went, so there's nothing left to do here for them.
func _end_drag() -> void:
	if _drag_button == -1:
		return
	if _drag_button == MOUSE_BUTTON_LEFT:
		if _drag_slots.size() == 1:
			var only: Array = _drag_slots[0]
			match only[0]:
				"inventory":
					_click_inventory_slot(only[1], false)
				"grid":
					_click_grid_cell(only[1], false)
		elif _cursor_item != null:
			var per := _cursor_count / _drag_slots.size()
			if per > 0:
				for pair: Array in _drag_slots:
					_place_cursor_amount(pair[0], pair[1], per)
	_drag_button = -1
	_drag_slots.clear()
	_drag_seen.clear()
	_refresh_all()


## Left click: move a WHOLE stack on/off the cursor (swapping if the slot
## holds a different item, OR the same item with a different origin tag --
## two origins never merge, see Inventory.move()'s own doc comment). Right
## click: pick up HALF (rounded up, empty cursor) or place exactly ONE (held
## cursor).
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


func _click_grid_cell(index: int, right: bool) -> void:
	var cell_item: Item = _grid_items[index]
	var cell_count: int = _grid_counts[index]
	var cell_tag: StringName = _grid_tags[index]

	if _cursor_item == null:
		if cell_item == null:
			return
		var take := (ceili(cell_count / 2.0) if right else cell_count)
		_grid_counts[index] -= take
		if _grid_counts[index] <= 0:
			_grid_items[index] = null
			_grid_counts[index] = 0
			_grid_tags[index] = &""
		_cursor_item = cell_item
		_cursor_count = take
		_cursor_tag = cell_tag
		return

	var same_stack := cell_item == _cursor_item and cell_tag == _cursor_tag
	if cell_item != null and not same_stack:
		if right:
			return
		_grid_items[index] = _cursor_item
		_grid_counts[index] = _cursor_count
		_grid_tags[index] = _cursor_tag
		_cursor_item = cell_item
		_cursor_count = cell_count
		_cursor_tag = cell_tag
		return

	_place_cursor_amount("grid", index, 1 if right else _cursor_count)


## Places up to `amount` of the CURSOR's item (and its tag) into `kind`/
## `index` (must be empty or already hold the same item AND tag -- a
## mismatch is silently skipped, matching Minecraft not letting you paint
## over an occupied, mismatched slot). Shared by a plain right-click, each
## new slot a right-drag paints, and a left-drag's even split on release.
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
		"grid":
			var cell_item: Item = _grid_items[index]
			if cell_item != null and (cell_item != _cursor_item or _grid_tags[index] != _cursor_tag):
				return
			var room: int = _cursor_item.max_stack() - _grid_counts[index]
			var placed := mini(amount, room)
			if placed <= 0:
				return
			_grid_items[index] = _cursor_item
			_grid_counts[index] += placed
			_grid_tags[index] = _cursor_tag
			_cursor_count -= placed
	if _cursor_count <= 0:
		_cursor_item = null
		_cursor_count = 0
		_cursor_tag = &""


## Clicking the output preview crafts one batch: consumes 1 ingredient from
## each of the matched recipe's cells and adds the output, tagged
## Inventory.TAG_CRAFTED, onto the cursor (merging if it already holds the
## SAME item AND tag; refuses if it holds something else -- including a
## same-item stack of some OTHER origin, see Inventory.move()'s doc comment
## -- or if the output wouldn't all fit -- no partial consumption).
func _take_output() -> void:
	if _output_recipe == null:
		return
	var output := _output_recipe.output_item()
	if output == null:
		return
	if _cursor_item != null and (_cursor_item != output or _cursor_tag != Inventory.TAG_CRAFTED):
		return
	var room := output.max_stack() - _cursor_count
	if room < _output_recipe.output_count:
		return
	_consume_grid_for_recipe(_output_recipe, _output_offset)
	_cursor_item = output
	_cursor_tag = Inventory.TAG_CRAFTED
	_cursor_count += _output_recipe.output_count
	_show_feedback(Loc.t("Crafteaste %s.") % Loc.t(output.display_name))
	Achievements.report(&"craft_first")


func _consume_grid_for_recipe(recipe: CraftRecipe, offset: Vector2i) -> void:
	for ry in recipe.rows:
		for rx in recipe.columns:
			if recipe.cell_id(ry, rx) == &"":
				continue
			var gi := (offset.y + ry) * GRID_SIZE + (offset.x + rx)
			_grid_counts[gi] -= 1
			if _grid_counts[gi] <= 0:
				_grid_items[gi] = null
				_grid_counts[gi] = 0
				_grid_tags[gi] = &""


func _refresh_all() -> void:
	for i in _grid_slots.size():
		_grid_slots[i].set_display(_grid_items[i], _grid_counts[i])
	_refresh_inventory_slots()
	_refresh_output()
	_refresh_cursor_visual()


func _refresh_inventory_slots(_x = null) -> void:
	for slot in _inv_slots:
		slot.set_display(Inventory.get_item(slot.index), Inventory.get_count(slot.index))


func _refresh_output() -> void:
	var found := CraftDb.find_match(_grid_item_ids(), GRID_SIZE)
	_output_recipe = found.get("recipe")
	_output_offset = found.get("offset", Vector2i.ZERO)
	if _output_recipe == null:
		_output_slot.set_display(null, 0)
	else:
		_output_slot.set_display(_output_recipe.output_item(), _output_recipe.output_count)


func _grid_item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.resize(CELL_COUNT)
	for i in CELL_COUNT:
		ids[i] = (_grid_items[i].id if _grid_items[i] != null else &"")
	return ids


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


func _show_feedback(text: String) -> void:
	_feedback_label.text = text
	_feedback_timer.start()


func _clear_feedback() -> void:
	_feedback_label.text = ""
