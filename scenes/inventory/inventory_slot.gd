class_name InventorySlot
extends PanelContainer
## One bordered inventory slot: shows its Item (placeholder colored square +
## first letter, or the item's icon) and stack count, has a hover tooltip.
##
## Two entirely different modes, picked by the constructor flags:
##  - select_only (the in-world HotbarHud): display + click-to-select ONLY,
##    handled inline right here -- no cursor-carry, no signals, unchanged
##    from how this class always worked.
##  - interactive and NOT select_only (the Inventario tab): the same
##    Minecraft cursor-carry click/drag-paint/double-click gestures as
##    CraftingSlot (see its class doc for the exact rules) -- this slot only
##    emits `pressed`/`hovered`; InventoryPanel does the actual item-moving,
##    shared with EquipmentSlot (equipping is just "placing" into a
##    different kind of slot).
##  - `interactive = false` (frozen display-only slots, if any exist):
##    mouse ignored entirely, same as always.
##
## Godot's native Control drag-and-drop (_get_drag_data/_can_drop_data/
## _drop_data) USED to power reorganizing + equipping here, but it can't
## coexist with drag-paint -- Godot's own drag machinery swallows the hover
## events painting depends on -- and reorganizing via it had gone flaky in
## practice. Replaced outright with the click model (see TODOs.txt).
##
## Every child Control is MOUSE_FILTER_IGNORE on purpose -- a default (STOP)
## child would swallow the mouse before the slot ever sees a click.

const SLOT_SIZE := Vector2(64, 64)
## How long between two left-click presses on ANY slot still counts as one
## double-click (ms) -- see InventoryPanel._on_inventory_pressed().
const DOUBLE_CLICK_MS := 400

## Emitted by a plain press (not select_only) -- `button` is a MOUSE_BUTTON_*
## constant, `double` is true when this press followed another left click
## within DOUBLE_CLICK_MS (of any slot, not necessarily this one).
signal pressed(index: int, button: int, double: bool)
## Emitted when the mouse enters this slot -- InventoryPanel only acts on it
## while a drag-paint is in progress (see its _on_slot_hovered()).
signal hovered(index: int)

var index := 0
## False for display-only slots: mouse ignored, so clicks pass through to
## gameplay.
var interactive := true
## The in-world hotbar's mode: a click selects the slot (like its key) and
## swallows the click so it doesn't also attack; no cursor-carry at all.
var select_only := false

var _swatch: ColorRect
var _letter: Label
var _icon: TextureRect
var _count_label: Label
var _hotkey_label: Label
var _tag_badge: Control
var _tag_badge_rect: ColorRect
var _last_left_click_ms := -1000000


func _init(slot_index: int = 0, is_interactive: bool = true, is_select_only: bool = false) -> void:
	index = slot_index
	interactive = is_interactive
	select_only = is_select_only
	if not interactive:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SLOT_SIZE
	_apply_style()


