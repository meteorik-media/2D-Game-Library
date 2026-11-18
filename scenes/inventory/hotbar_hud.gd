class_name HotbarHud
extends CanvasLayer
## The in-world hotbar: the inventory's first HOTBAR_SLOTS slots (the top two
## rows of the Inventario grid) shown as one row along the bottom of the
## screen, each labeled with its key; the last one pressed is the active slot
## (thick white border). Pressing hotbar_1..hotbar_12 (the number
## row: 1 2 3 4 5 6 7 8 9 0 then the next two keys -- ' and ¿ on a Latin
## American layout, - and = on US; bound by physical position, see
## project.godot) selects that slot; clicking a slot selects it too. What the
## selected item does is up to its category (see Item): consumables/placeables
## on interact, tools on attack. drop_item (Q) throws it.
##
## Lives in WorldChrome, so it freezes (and ignores keys) while the pause menu
## is open. Its slots are click-to-select only (see InventorySlot.select_only):
## the click is swallowed instead of also attacking.

const BOTTOM_MARGIN := 64.0


func _ready() -> void:
	layer = 1
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -BOTTOM_MARGIN
	add_child(row)
	for i in Inventory.HOTBAR_SLOTS:
		row.add_child(InventorySlot.new(i, true, true))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("drop_item"):
		# Q drops one of the active slot's item; Ctrl+Q the whole stack.
		ItemDrops.drop_from_slot(Inventory.active_slot, Input.is_key_pressed(KEY_CTRL))
		get_viewport().set_input_as_handled()
		return
	for i in Inventory.HOTBAR_SLOTS:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			Inventory.set_active(i)  # only SELECTS the slot (white border); using it is what interact/attack do
			get_viewport().set_input_as_handled()
			return
