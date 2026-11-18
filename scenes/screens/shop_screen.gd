class_name ShopScreen
extends CanvasLayer
## The shop window a VENDOR NPC opens when talked to: a scrollable stock list
## (icon, name, price) with a Comprar/Vender toggle, and a column of
## category-filter tabs that stick out of the panel's left edge -- Minecraft-
## creative-inventory style, just in this project's own GUI look (dark
## bordered squares, no text, the category name as a tooltip). Buying spends
## Gold and adds to Inventory; selling does the reverse at half price
## (rounded down, min 1 once price > 0). Stock is per-vendor: `vendor`'s own
## `vendor_stock` (see NPC) if it set one, else every ItemDb item with a
## price (the old, still-default behavior) -- so a plain VENDOR with nothing
## configured keeps working unchanged, while a vendor with its own curated
## list opens a visibly different shop (also shows `vendor.shop_name` in the
## header instead of the generic "Tienda"). The player can't move while it
## is open. Closes with Close, Interact or Esc (the pause menu doesn't also
## open).
##
## Built fresh every time (static open() spawns it, close_shop() frees it),
## so -- like any freshly-instantiated screen -- it just reads the current
## language once at build time rather than listening for
## OptionsStore.language_changed (see Loc).

const CATEGORY_ALL := -1
const PANEL_WIDTH := 620.0
## A ScrollContainer's own minimum size otherwise just follows its content
## (defeating scrolling entirely) -- giving it this fixed height is what
## actually caps the list and makes it scroll instead of growing the panel.
const LIST_HEIGHT := 300.0
## Tab order left to right in the filter column, top to bottom (after "All").
const TAB_CATEGORIES: Array[Item.Category] = [
	Item.Category.TOOL, Item.Category.CONSUMABLE, Item.Category.CLOTHES, Item.Category.PLACEABLE,
]

enum Mode { BUY, SELL }

var _player: Node
var _vendor: Node
var _stock: Array[Item] = []
var _category_tabs: Array[ShopCategoryTab] = []
var _active_category := CATEGORY_ALL
var _mode := Mode.BUY

var _list_container: VBoxContainer
var _gold_label: Label
var _feedback_label: Label
var _feedback_timer: Timer


## Opens the shop for `vendor` (the NPC) and `player`, inside the vendor's scene.
static func open(vendor: Node, player: Node) -> ShopScreen:
	var existing := vendor.get_tree().get_first_node_in_group("shop_screen")
	if existing != null:
		return existing as ShopScreen
	var screen := ShopScreen.new()
	screen._player = player
	screen._vendor = vendor
	vendor.get_tree().current_scene.add_child(screen)
	if player != null and player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return screen


func _ready() -> void:
	add_to_group("shop_screen")
	layer = 40
	var vendor_stock: Array = (_vendor.vendor_stock if _vendor != null and "vendor_stock" in _vendor else [])
	if not vendor_stock.is_empty():
		_stock.assign(vendor_stock)
	else:
		for it in ItemDb.ALL:
			if it.price > 0:
				_stock.append(it)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow clicks so nothing attacks/interacts behind it
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	# One row: the tab column butts right up against the panel with no gap,
	# so it reads as tabs attached to the panel's edge rather than a
	# separate floating strip.
	var frame := HBoxContainer.new()
	frame.add_theme_constant_override("separation", 0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(frame)

	frame.add_child(_build_category_tabs())
	frame.add_child(_build_panel())

	Gold.changed.connect(_on_state_changed)
	Inventory.changed.connect(_on_state_changed)

	_select_category(CATEGORY_ALL)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_shop()


func close_shop() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	queue_free()


## "All" plus one tab per Item.Category actually present in `_stock` (so an
## empty category just doesn't get a tab). Each non-"All" tab uses the first
## matching stock item's swatch/icon as its own -- there's no separate
## per-category icon set, just placeholder item art, same as everywhere else.
func _build_category_tabs() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var all_tab := ShopCategoryTab.new(CATEGORY_ALL, null, "Todo")
	all_tab.pressed.connect(_select_category)
	column.add_child(all_tab)
	_category_tabs.append(all_tab)

	for category in TAB_CATEGORIES:
		var in_category: Array = _stock.filter(func(it: Item) -> bool: return it.category == category)
		if in_category.is_empty():
			continue
		var tab := ShopCategoryTab.new(category, in_category.front(), Item.category_label(category))
		tab.pressed.connect(_select_category)
		column.add_child(tab)
		_category_tabs.append(tab)

	return column


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)

	body.add_child(_build_header())
	body.add_child(_build_mode_row())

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
	var shop_name: String = (_vendor.shop_name if _vendor != null and "shop_name" in _vendor else "Tienda")
	row.add_child(UiKit.label(shop_name, 32, UiKit.ACCENT))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var coin := Control.new()
	coin.custom_minimum_size = Vector2(20, 20)
	coin.draw.connect(_draw_gold_coin.bind(coin))
	row.add_child(coin)

	_gold_label = Label.new()
	_gold_label.add_theme_font_size_override("font_size", UiKit.TEXT_SIZE)
	UiKit.tag_text(_gold_label)
	row.add_child(_gold_label)
	_refresh_gold_label()

	var close := UiKit.button("Cerrar", 18)
	close.custom_minimum_size = Vector2(100, 36)
	close.pressed.connect(close_shop)
	row.add_child(close)

	return row


