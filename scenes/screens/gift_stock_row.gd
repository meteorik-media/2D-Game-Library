class_name GiftStockRow
extends PanelContainer
## One row in GiftScreen's scrollable item list: icon, name, an owned-count
## badge, an origin label (Inventory.tag_label() -- "Comprado"/"Crafteado"/
## etc, see Inventory.TAG_*), a "+N Favor" amount (instead of ShopStockRow's
## coin + price -- a gift isn't a purchase; this amount already reflects
## GiftScreen.TAG_MULTIPLIERS for this stack's origin), and a Regalar button.
## The SAME item from two different origins is two separate rows (they never
## merge in Inventory, see its move()'s own doc comment), each worth its own
## Favor amount -- the origin label is what tells them apart on screen.
## Stateless display, same as ShopStockRow -- GiftScreen rebuilds the whole
## list on every gift/close.

signal action_pressed(item: Item, tag: StringName)

const ROW_HEIGHT := 56.0
const ICON_SIZE := Vector2(40, 40)

## This row's origin tag (see Inventory.TAG_*) -- public so a same-item,
## different-origin pair of rows can be told apart without parsing the
## origin label back out of the display text (tests do exactly this).
var tag: StringName = &""


func _init(the_item: Item, owned_count: int, favor_amount: float, action_label: String, the_tag: StringName = &"") -> void:
	tag = the_tag
	custom_minimum_size.y = ROW_HEIGHT
	add_theme_stylebox_override("panel", InventorySlot.box_style())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)

	var icon_box := Control.new()
	icon_box.custom_minimum_size = ICON_SIZE
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon_box)

	if the_item.icon != null:
		var icon := TextureRect.new()
		icon.texture = the_item.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_box.add_child(icon)
	else:
		var swatch := ColorRect.new()
		swatch.color = the_item.color
		swatch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_box.add_child(swatch)

	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_box)
	name_box.add_child(UiKit.label(the_item.display_name, 20))
	var count_label := Label.new()
	count_label.text = "x%d  ·  %s" % [owned_count, Inventory.tag_label(the_tag)]
	count_label.add_theme_font_size_override("font_size", 16)
	count_label.add_theme_color_override("font_color", UiKit.LOCKED)
	name_box.add_child(count_label)

	var favor_label := Label.new()
	favor_label.text = "+%.0f" % favor_amount
	favor_label.custom_minimum_size.x = 48.0
	favor_label.add_theme_color_override("font_color", UiKit.ACCENT)
	row.add_child(favor_label)

	var action := UiKit.button(action_label, 18)
	action.custom_minimum_size = Vector2(96, 36)
	action.pressed.connect(func() -> void: action_pressed.emit(the_item, the_tag))
	row.add_child(action)

	tooltip_text = the_item.tooltip()
