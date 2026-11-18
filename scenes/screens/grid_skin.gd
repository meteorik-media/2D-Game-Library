class_name GridSkin
extends RefCounted
## Draws a minigame board's cells as diamonds in Isometric or squares in
## Top-Down -- the same visual convention PlacedObject already uses for
## placed blocks (see its _draw()), generalized so every minigame board
## reuses one look instead of each hardcoding its own. `col`/`row` are the
## BOARD's own grid (0,0 at its corner), not world cells; `cell_size` is the
## on-screen footprint of one cell (its width, square or diamond alike).
##
## The isometric diamond is a 2:1 width:height ratio, matching the hub's own
## iso tiles (64x32, see assets/tiles/iso_tileset.tres) -- so a board reads
## as "the same kind of isometric" as the room it's launched from, not just
## generically isometric-shaped.

## Local-space centre of cell (col, row), before either shape is built around
## it. col/row take floats, not just ints -- both formulas below are affine,
## so a caller can plug in a fractional/out-of-range position (e.g. col =
## -0.75) to get a sensible extrapolated point just outside the board, along
## the same axes -- see ArcadeShooterBoard.edge_point(), which needs exactly
## that to keep a travel marker off the board's own tiles.
static func cell_center(col: float, row: float, cell_size: float, isometric: bool) -> Vector2:
	if isometric:
		return Vector2((col - row) * cell_size / 2.0, (col + row) * cell_size / 4.0)
	return (Vector2(col, row) + Vector2(0.5, 0.5)) * cell_size


## The outline of cell (col, row): a diamond (Isometric) or a square
## (Top-Down). col/row are floats for the same reason cell_center()'s are
## -- a fractional position mid-animation (see ArcadeMatch3Board's
## _offset) still needs a sensible polygon to draw.
static func cell_polygon(col: float, row: float, cell_size: float, isometric: bool) -> PackedVector2Array:
	var center := cell_center(col, row, cell_size, isometric)
	if isometric:
		var half_w := cell_size / 2.0
		var half_h := cell_size / 4.0
		return PackedVector2Array([
			center + Vector2(0, -half_h), center + Vector2(half_w, 0),
			center + Vector2(0, half_h), center + Vector2(-half_w, 0),
		])
	var half := cell_size / 2.0
	return PackedVector2Array([
		center + Vector2(-half, -half), center + Vector2(half, -half),
		center + Vector2(half, half), center + Vector2(-half, half),
	])


## Fills + outlines one cell -- the same flat-color-plus-darker-edge
## placeholder treatment used everywhere else in this project (PlacedObject,
## TopdownFloor, ItemPickup, ...).
static func draw_cell(canvas: CanvasItem, col: float, row: float, cell_size: float, isometric: bool, color: Color) -> void:
	var poly := cell_polygon(col, row, cell_size, isometric)
	canvas.draw_colored_polygon(poly, color)
	var outline := poly.duplicate()
	outline.append(poly[0])
	canvas.draw_polyline(outline, color.darkened(0.5), 2.0)


## Pseudo-3D as a fraction of cell_size -- how tall an Isometric cube stands,
## and how deep Top-Down's "base" lip reads -- so a board's blocks read as
## roughly as chunky in either world.
const DEPTH_RATIO := 0.4


## Same cell as draw_cell(), but with actual depth instead of a flat fill --
## a one-cell-tall cube in Isometric (same look as PlacedObject's own
## placed-block cubes: a lit top face, two darker side faces) or, in
## Top-Down, a shorter "base" block peeking out from under a lifted top face
## (a simple two-tone bevel) -- so a minigame board reads as a real 3D board
## sitting on the table, not flat cut-outs, in either world. `height` is in
## cell-heights (1.0 = the standard block every other board uses; >1.0 reads
## as a genuinely taller block, e.g. ArcadeRunnerBoard's tall hazards --
## see block_top_polygon()). Isometric's cube has no real ceiling on
## `height`, but Top-Down's bevel fakes it by shrinking the top face's own
## visible slice (see _draw_bevel()'s `lip`) -- past roughly height 2.0 that
## lip exceeds half the cell and the "taller" block starts rendering as an
## even THINNER sliver instead (found by trying height 3.0 -- keep it under
## ~1.8 if a call site needs both world shapes to still read correctly).
static func draw_block(canvas: CanvasItem, col: float, row: float, cell_size: float, isometric: bool, color: Color, height: float = 1.0) -> void:
	if isometric:
		_draw_cube(canvas, col, row, cell_size, color, height)
	else:
		_draw_bevel(canvas, col, row, cell_size, color, height)


