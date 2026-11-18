extends Node

## The player's inventory: SLOT_COUNT slots, each holding an Item + a count,
## plus the equipment slots (worn clothes) and the selected hotbar slot.
## An autoload so contents survive scene changes (World -> menu -> World).
## The UI (InventoryPanel/InventorySlot/EquipmentSlot, HotbarHud) only ever
## calls the methods below and listens to the signals -- all the
## stacking/swapping/equipping rules live here. Saved by SaveStore.

signal changed
signal active_changed
signal equipment_changed

## Grid shape (InventoryPanel reads these). The Inventario tab has room for 7
## columns; more than that needs a wider pause menu panel.
const COLUMNS := 6
const ROWS := 7
const SLOT_COUNT := COLUMNS * ROWS
## The first HOTBAR_SLOTS slots (the top two rows) are the hotbar.
const HOTBAR_SLOTS := 12

## What each equipment slot accepts, in display order: the left column beside
## the character (armor) then the right column (jewelry/accessories).
const EQUIPMENT_SLOTS: Array[int] = [
	Item.EquipSlot.HEAD, Item.EquipSlot.CHEST, Item.EquipSlot.LEGS, Item.EquipSlot.FEET,
	Item.EquipSlot.NECK, Item.EquipSlot.RING, Item.EquipSlot.RING, Item.EquipSlot.TRINKET,
]
const EQUIPMENT_SLOT_COUNT := 8

## Where a stack came from (get_tag()/add()/place_at()'s trailing `tag` arg):
## "" (the default) means bought/starting/unknown origin. Two stacks of the
## SAME item but DIFFERENT tags never merge -- they're kept as separate
## stacks, same idea as clothes never merging (see move()) -- so origin is
## never silently lost. Purely data here; GiftScreen is what actually reads
## it (a gift's Favor is worth more from some origins than others, see its
## TAG_MULTIPLIERS -- not yet WHICH item or WHO you give it to, that's still
## TODO).
const TAG_CRAFTED := &"crafted"
const TAG_LOOTED := &"looted"
const TAG_MOB_DROP := &"mob_drop"


## Human label for a tag (see the TAG_* consts above) -- GiftScreen shows this
## on a stack's row so "the same item from two origins" (two rows, since
## they never merge) reads as two different things.
static func tag_label(tag: StringName) -> String:
	match tag:
		TAG_CRAFTED:
			return "Crafteado"
		TAG_LOOTED:
			return "Encontrado"
		TAG_MOB_DROP:
			return "Botín de enemigo"
	return "Comprado"


## Corner-badge color for a tag (see the TAG_* consts above) -- InventorySlot
## shows this as a small square on the icon so a special origin reads at a
## glance, not just via tooltip/GiftScreen text. Untagged ("", bought/
## starting) gets no badge at all (see InventorySlot.refresh()) -- a slot
## only ever holds ONE tag (place_at()/add()/move() never let two different
## tags share a slot, see the doc comment above), so there's never actually
## a "several at once" case to pick from; the ordering here (rarest/most
## surprising last, so it reads as "the more you'd notice it, the later it
## sorts") is only for anywhere ranking several tags matters, like
## GiftScreen's own TAG_ORDER.
static func tag_color(tag: StringName) -> Color:
	match tag:
		TAG_CRAFTED:
			return Color(0.85, 0.55, 0.15)  # amber
		TAG_LOOTED:
			return Color(0.35, 0.75, 0.35)  # green
		TAG_MOB_DROP:
			return Color(0.8, 0.2, 0.2)  # crimson
	return Color.WHITE  # unused -- "" never shows a badge

## The selected hotbar slot (0..HOTBAR_SLOTS-1): set by pressing a hotbar key or
## clicking a hotbar slot.
var active_slot := 0

var _items: Array = []   # Item or null, per slot
var _counts: Array = []  # int, per slot
var _tags: Array = []    # StringName, per slot (see the TAG_* consts above)
var _equipped: Array = []  # Item or null, per equipment slot


