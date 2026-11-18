class_name Item
extends Resource
## Definition of one kind of item (not an instance of it -- the Inventory
## holds item + count per slot). Author new ones as .tres files in
## scenes/inventory/items/ and register them in ItemDb.
##
## display_name/description are Spanish source strings (the project default,
## see scenes/screens/loc.gd) and go through Loc.t() when shown.
##
## Every item has one CATEGORY, which decides what the game does with it AND
## its stack size (see max_stack() below -- no more per-item overrides, one
## debugging-nightmare knob per .tres was the whole reason this went
## per-category):
##   TOOL            weapons/tools. While it's the selected hotbar item, the
##                   attack button hits for extra damage (`damage_bonus`)
##                   and/or breaks placed objects (`can_break`). Never stacks
##                   (wielded one at a time).
##   CONSUMABLE      potions/food. Interact (right click by default) with it
##                   selected uses ONE and applies its effect (`heal_amount`).
##   CONSUMABLE_RARE key items and other rare "consumable-shaped" items that
##                   should NOT actually be usable via interact (unlike
##                   CONSUMABLE, ItemUse/Inventory.use_slot() never match this
##                   -- it does nothing until something else consumes it) and
##                   shouldn't stack the way ordinary potions do.
##   CLOTHES         clothing, armor, rings, accessories. Worn in the equipment
##                   slots beside the character (`equip_slot`), each adding
##                   `defense`. Never stacks (worn one at a time).
##   PLACEABLE       furniture/blocks/fixtures. Interact places it on the grid
##                   cell under the mouse (see ItemUse / PlacedObject); a tool
##                   with `can_break` takes it back. Stacks in the BAG same as
##                   any other item -- max_stack only caps how many sit
##                   unplaced in one inventory slot, not how many can exist
##                   placed in the world, so a fixture like Workbench stacking
##                   before you place it is harmless.
##   MATERIAL        raw crafting materials (wood, stone, ...). Does nothing on
##                   interact, place or equip; stacks generously.
##   UNTAGGED        the basic status: it just exists. Does nothing on
##                   interact, place or equip. Nothing currently uses this --
##                   kept as the safe fallback for a freshly-authored Item
##                   that hasn't been given a real category yet.
##
## New values are appended at the end (CONSUMABLE_RARE/MATERIAL after
## PLACEABLE), never inserted in the middle -- every .tres stores `category`
## as a raw int, so reordering would silently reassign every existing item to
## the wrong category.
enum Category { UNTAGGED, TOOL, CONSUMABLE, CLOTHES, PLACEABLE, CONSUMABLE_RARE, MATERIAL }

## Where a piece of clothing is worn (matching the equipment slots, see
## Inventory.EQUIPMENT_SLOTS). Rings fit either ring slot.
enum EquipSlot { NONE, HEAD, CHEST, LEGS, FEET, NECK, RING, TRINKET }

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var category: Category = Category.UNTAGGED
## Placeholder look until real art exists: a colored square with the name's
## first letter. Set `icon` to use a texture instead.
@export var color := Color.WHITE
@export var icon: Texture2D

@export_group("Tool")
## Added to the base attack damage while this is the selected hotbar item.
@export var damage_bonus := 0
## Lets the attack button break placed objects (they come back as a pickup).
@export var can_break := false

@export_group("Consumable")
@export var heal_amount := 0

@export_group("Clothes")
@export var equip_slot: EquipSlot = EquipSlot.NONE
## Damage taken is reduced by the total defense of everything worn (never below 1).
@export var defense := 0

@export_group("Placeable")
## A can_break tool's Attack-arc break skips this placed object entirely --
## for arcade machines and anything else that should never come back as a
## pickup by being hit.
@export var unbreakable := false
## Non-empty -- a MinigameLauncher.MINIGAMES key -- makes this PLACEABLE
## interactable: Interact near it opens that minigame (see PlacedObject).
## Empty (the default) is ordinary furniture/blocks, no interact hook.
@export var minigame_id: StringName = &""
## True makes this PLACEABLE interactable like minigame_id, but Interact opens
## CraftingScreen instead (see PlacedObject, ShopFixtures) -- the Workbench
## fixture. Nothing needs both this and minigame_id at once.
@export var opens_crafting := false
## True makes this PLACEABLE interactable like minigame_id/opens_crafting, but
## Interact opens SleepConfirmScreen instead (see PlacedObject) -- the bed.
## Nothing needs this alongside minigame_id/opens_crafting.
@export var sleeps := false
## True makes this PLACEABLE interactable like the others above, but Interact
## opens AchievementsScreen instead (see PlacedObject) -- the south room's
## achievements pedestal. Nothing needs this alongside minigame_id/
## opens_crafting/sleeps.
@export var opens_achievements := false
## True makes this PLACEABLE interactable like the others above, but Interact
## opens MinimapScreen instead (see PlacedObject) -- the south room's minimap
## pedestal. Nothing needs this alongside minigame_id/opens_crafting/sleeps/
## opens_achievements.
@export var opens_minimap := false
## True makes this PLACEABLE interactable like the others above, but Interact
## sits the player on it (see SeatedState) -- the south room's chair.
@export var sittable := false
## How many grid cells this fixture spans: x = across (room "a" axis), y = up
## (room "b" axis) -- see PlacedObject.cells_for(). (1, 1), the default, is an
## ordinary single-cell placeable. Only a fixture SPAWNER that resolves the
## extra cells itself (PlacedObject.spawn()'s `extra_cells` param, via
## cells_for()) actually honors this -- ItemUse's own player-driven placement
## (picking a PLACEABLE off the hotbar, Interact under the cursor) still only
## ever occupies the one cell under the mouse, same as before.
@export var size := Vector2i(1, 1)

