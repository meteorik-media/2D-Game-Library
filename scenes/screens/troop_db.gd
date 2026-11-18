class_name TroopDb
extends RefCounted
## Registry of every Troop -- mirrors CardDb (scenes/screens/card_db.gd): an
## explicit preload list on purpose, since a runtime DirAccess scan of the
## troops folder doesn't see .tres files in an exported build.

## The tower entry (kind &"tower") never shows up in a deploy palette --
## ArcadeClashBoard.setup() spawns exactly one per side with this id (see
## TOWER_TROOP_ID) instead of a player ever selecting it.
const TOWER_TROOP_ID := &"torre"

const ALL: Array[Troop] = [
	preload("res://scenes/screens/troops/explorador.tres"),
	preload("res://scenes/screens/troops/espadachin.tres"),
	preload("res://scenes/screens/troops/lancero.tres"),
	preload("res://scenes/screens/troops/gigante.tres"),
	preload("res://scenes/screens/troops/barcaza.tres"),
	preload("res://scenes/screens/troops/anfibio.tres"),
	preload("res://scenes/screens/troops/volador.tres"),
	preload("res://scenes/screens/troops/torreta.tres"),
	preload("res://scenes/screens/troops/escudo.tres"),
	preload("res://scenes/screens/troops/bombardeo.tres"),
	preload("res://scenes/screens/troops/torre.tres"),
]


static func get_troop(id: StringName) -> Troop:
	for troop in ALL:
		if troop.id == id:
			return troop
	return null


## Every deployable/castable entry (kind != &"tower") -- what an actual
## deploy palette should offer, in a fixed, deterministic order (troops,
## then buildings, then artillery spells) rather than ALL's own
## registration order.
static func deployable() -> Array[Troop]:
	var out: Array[Troop] = []
	for troop in ALL:
		if troop.kind == &"troop":
			out.append(troop)
	for troop in ALL:
		if troop.kind == &"building":
			out.append(troop)
	for troop in ALL:
		if troop.kind == &"artillery":
			out.append(troop)
	return out