func _ready() -> void:
	_items.resize(SLOT_COUNT)
	_items.fill(null)
	_counts.resize(SLOT_COUNT)
	_counts.fill(0)
	_tags.resize(SLOT_COUNT)
	_tags.fill(&"")
	_equipped.resize(EQUIPMENT_SLOT_COUNT)
	_equipped.fill(null)


func set_active(slot: int) -> void:
	slot = clampi(slot, 0, HOTBAR_SLOTS - 1)
	if slot != active_slot:
		active_slot = slot
		active_changed.emit()


## The item in the selected hotbar slot, or null.
func active_item() -> Item:
	return _items[active_slot]


func get_item(slot: int) -> Item:
	return _items[slot]


func get_count(slot: int) -> int:
	return _counts[slot]


func is_empty(slot: int) -> bool:
	return _items[slot] == null


## "" (untagged/bought/unknown) unless this stack came from crafting/looting/
## a mob drop -- see the TAG_* consts above.
func get_tag(slot: int) -> StringName:
	return _tags[slot]


## Total held across every slot, regardless of tag.
func count_of(item: Item) -> int:
	var total := 0
	for i in SLOT_COUNT:
		if _items[i] == item:
			total += _counts[i]
	return total


## Adds `count` of `item` (from origin `tag`, see the TAG_* consts above):
## tops up existing SAME-tag stacks first, then fills empty slots. Returns
## how many did NOT fit (0 = all added).
func add(item: Item, count: int = 1, tag: StringName = &"") -> int:
	var left := count
	for i in SLOT_COUNT:
		if left <= 0:
			break
		if _items[i] == item and _tags[i] == tag and _counts[i] < item.max_stack():
			var moved := mini(left, item.max_stack() - _counts[i])
			_counts[i] += moved
			left -= moved
	for i in SLOT_COUNT:
		if left <= 0:
			break
		if _items[i] == null:
			var moved := mini(left, item.max_stack())
			_items[i] = item
			_counts[i] = moved
			_tags[i] = tag
			left -= moved
	if left < count:
		changed.emit()
	return left


## Places up to `count` of `item` (from origin `tag`) into the SPECIFIC `slot`
## (must be empty, or already hold `item` with the SAME tag) -- unlike add(),
## which fills whichever slot it finds first, this lands exactly where
## asked. Used by the cursor-carry screens (CraftingScreen/InventoryPanel),
## which need to put a stack back in the exact slot the player clicked, not
## just "somewhere". Returns how many did NOT fit (0 = all placed), same
## leftover convention as add().
func place_at(slot: int, item: Item, count: int, tag: StringName = &"") -> int:
	if item == null or count <= 0:
		return count
	if _items[slot] != null and (_items[slot] != item or _tags[slot] != tag):
		return count
	if _items[slot] == null:
		_items[slot] = item
		_counts[slot] = 0
		_tags[slot] = tag
	var room: int = item.max_stack() - _counts[slot]
	var placed := mini(count, room)
	_counts[slot] += placed
	if _counts[slot] <= 0:
		_items[slot] = null
		_tags[slot] = &""
	if placed > 0:
		changed.emit()
	return count - placed


## Removes up to `count` from a slot (clearing it, tag included, at 0).
## Returns how many were actually removed.
func remove_at(slot: int, count: int = 1) -> int:
	if _items[slot] == null:
		return 0
	var removed := mini(count, _counts[slot])
	_counts[slot] -= removed
	if _counts[slot] <= 0:
		_items[slot] = null
		_counts[slot] = 0
		_tags[slot] = &""
	changed.emit()
	return removed


