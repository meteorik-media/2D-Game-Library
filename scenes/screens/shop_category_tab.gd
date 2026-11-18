class_name ShopCategoryTab
extends PanelContainer
## One square category-filter tab for ShopScreen's stock list, Minecraft-
## creative-inventory style: a column of these sticks out from the shop
## panel's left edge, each showing just a representative item's swatch/icon
## (no text -- the category name is the tooltip, translated). `category`
## is an Item.Category, or CATEGORY_ALL for the "everything" tab.

signal pressed(category: int)

const SIZE := Vector2(48, 48)
const ICON_SIZE := Vector2(32, 32)

var category := -1  # overwritten in _init(); -1 matches ShopScreen.CATEGORY_ALL
var active := false:
	set(value):
		active = value
		_apply_style()

var _swatch: ColorRect
var _icon: TextureRect


## `sample_item` is any item of this category (used for its swatch/icon), or
## null for the "All" tab, which gets a plain accent swatch instead. This tab
## is rebuilt fresh every time the shop opens, so `label_source` (a Spanish
## source string) is translated once here rather than re-bound live -- same
## convention as any freshly-instantiated screen (see Loc).
func _init(tab_category: int, sample_item: Item, label_source: String) -> void:
	category = tab_category
	custom_minimum_size = SIZE
	_apply_style()
	tooltip_text = Loc.t(label_source)

	_swatch = ColorRect.new()
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.custom_minimum_size = ICON_SIZE
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_swatch.color = sample_item.color if sample_item != null else UiKit.ACCENT
	add_child(_swatch)

	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = ICON_SIZE
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if sample_item != null and sample_item.icon != null:
		_icon.texture = sample_item.icon
		_swatch.visible = false
	add_child(_icon)


func _apply_style() -> void:
	add_theme_stylebox_override("panel", InventorySlot.box_style(false, active))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(category)
		accept_event()