@export_group("Shop")
## What a vendor charges for one of these (Gold). 0 = not sold at a shop.
## The sell price back to a vendor is half this, rounded down (min 1 once
## price > 0) -- see ShopScreen.
@export var price := 0


## How many fit in one inventory/hotbar slot -- per CATEGORY, not per item
## (used to be an @export field on every .tres; a debugging nightmare once
## there were 20+ of them to keep straight -- see TODOs.txt). Caps how many
## sit unplaced in a slot, nothing else: a PLACEABLE fixture like Workbench
## stacking here is harmless, since placing one still spawns its own
## standalone PlacedObject (see ItemUse.place_active()).
static func default_max_stack(c: Category) -> int:
	match c:
		Category.CONSUMABLE:
			return 25
		Category.PLACEABLE, Category.MATERIAL:
			return 99
	return 1  # TOOL, CLOTHES, CONSUMABLE_RARE, UNTAGGED -- never stacks


## True if placing this makes an Interact-able fixture (gets a ProximityArea,
## see PlacedObject) -- any of the interaction flags above.
func is_interactable() -> bool:
	return minigame_id != &"" or opens_crafting or sleeps or opens_achievements or opens_minimap or sittable


func max_stack() -> int:
	return default_max_stack(category)


## Spanish source labels (routed through Loc.t() when shown).
static func category_label(c: Category) -> String:
	match c:
		Category.TOOL:
			return "Herramienta"
		Category.CONSUMABLE, Category.CONSUMABLE_RARE:
			return "Consumible"
		Category.CLOTHES:
			return "Ropa"
		Category.PLACEABLE:
			return "Colocable"
		Category.MATERIAL:
			return "Material"
	return "Sin categoría"


static func equip_slot_label(s: EquipSlot) -> String:
	match s:
		EquipSlot.HEAD:
			return "Cabeza"
		EquipSlot.CHEST:
			return "Torso"
		EquipSlot.LEGS:
			return "Piernas"
		EquipSlot.FEET:
			return "Pies"
		EquipSlot.NECK:
			return "Cuello"
		EquipSlot.RING:
			return "Anillo"
		EquipSlot.TRINKET:
			return "Accesorio"
	return ""


## The tooltip: name + category, this STACK's origin (Inventory.tag_label(),
## if `origin_tag` is non-empty -- a per-stack fact Item itself has no other
## way to know, since one Item resource is shared by every stack of that
## type; "" -- the default, and Item.tooltip() with no args -- skips the
## line entirely, same as InventorySlot's corner badge), description, then
## this item's numbers.
func tooltip(origin_tag: StringName = &"") -> String:
	var lines: Array[String] = ["%s  [%s]" % [Loc.t(display_name), Loc.t(category_label(category))]]
	if origin_tag != &"":
		lines.append("%s: %s" % [Loc.t("Origen"), Loc.t(Inventory.tag_label(origin_tag))])
	lines.append(Loc.t(description))
	match category:
		Category.TOOL:
			if damage_bonus > 0:
				lines.append("%s +%d" % [Loc.t("Daño"), damage_bonus])
			if can_break:
				lines.append(Loc.t("Rompe objetos colocados"))
		Category.CONSUMABLE:
			if heal_amount > 0:
				lines.append("%s %d" % [Loc.t("Cura"), heal_amount])
		Category.CLOTHES:
			lines.append("%s: %s" % [Loc.t("Se lleva en"), Loc.t(equip_slot_label(equip_slot))])
			if defense > 0:
				lines.append("%s +%d" % [Loc.t("Defensa"), defense])
		Category.PLACEABLE:
			if unbreakable:
				lines.append(Loc.t("Irrompible"))
			if minigame_id != &"":
				lines.append(Loc.t("Interactúa para jugar"))
			if opens_crafting:
				lines.append(Loc.t("Interactúa para craftear"))
			if sleeps:
				lines.append(Loc.t("Interactúa para dormir"))
			if opens_achievements:
				lines.append(Loc.t("Interactúa para ver logros"))
			if opens_minimap:
				lines.append(Loc.t("Interactúa para ver el minimapa"))
			if sittable:
				lines.append(Loc.t("Interactúa para sentarte"))
	return "\n".join(lines)
