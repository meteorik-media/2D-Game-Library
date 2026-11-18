class_name CraftRecipe
extends Resource
## One shaped recipe for CraftingScreen's 4x4 grid -- see CraftDb for the
## registry and CraftDb.find_match() for how a recipe is actually matched
## against the grid. Author new ones as .tres files in
## scenes/crafting/recipes/ and register them in CraftDb, same shape as
## ItemDb/CardDb elsewhere in this project.
##
## Ingredients and the output are both just ItemDb ids (StringName), looked
## up at runtime, rather than direct Resource references -- keeps a recipe
## readable the same way Inventory.from_data()/NorthRoomLoot's own tables
## already reference items, and sidesteps needing an ext_resource per
## ingredient in the .tres file.
##
## Matching is translate-only: the pattern can sit anywhere inside the 4x4
## grid, but every cell OUTSIDE its bounding box must be empty and every cell
## INSIDE it must match exactly -- no rotation or mirroring. (TODOs.txt had
## this down as still undecided; picked the simpler rule since nothing here
## needs the fancier one yet.)

@export var id: StringName = &""
@export var output_id: StringName = &""
@export var output_count := 1
## Pattern shape: rows x columns (each must fit inside CraftingScreen.GRID_SIZE).
@export var rows := 1
@export var columns := 1
## Row-major, length rows*columns: an ingredient's ItemDb id per cell, or
## &"" for an empty cell inside the pattern's own bounding box.
@export var pattern: Array[StringName] = []


func output_item() -> Item:
	return ItemDb.get_item(output_id)


func cell_id(row: int, col: int) -> StringName:
	return pattern[row * columns + col]
