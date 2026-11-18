class_name CraftingSlot
extends PanelContainer
## One clickable slot in CraftingScreen -- an inventory row, a grid cell, or
## the output preview (`kind` + `index` identify which; CraftingScreen reads
## them off the `clicked` signal to know what to do). Purely a display + input
## surface: CraftingScreen pushes what to show via set_display() and reacts to
## `clicked` -- same split as ShopStockRow/GiftStockRow (stateless rows, the
## owning screen holds every rule).
##
## Left click moves a WHOLE stack on/off CraftingScreen's own floating
## "cursor"; right click moves HALF a stack (rounded up, empty cursor) or
## exactly ONE (held cursor) -- the standard Minecraft crafting-grid feel, not
## the Inventario tab's native drag-and-drop (see InventorySlot). Holding
## either button and dragging across several slots (while the cursor holds
## something) paints all of them: right = one per slot, left = the held
## stack split into equal parts on release -- see CraftingScreen's
## `_on_slot_pressed()`/`_on_slot_hovered()`/`_end_drag()`, which is where
## `pressed`/`hovered` actually get acted on.

signal pressed(kind: String, index: int, button: int)
signal hovered(kind: String, index: int)

const SLOT_SIZE := Vector2(56, 56)

var kind: String
var index := 0

var _swatch: ColorRect
var _icon: TextureRect
var _letter: Label
var _count_label: Label


## Builds every child right here in _init(), not _ready() -- this slot is
## constructed and immediately populated via set_display() by the owning
## screen within the SAME synchronous call (see CraftingScreen._refresh_all()),
## before it would necessarily have had its own _ready() called yet. Mirrors
## ShopStockRow/GiftStockRow (built fresh, fully formed, in _init()) rather
## than InventorySlot (a long-lived grid slot that refreshes itself later).
func _init(slot_kind: String, slot_index: int) -> void:
	kind = slot_kind
	index = slot_index
	custom_minimum_size = SLOT_SIZE
	add_theme_stylebox_override("panel", InventorySlot.box_style())
	mouse_entered.connect(func() -> void: hovered.emit(kind, index))

	_swatch = ColorRect.new()
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.custom_minimum_size = Vector2(40, 40)
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_swatch)

	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(40, 40)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_icon)

	_letter = Label.new()
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.size_flags_vertical = Control.SIZE_FILL
	_letter.add_theme_font_size_override("font_size", 20)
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

	set_display(null, 0)


func set_display(item: Item, count: int) -> void:
	var filled := item != null
	_swatch.visible = filled and item.icon == null
	_icon.visible = filled and item.icon != null
	_letter.visible = _swatch.visible
	_count_label.visible = filled and count > 1
	if not filled:
		tooltip_text = ""
		return
	_swatch.color = item.color
	_icon.texture = item.icon
	_letter.text = Loc.t(item.display_name).left(1).to_upper()
	_count_label.text = str(count)
	tooltip_text = item.tooltip()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
		pressed.emit(kind, index, event.button_index)
		accept_event()
