class_name CraftDb
extends RefCounted
## Registry of every CraftRecipe -- mirrors ItemDb/CardDb: an explicit preload
## list on purpose, since a runtime DirAccess scan of the recipes folder
## doesn't see .tres files in an exported build. Also owns the actual
## shaped-match logic (CraftingScreen just reads find_match()'s result),
## same split as e.g. RoomLayout owning grid math for its own callers.

const ALL: Array[CraftRecipe] = [
	preload("res://scenes/crafting/recipes/stone_block.tres"),
	preload("res://scenes/crafting/recipes/wood_block.tres"),
	preload("res://scenes/crafting/recipes/wooden_pickaxe.tres"),
]


static func get_recipe(id: StringName) -> CraftRecipe:
	for recipe in ALL:
		if recipe.id == id:
			return recipe
	return null


## Finds a recipe matching `grid` (row-major Array[StringName] ids, length
## grid_size*grid_size, &"" = an empty cell), checked at every valid
## translation offset. Returns {"recipe": CraftRecipe, "offset": Vector2i} for
## the first match, or {} if nothing matches. Exact otherwise-empty match
## (Minecraft's own crafting-table rule): every grid cell OUTSIDE the matched
## recipe's bounding box must also be empty, not just "the ingredients are
## somewhere in there" -- so an extra stray item anywhere else blocks it.
static func find_match(grid: Array[StringName], grid_size: int) -> Dictionary:
	for recipe: CraftRecipe in ALL:
		if recipe.rows > grid_size or recipe.columns > grid_size:
			continue
		for oy in (grid_size - recipe.rows + 1):
			for ox in (grid_size - recipe.columns + 1):
				if _matches_at(recipe, grid, grid_size, ox, oy):
					return {"recipe": recipe, "offset": Vector2i(ox, oy)}
	return {}


static func _matches_at(recipe: CraftRecipe, grid: Array[StringName], grid_size: int, ox: int, oy: int) -> bool:
	for gy in grid_size:
		for gx in grid_size:
			var in_pattern := gx >= ox and gx < ox + recipe.columns and gy >= oy and gy < oy + recipe.rows
			var grid_id: StringName = grid[gy * grid_size + gx]
			if in_pattern:
				if grid_id != recipe.cell_id(gy - oy, gx - ox):
					return false
			elif grid_id != &"":
				return false
	return true
