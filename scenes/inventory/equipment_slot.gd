class_name EquipmentSlot
extends PanelContainer
## One equipment slot beside the character (worn clothes, armor, rings,
## accessories). Shows what's worn (placeholder colored square + letter) or,
## when empty, what it takes (tooltip). Right-click always takes off whatever
## is worn (Inventory.unequip(), straight back to the bag) -- that gesture
## doesn't touch the cursor at all, so it's handled inline right here rather
## than through InventoryPanel. Left click routes through InventoryPanel's
## shared Minecraft cursor (see its class doc): an empty slot's worn item, if
## any, goes onto the cursor; a held cursor gets equipped here if it fits
## (whatever was worn before comes back onto the cursor, a swap).

signal pressed(index: int)

var index := 0

var _swatch: ColorRect
var _letter: Label


func _init(equipment_index: int = 0) -> void:
	index = equipment_index
	custom_minimum_size = InventorySlot.SLOT_SIZE
	add_theme_stylebox_override("panel", InventorySlot.box_style())


func _ready() -> void:
	_swatch = ColorRect.new()
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.custom_minimum_size = Vector2(44, 44)
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_swatch)

	_letter = Label.new()
	_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.size_flags_vertical = Control.SIZE_FILL
	_letter.add_theme_font_size_override("font_size", 24)
	add_child(_letter)

	# Named methods, not lambdas: signals on autoloads outlive every screen.
	Inventory.equipment_changed.connect(refresh)
	OptionsStore.language_changed.connect(_on_language_changed)
	OptionsStore.theme_changed.connect(_on_theme_changed)
	refresh()


func _on_theme_changed(_theme: String) -> void:
	add_theme_stylebox_override("panel", InventorySlot.box_style())


func refresh() -> void:
	var item := Inventory.get_equipped(index)
	_swatch.visible = item != null
	_letter.visible = item != null
	if item == null:
		tooltip_text = Loc.t(Item.equip_slot_label(Inventory.EQUIPMENT_SLOTS[index]))
		return
	_swatch.color = item.color
	_letter.text = Loc.t(item.display_name).left(1).to_upper()
	tooltip_text = item.tooltip()


func _on_language_changed(_language: String) -> void:
	refresh()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		Inventory.unequip(index)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(index)
		accept_event()