func _draw_gold_coin(coin: Control) -> void:
	var size: float = coin.custom_minimum_size.x
	var center := Vector2(size, size) / 2.0
	coin.draw_circle(center, size / 2.0, Color(0.72, 0.5, 0.1))
	coin.draw_circle(center, size / 2.0 - 2.0, Color(1.0, 0.82, 0.25))


func _refresh_gold_label() -> void:
	_gold_label.text = str(Gold.value)


func _build_mode_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var group := ButtonGroup.new()
	var buy_button := UiKit.tab_button("Comprar")
	buy_button.button_group = group
	buy_button.button_pressed = true
	buy_button.pressed.connect(_select_mode.bind(Mode.BUY))
	row.add_child(buy_button)

	var sell_button := UiKit.tab_button("Vender")
	sell_button.button_group = group
	sell_button.pressed.connect(_select_mode.bind(Mode.SELL))
	row.add_child(sell_button)

	return row


func _select_mode(mode: Mode) -> void:
	_mode = mode
	_rebuild_list()


func _select_category(category: int) -> void:
	_active_category = category
	for tab in _category_tabs:
		tab.active = tab.category == category
	_rebuild_list()


func _on_state_changed(_value = null) -> void:
	_refresh_gold_label()
	_rebuild_list()


## Full rebuild rather than per-row refresh -- simplest way to stay correct
## across filter/mode switches and Gold/Inventory changes alike, and this
## list is short enough that it's free.
func _rebuild_list() -> void:
	for child in _list_container.get_children():
		child.queue_free()

	var items: Array = _stock if _active_category == CATEGORY_ALL else _stock.filter(func(it: Item) -> bool: return it.category == _active_category)

	var any_row := false
	for item: Item in items:
		if _mode == Mode.BUY:
			var row := ShopStockRow.new(item, item.price, "Comprar", -1, Gold.can_afford(item.price))
			row.action_pressed.connect(_on_buy_pressed)
			_list_container.add_child(row)
			any_row = true
		else:
			var owned := Inventory.count_of(item)
			if owned <= 0:
				continue
			var row := ShopStockRow.new(item, _sell_price(item), "Vender", owned, true)
			row.action_pressed.connect(_on_sell_pressed)
			_list_container.add_child(row)
			any_row = true

	if not any_row:
		var empty_text := "No hay nada en esta categoría." if _mode == Mode.BUY else "No tienes nada para vender aquí."
		_list_container.add_child(UiKit.body_text(empty_text, 18, UiKit.LOCKED))


func _sell_price(item: Item) -> int:
	return maxi(1, item.price / 2)


func _on_buy_pressed(item: Item) -> void:
	if not Gold.can_afford(item.price):
		_show_feedback(Loc.t("No tienes suficiente oro."))
		return
	if Inventory.add(item, 1) > 0:
		_show_feedback(Loc.t("Inventario lleno."))
		return
	Gold.spend(item.price)
	_show_feedback(Loc.t("Compraste %s.") % Loc.t(item.display_name))
	Achievements.report(&"first_purchase")


func _on_sell_pressed(item: Item) -> void:
	var slot := _find_slot_with(item)
	if slot == -1:
		return
	Inventory.remove_at(slot, 1)
	Gold.add(_sell_price(item))
	_show_feedback(Loc.t("Vendiste %s.") % Loc.t(item.display_name))


func _find_slot_with(item: Item) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item:
			return i
	return -1


func _show_feedback(text: String) -> void:
	_feedback_label.text = text
	_feedback_timer.start()


func _clear_feedback() -> void:
	_feedback_label.text = ""
