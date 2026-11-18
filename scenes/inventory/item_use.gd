class_name ItemUse
extends RefCounted
## What the interact button does with the SELECTED hotbar item, by category:
##   CONSUMABLE  use one (its effect applies)
##   CLOTHES     wear it (a shortcut for dragging it to the equipment slot)
##   PLACEABLE   place it on the grid cell under the mouse
##   TOOL/UNTAGGED  nothing (a tool acts on the ATTACK button, see PlayerCombat)
## The movers call interact_with_active() when the click isn't going to an NPC
## (an NPC in range takes the interact click for dialogue first).

## How far (px, from the player to the cell centre) you can place things: about
## four cells, and a Top-Down cell is half as wide as an Isometric one.
const PLACE_REACH := 260.0
const PLACE_REACH_TOPDOWN := 130.0
## A placed object can't go this close to an NPC (about one cell).
const NPC_CLEARANCE := 34.0
const NPC_CLEARANCE_TOPDOWN := 20.0


static func interact_with_active(player: Node2D) -> bool:
	var item := Inventory.active_item()
	if item == null:
		return false
	match item.category:
		Item.Category.CONSUMABLE, Item.Category.CLOTHES:
			return Inventory.use_slot(Inventory.active_slot)
		Item.Category.PLACEABLE:
			var world := player.get_parent()
			if not world.has_method("grid_cell_at"):
				return false
			return place_active(player, world.grid_cell_at(player.get_global_mouse_position()))
	return false


## Can the selected placeable go on `cell` right now? It must be room floor, free
## of other placed objects and of NPCs, within reach, and not overlap the player.
static func can_place(player: Node2D, cell: Vector2i) -> bool:
	var world := player.get_parent()
	if not world.has_method("grid_cell_is_floor") or not world.grid_cell_is_floor(cell):
		return false
	if PlacedObject.at_cell(player.get_tree(), cell) != null:
		return false
	var center: Vector2 = world.grid_cell_center(cell)
	var isometric: bool = world.grid_is_isometric()
	if player.global_position.distance_to(center) > (PLACE_REACH if isometric else PLACE_REACH_TOPDOWN):
		return false
	var clearance := NPC_CLEARANCE if isometric else NPC_CLEARANCE_TOPDOWN
	for node in player.get_tree().get_nodes_in_group("npcs"):
		var npc := node as NPC
		if npc != null and npc.grid_cell == cell:  # standing on it, or just about to
			return false
		if (node as Node2D).global_position.distance_to(center) < clearance:
			return false
	return not _player_overlaps(player, world.grid_cell_polygon(cell))


## Places one of the selected placeable at `cell`. Returns whether it was placed.
static func place_active(player: Node2D, cell: Vector2i) -> bool:
	var item := Inventory.active_item()
	if item == null or item.category != Item.Category.PLACEABLE or not can_place(player, cell):
		return false
	PlacedObject.spawn(player.get_parent(), item, cell)
	Inventory.remove_at(Inventory.active_slot, 1)
	return true


## Would something placed on `cell_polygon` (global coords) trap the player,
## i.e. overlap the player's collision box?
static func _player_overlaps(player: Node2D, cell_polygon: PackedVector2Array) -> bool:
	var shape_node := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not shape_node.shape is RectangleShape2D:
		return false
	var half: Vector2 = (shape_node.shape as RectangleShape2D).size / 2.0
	var center := shape_node.global_position
	var box := PackedVector2Array([
		center + Vector2(-half.x, -half.y), center + Vector2(half.x, -half.y),
		center + Vector2(half.x, half.y), center + Vector2(-half.x, half.y),
	])
	return not Geometry2D.intersect_polygons(box, cell_polygon).is_empty()
