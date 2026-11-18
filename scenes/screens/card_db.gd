class_name CardDb
extends RefCounted
## Registry of every Card -- mirrors ItemDb (scenes/inventory/item_db.gd):
## an explicit preload list on purpose, since a runtime DirAccess scan of
## the cards folder doesn't see .tres files in an exported build.

const ALL: Array[Card] = [
	preload("res://scenes/screens/cards/recruit.tres"),
	preload("res://scenes/screens/cards/archer.tres"),
	preload("res://scenes/screens/cards/squire.tres"),
	preload("res://scenes/screens/cards/shieldbearer.tres"),
	preload("res://scenes/screens/cards/knight.tres"),
	preload("res://scenes/screens/cards/champion.tres"),
	preload("res://scenes/screens/cards/ballistera.tres"),
	preload("res://scenes/screens/cards/medico.tres"),
]


static func get_card(id: StringName) -> Card:
	for card in ALL:
		if card.id == id:
			return card
	return null