## Bordered dark box used by slots and by the empty placeholder boxes around
## them in the Inventario tab, so they all read as one family.
## `hotbar` gives the slots that double as hotbar an accent-tinted border;
## `active` (the selected hotbar slot) a thicker white one. The border is
## drawn inside the box, so the thicker one doesn't change the layout.
static func box_style(hotbar: bool = false, active: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.PANEL_BG
	sb.set_border_width_all(4 if active else 2)
	sb.border_color = Color.WHITE if active else (UiKit.ACCENT.darkened(0.45) if hotbar else UiKit.LOCKED)
	sb.set_content_margin_all(6)  # keeps the count label's glyphs inside the border
	return sb


func _ready() -> void:
	_swatch = ColorRect.new()
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.custom_minimum_size = Vector2(44, 44)
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_swatch)

	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(44, 44)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_icon)

	_letter = Label.new()
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.size_flags_vertical = Control.SIZE_FILL  # Label defaults to SHRINK_CENTER
	_letter.add_theme_font_size_override("font_size", 24)
	add_child(_letter)

	_count_label = Label.new()
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count_label.size_flags_vertical = Control.SIZE_FILL
	_count_label.add_theme_font_size_override("font_size", UiKit.TEXT_SIZE)
	_count_label.add_theme_constant_override("outline_size", 4)
	_count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(_count_label)

	_hotkey_label = Label.new()
	_hotkey_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotkey_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_hotkey_label.clip_text = true  # a long key name must never widen the slot
	_hotkey_label.size_flags_vertical = Control.SIZE_FILL
	_hotkey_label.add_theme_font_size_override("font_size", 16)
	_hotkey_label.add_theme_color_override("font_color", UiKit.ACCENT)
	_hotkey_label.add_theme_constant_override("outline_size", 4)
	_hotkey_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hotkey_label.visible = index < Inventory.HOTBAR_SLOTS
	add_child(_hotkey_label)

	# Origin-tag corner badge (see Inventory.TAG_*/tag_color()) -- top-right,
	# the one corner count_label (bottom-right) and _hotkey_label (top-left)
	# leave free. A plain Control shrunk to a corner (matching _swatch/_icon's
	# own fill-a-child-Control pattern) since a bare ColorRect has no
	# alignment concept of its own to place it there directly.
	_tag_badge = Control.new()
	_tag_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_badge.custom_minimum_size = Vector2(12, 12)
	_tag_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	_tag_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_tag_badge)

	_tag_badge_rect = ColorRect.new()
	_tag_badge_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_badge_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tag_badge.add_child(_tag_badge_rect)

	# Named methods, not lambdas: these signals live on autoloads that outlive
	# every screen (see the autoload signal + lambda leak note in memory).
	Inventory.changed.connect(refresh)
	Inventory.active_changed.connect(_apply_style)
	OptionsStore.theme_changed.connect(_on_theme_changed)
	Keybinds.rebound.connect(_on_rebound)
	Keybinds.reset_done.connect(_refresh_hotkey)
	mouse_entered.connect(_on_mouse_entered)

	refresh()
	_refresh_hotkey()


func _on_theme_changed(_theme: String) -> void:
	_apply_style()


func _apply_style() -> void:
	add_theme_stylebox_override("panel", box_style(index < Inventory.HOTBAR_SLOTS, index == Inventory.active_slot))


## Re-reads this slot from the Inventory.
func refresh() -> void:
	var item := Inventory.get_item(index)
	var filled := item != null
	_swatch.visible = filled and item.icon == null
	_icon.visible = filled and item.icon != null
	_letter.visible = _swatch.visible
	_count_label.visible = filled and Inventory.get_count(index) > 1

	if not filled:
		tooltip_text = ""
		_tag_badge.visible = false
		return
	_swatch.color = item.color
	_icon.texture = item.icon
	_letter.text = Loc.t(item.display_name).left(1).to_upper()
	_count_label.text = str(Inventory.get_count(index))

	var tag := Inventory.get_tag(index)
	_tag_badge.visible = tag != &""
	if _tag_badge.visible:
		_tag_badge_rect.color = Inventory.tag_color(tag)
	tooltip_text = item.tooltip(tag)


func _on_rebound(_action: StringName, _kind: String) -> void:
	_refresh_hotkey()


## Shows this slot's hotbar key (top-left) while it's one of the hotbar slots.
func _refresh_hotkey() -> void:
	if index < Inventory.HOTBAR_SLOTS:
		_hotkey_label.text = Keybinds.get_binding_label(StringName("hotbar_%d" % (index + 1)), "key")


func _on_mouse_entered() -> void:
	if interactive and not select_only:
		hovered.emit(index)


func _gui_input(event: InputEvent) -> void:
	if not interactive or not event is InputEventMouseButton or not event.pressed:
		return
	if select_only:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Inventory.set_active(index)  # only SELECTS the slot; using it is what interact/attack do
			accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
		return
	var double := false
	if event.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec()
		double = now - _last_left_click_ms < DOUBLE_CLICK_MS
		_last_left_click_ms = now
	pressed.emit(index, event.button_index, double)
	accept_event()