## The outline of a block's actual VISIBLE top face -- same as
## cell_polygon() in Top-Down (there's no lift there), but the diamond
## lifted by DEPTH_RATIO * height in Isometric, matching draw_block()'s
## cube. Use this (not cell_polygon()) for a selection/hover outline so it
## hugs the cube's top -- what the player actually sees and clicks --
## instead of its footprint on the ground, which reads as highlighting the
## wrong cell.
static func block_top_polygon(col: float, row: float, cell_size: float, isometric: bool, height: float = 1.0) -> PackedVector2Array:
	var poly := cell_polygon(col, row, cell_size, isometric)
	if not isometric:
		return poly
	var lift := Vector2(0, -cell_size * DEPTH_RATIO * height)
	var top := PackedVector2Array()
	for point in poly:
		top.append(point + lift)
	return top


static func _draw_bevel(canvas: CanvasItem, col: float, row: float, cell_size: float, color: Color, height: float = 1.0) -> void:
	var lip := cell_size * DEPTH_RATIO * 0.6 * height
	var center := cell_center(col, row, cell_size, false)
	var half := cell_size / 2.0
	# The base: the full cell footprint, sitting low -- its bottom sliver
	# stays visible below the top face, reading as the block's side/depth.
	var base := PackedVector2Array([
		center + Vector2(-half, -half + lip), center + Vector2(half, -half + lip),
		center + Vector2(half, half), center + Vector2(-half, half),
	])
	canvas.draw_colored_polygon(base, color.darkened(0.45))
	# The top face, lifted by `lip` so the base peeks out beneath it.
	var top := PackedVector2Array([
		center + Vector2(-half, -half), center + Vector2(half, -half),
		center + Vector2(half, half - lip), center + Vector2(-half, half - lip),
	])
	canvas.draw_colored_polygon(top, color)
	var outline := top.duplicate()
	outline.append(top[0])
	canvas.draw_polyline(outline, color.darkened(0.5), 2.0)


static func _draw_cube(canvas: CanvasItem, col: float, row: float, cell_size: float, color: Color, height: float = 1.0) -> void:
	var poly := cell_polygon(col, row, cell_size, true)  # north, east, south, west corners
	var top := block_top_polygon(col, row, cell_size, true, height)
	canvas.draw_colored_polygon(PackedVector2Array([poly[3], poly[2], top[2], top[3]]), color.darkened(0.25))  # left face
	canvas.draw_colored_polygon(PackedVector2Array([poly[2], poly[1], top[1], top[2]]), color.darkened(0.45))  # right face
	canvas.draw_colored_polygon(top, color)
	var outline := top.duplicate()
	outline.append(top[0])
	canvas.draw_polyline(outline, color.darkened(0.5), 2.0)


## The bounding size (px) of a `cols` x `rows` board -- lets a caller size
## its own Control before any cell is drawn, and centre col/row (0,0) inside
## it (an Isometric board's top corner sits at the top-center, not the
## top-left, unlike Top-Down's).
static func board_size(cols: int, rows: int, cell_size: float, isometric: bool) -> Vector2:
	if isometric:
		return Vector2((cols + rows) * cell_size / 2.0, (cols + rows) * cell_size / 4.0)
	return Vector2(cols, rows) * cell_size


## Where to draw an Isometric board's (0, 0) corner (Top-Down's is just the
## origin) so the whole board sits centred/on-screen inside board_size().
static func origin_offset(rows: int, cell_size: float, isometric: bool) -> Vector2:
	return Vector2(rows * cell_size / 2.0, 0) if isometric else Vector2.ZERO


## Compass direction ("north"/"south"/"east"/"west") a unit moving by
## `screen_delta` (e.g. cell_center(to) - cell_center(from), NOT a raw
## col/row delta) should face, matching CharacterSprite's own row/flip
## convention. Mirrors isometric_world.gd's _classify_axes(), which
## classifies its TileMapLayer's 4 grid axes into screen-space quadrants the
## exact same way (a diamond grid's axes read as diagonal SCREEN quadrants,
## not the raw grid's own col/row deltas) -- any minigame unit walking a
## GridSkin board can reuse this instead of re-deriving it per board shape.
static func facing_from_delta(screen_delta: Vector2, isometric: bool) -> String:
	if isometric:
		if screen_delta.x < 0 and screen_delta.y < 0:
			return "north"
		if screen_delta.x > 0 and screen_delta.y > 0:
			return "south"
		if screen_delta.x < 0 and screen_delta.y > 0:
			return "west"
		if screen_delta.x > 0 and screen_delta.y < 0:
			return "east"
		return "south"
	if absf(screen_delta.x) >= absf(screen_delta.y):
		return "east" if screen_delta.x > 0 else "west"
	return "south" if screen_delta.y > 0 else "north"
