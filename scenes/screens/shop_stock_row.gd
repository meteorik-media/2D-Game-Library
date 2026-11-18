class_name ShopStockRow
extends PanelContainer
## One row in ShopScreen's scrollable stock list: icon, name, an owned-count
## badge (sell mode only), a coin + price tag, and a Comprar/Vender button.
## Stateless display -- ShopScreen rebuilds the whole list on every purchase/
## sale/filter change rather than having rows self-refresh.

signal action_pressed(item: Item)

const ROW_HEIGHT := 56.0
const ICON_SIZE := Vector2(40, 40)
const COIN_SIZE := 16.0
const COIN_COLOR := Color(1.0, 0.82, 0.25)
const COIN_RIM_COLOR := Color(0.72, 0.5, 0.1)

var item: Item


## `owned_count`: -1 hides the badge (buy mode); >=0 shows "xN" (sell mode).
func _init(the_item: Item, price: int, action_label: String, owned_count: int, enabled: bool) -> void:
	item = the_item
	custom_minimum_size.y = ROW_HEIGHT
	add_theme_stylebox_override("panel", InventorySlot.box_style())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)

	var icon_box := Control.new()
	icon_box.custom_minimum_size = ICON_SIZE
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon_box)

	if item.icon != null:
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_box.add_child(icon)
	else:
		var swatch := ColorRect.new()
		swatch.color = item.color
		swatch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_box.add_child(swatch)

	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_box)
	name_box.add_child(UiKit.label(item.display_name, 20))
	if owned_count >= 0:
		var count_label := Label.new()
		count_label.text = "x%d" % owned_count
		count_label.add_theme_font_size_override("font_size", 16)
		count_label.add_theme_color_override("font_color", UiKit.LOCKED)
		name_box.add_child(count_label)

	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 6)
	price_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(price_row)

	var coin := Control.new()
	coin.custom_minimum_size = Vector2(COIN_SIZE, COIN_SIZE)
	coin.draw.connect(_draw_coin.bind(coin))
	price_row.add_child(coin)

	var price_label := Label.new()
	price_label.text = str(price)
	UiKit.tag_text(price_label)
	price_label.custom_minimum_size.x = 48.0
	price_row.add_child(price_label)

	var action := UiKit.button(action_label, 18)
	action.custom_minimum_size = Vector2(96, 36)
	action.disabled = not enabled
	action.pressed.connect(func() -> void: action_pressed.emit(item))
	row.add_child(action)

	tooltip_text = item.tooltip()


func _draw_coin(coin: Control) -> void:
	var center := Vector2(COIN_SIZE, COIN_SIZE) / 2.0
	coin.draw_circle(center, COIN_SIZE / 2.0, COIN_RIM_COLOR)
	coin.draw_circle(center, COIN_SIZE / 2.0 - 2.0, COIN_COLOR)