## Drag-and-drop rule: into an empty slot = move; onto the same item AND tag =
## merge up to max_stack (the remainder stays where it was); onto a different
## item, OR the same item with a different tag (two origins never merge, see
## the TAG_* consts above), = swap.
func move(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot or _items[from_slot] == null:
		return
	var item: Item = _items[from_slot]
	var tag: StringName = _tags[from_slot]
	if _items[to_slot] == null:
		_items[to_slot] = item
		_counts[to_slot] = _counts[from_slot]
		_tags[to_slot] = tag
		_items[from_slot] = null
		_counts[from_slot] = 0
		_tags[from_slot] = &""
	elif _items[to_slot] == item and _tags[to_slot] == tag:
		var moved := mini(_counts[from_slot], item.max_stack() - _counts[to_slot])
		_counts[to_slot] += moved
		_counts[from_slot] -= moved
		if _counts[from_slot] <= 0:
			_items[from_slot] = null
			_counts[from_slot] = 0
			_tags[from_slot] = &""
	else:
		var other_item: Item = _items[to_slot]
		var other_count: int = _counts[to_slot]
		var other_tag: StringName = _tags[to_slot]
		_items[to_slot] = item
		_counts[to_slot] = _counts[from_slot]
		_tags[to_slot] = tag
		_items[from_slot] = other_item
		_counts[from_slot] = other_count
		_tags[from_slot] = other_tag
	changed.emit()


## Plain-data snapshot for SaveStore: per slot {"id", "count", "tag"} or null.
func to_data() -> Array:
	var out: Array = []
	for i in SLOT_COUNT:
		out.append(null if _items[i] == null else {"id": String(_items[i].id), "count": _counts[i], "tag": String(_tags[i])})
	return out


## Restores a to_data() snapshot; unknown item ids become empty slots. A
## missing "tag" key (an older save) becomes "" -- untagged, same as if it
## had always been bought/unknown-origin.
func from_data(data: Array) -> void:
	_items.fill(null)
	_counts.fill(0)
	_tags.fill(&"")
	for i in mini(data.size(), SLOT_COUNT):
		if not data[i] is Dictionary:
			continue
		var item := ItemDb.get_item(StringName(data[i].get("id", "")))
		if item != null:
			_items[i] = item
			_counts[i] = clampi(int(data[i].get("count", 1)), 1, item.max_stack())
			_tags[i] = StringName(data[i].get("tag", ""))
	changed.emit()


## Empties the bag (not what's worn -- see clear_equipment()).
func clear() -> void:
	_items.fill(null)
	_counts.fill(0)
	_tags.fill(&"")
	changed.emit()


# ---------------- equipment ----------------

func get_equipped(eslot: int) -> Item:
	return _equipped[eslot]


## Can `item` be worn in equipment slot `eslot`?
func can_equip(item: Item, eslot: int) -> bool:
	return item != null and item.category == Item.Category.CLOTHES and EQUIPMENT_SLOTS[eslot] == item.equip_slot


## Wears the clothes in inventory slot `slot`. `eslot` -1 picks the first empty
## matching equipment slot, else the first matching one (replacing what's
## there, which goes back into `slot`). Returns false if it can't be worn.
func equip_from_slot(slot: int, eslot: int = -1) -> bool:
	var item := get_item(slot)
	if item == null or item.category != Item.Category.CLOTHES:
		return false
	var target := eslot
	if target < 0:
		for i in EQUIPMENT_SLOT_COUNT:
			if can_equip(item, i) and _equipped[i] == null:
				target = i
				break
	if target < 0:
		for i in EQUIPMENT_SLOT_COUNT:
			if can_equip(item, i):
				target = i
				break
	if target < 0 or not can_equip(item, target):
		return false

	var previous: Item = _equipped[target]
	if previous != null and _counts[slot] > 1:
		return false  # a replaced piece would have nowhere to go (clothes are 1-stacks anyway)
	_equipped[target] = item
	if previous == null:
		remove_at(slot, 1)  # emits changed
	else:
		_items[slot] = previous
		_counts[slot] = 1
		_tags[slot] = &""  # equipment slots don't track origin -- a worn piece coming back is untagged
		changed.emit()
	equipment_changed.emit()
	return true


## Takes off equipment slot `eslot` into the bag: into inventory slot `to_slot`
## if given (swapping if it holds compatible clothes), else the first free
## room. Returns false if there's nowhere to put it.
func unequip(eslot: int, to_slot: int = -1) -> bool:
	if _equipped[eslot] == null:
		return false
	if to_slot >= 0:
		return swap_equipment_with_slot(eslot, to_slot)
	var item: Item = _equipped[eslot]
	if add(item, 1) > 0:
		return false
	_equipped[eslot] = null
	equipment_changed.emit()
	return true


## Drag-and-drop between an equipment slot and an inventory slot: into an empty
## slot = take off; onto clothes that fit that equipment slot = swap them.
func swap_equipment_with_slot(eslot: int, inv_slot: int) -> bool:
	var worn: Item = _equipped[eslot]
	if worn == null:
		return false
	if _items[inv_slot] == null:
		_items[inv_slot] = worn
		_counts[inv_slot] = 1
		_tags[inv_slot] = &""  # equipment slots don't track origin
		_equipped[eslot] = null
	elif can_equip(_items[inv_slot], eslot) and _counts[inv_slot] == 1:
		_equipped[eslot] = _items[inv_slot]
		_items[inv_slot] = worn
		_tags[inv_slot] = &""
	else:
		return false
	changed.emit()
	equipment_changed.emit()
	return true


## Cursor-carry equip (InventoryPanel): wears `item` in `eslot` if it fits.
## Whatever was worn there before comes back in the result (null if it was
## empty) -- the cursor takes it, a swap, same as clicking a worn slot while
## already holding a matching piece. Rejects (accepted=false) if `item`
## doesn't belong in `eslot`; the caller's cursor keeps its item untouched.
func equip_cursor_item(eslot: int, item: Item) -> Dictionary:
	if not can_equip(item, eslot):
		return {"accepted": false}
	var previous: Item = _equipped[eslot]
	_equipped[eslot] = item
	equipment_changed.emit()
	return {"accepted": true, "previous": previous}


## Cursor-carry take-off (InventoryPanel): clears `eslot` and returns what
## was worn there (null if it was already empty) for the cursor to hold --
## unlike unequip(), this never touches the bag; the caller's cursor IS
## where it goes.
func take_equipped(eslot: int) -> Item:
	var item: Item = _equipped[eslot]
	if item != null:
		_equipped[eslot] = null
		equipment_changed.emit()
	return item


## Total defense of everything worn.
func equipped_defense() -> int:
	var total := 0
	for item: Item in _equipped:
		if item != null:
			total += item.defense
	return total


func equipment_to_data() -> Array:
	var out: Array = []
	for item: Item in _equipped:
		out.append("" if item == null else String(item.id))
	return out


func equipment_from_data(data: Array) -> void:
	_equipped.fill(null)
	for i in mini(data.size(), EQUIPMENT_SLOT_COUNT):
		var item := ItemDb.get_item(StringName(str(data[i])))
		if can_equip(item, i):
			_equipped[i] = item
	equipment_changed.emit()


func clear_equipment() -> void:
	_equipped.fill(null)
	equipment_changed.emit()


# ---------------- using items ----------------

## Right-click / interact use of the item in `slot`, by category: CONSUMABLE
## heals the player and loses one (only if the heal applies: not at full health,
## not with no player in the scene); CLOTHES gets worn. Every other category does
## nothing here (placing needs a target cell -- see ItemUse). Returns whether it was used.
func use_slot(slot: int) -> bool:
	var item := get_item(slot)
	if item == null:
		return false
	match item.category:
		Item.Category.CONSUMABLE:
			if item.heal_amount <= 0:
				return false
			var player := get_tree().get_first_node_in_group("player")
			if player == null or not player.has_method("heal") or not player.heal(item.heal_amount):
				return false
			remove_at(slot, 1)
			return true
		Item.Category.CLOTHES:
			return equip_from_slot(slot)
	return false
