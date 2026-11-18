class_name ItemDb
extends RefCounted
## Registry of every Item. An explicit preload list on purpose: a runtime
## DirAccess scan of the items folder doesn't see .tres files in an exported
## build (they're remapped), so new items must be added here.

const ALL: Array[Item] = [
	preload("res://scenes/inventory/items/health_potion.tres"),
	preload("res://scenes/inventory/items/apple.tres"),
	preload("res://scenes/inventory/items/rusty_key.tres"),
	preload("res://scenes/inventory/items/stone.tres"),
	preload("res://scenes/inventory/items/wood.tres"),
	preload("res://scenes/inventory/items/wooden_sword.tres"),
	preload("res://scenes/inventory/items/wooden_pickaxe.tres"),
	preload("res://scenes/inventory/items/wood_block.tres"),
	preload("res://scenes/inventory/items/stone_block.tres"),
	preload("res://scenes/inventory/items/wooden_table.tres"),
	preload("res://scenes/inventory/items/leather_cap.tres"),
	preload("res://scenes/inventory/items/cloth_tunic.tres"),
	preload("res://scenes/inventory/items/leather_boots.tres"),
	preload("res://scenes/inventory/items/copper_ring.tres"),
	preload("res://scenes/inventory/items/lucky_amulet.tres"),
	preload("res://scenes/inventory/items/arcade_machine_placeholder.tres"),
	preload("res://scenes/inventory/items/arcade_shooter.tres"),
	preload("res://scenes/inventory/items/arcade_match3.tres"),
	preload("res://scenes/inventory/items/arcade_tower_defense.tres"),
	preload("res://scenes/inventory/items/arcade_runner.tres"),
	preload("res://scenes/inventory/items/arcade_card_battler.tres"),
	preload("res://scenes/inventory/items/arcade_clash.tres"),
	preload("res://scenes/inventory/items/workbench.tres"),
	preload("res://scenes/inventory/items/bed.tres"),
	preload("res://scenes/inventory/items/achievements_pedestal.tres"),
	preload("res://scenes/inventory/items/minimap_pedestal.tres"),
	preload("res://scenes/inventory/items/chair.tres"),
]


static func get_item(id: StringName) -> Item:
	for item in ALL:
		if item.id == id:
			return item
	return null
