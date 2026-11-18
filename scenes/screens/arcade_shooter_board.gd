class_name ArcadeShooterBoard
extends Control
## The board of colored tiles for ArcadeShooter (minigame_id "shooter") --
## a cube in Isometric, a beveled block in Top-Down (GridSkin.draw_block),
## same convention as every world's own placed blocks.
##
## Only ~half the cells carry a tile (the rest are empty background, like
## the picture reference's sky around the actual pixel art) -- see
## _generate(). A cell blocks a row/column scan for anything ELSE behind
## it, but only while it's still standing: pop_row()/pop_col() only ever
## touch the OUTERMOST standing tile from the side they're entered from
## (empty cells are see-through, a differently-colored standing tile is
## not) -- there's no "clear the whole layer at once", or there's no game.

## grid[i]: -1 = no tile standing there (never had one, or already popped),
## >= 0 = a standing tile, index into `colors`. Row-major (i = row*cols+col).
var cols: int
var rows: int
var cell_size: float
var isometric: bool
var colors: Array[Color] = []
var grid: Array[int] = []
var origin: Vector2

## The color placed at each _generate() step, in placement order -- a
## caller builds its shooter queue from this (see TODOs.txt's Phase 3 note):
## playing shooters back in exactly this order, using whichever side/axis
## each one happens to need, is ALWAYS a valid full-clear sequence, however
## the row/column scans that placed them were interleaved.
var construction_order: Array[int] = []

## While true, draws a second, GRAYSCALE slab of blocks peeking out from
## beneath this board's own tiles -- sells "there's a whole second board
## stacked right under this one" for level 2's double-stack top phase (see
## ArcadeShooter's class doc comment). `stack_beneath_grid`/
## `stack_beneath_colors` are the REAL bottom board's own grid/palette
## (ArcadeShooter pre-generates it the moment the top phase starts, purely
## for this preview, then reuses that exact same layout as the real bottom
## board once it takes over -- see ArcadeShooter._generate_pending_bottom()
## -- so what's glimpsed here is what you actually fight next, not a fake).
## Desaturating rather than hiding it entirely still leaves color BOUNDARIES
## and brightness differences readable, just not which color is which --
## enough to sell "a real board is under there" without giving away the
## layout early. The caller flips this back off once the real bottom board
## takes over.
var show_stack_beneath := false
var stack_beneath_grid: Array[int] = []
var stack_beneath_colors: Array[Color] = []

## How far below this board's own origin the placeholder slab sits, and how
## short its blocks are -- both in fractions of a cell, tuned so it reads as
## "peeking out from underneath" rather than "a second full board" stacked
## with visible daylight between the two.
const STACK_BENEATH_OFFSET_RATIO := 0.55
const STACK_BENEATH_HEIGHT := 0.35
const STACK_BENEATH_ALPHA := 0.6

## Standard luma weights -- desaturates `color` to a flat gray of the same
## perceived brightness (so e.g. yellow still reads lighter than purple)
## while dropping hue entirely, at STACK_BENEATH_ALPHA.
static func _grayscale(color: Color) -> Color:
	var l := color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	return Color(l, l, l, STACK_BENEATH_ALPHA)

## How many random (axis, layer, side) picks _generate() tries per tile
## before giving up -- generous margin even at a dense ~70% fill ratio,
## where most of a layer's slots are already taken near the end.
const GEN_ATTEMPTS_PER_TILE := 800


## `forced_grid`/`forced_order`, when given, replace _generate() -- lets a
## test build an exact, known board instead of a random (if guaranteed-
## solvable) one.
func setup(p_cols: int, p_rows: int, p_cell_size: float, p_isometric: bool, p_colors: Array[Color],
		tile_count: int, forced_grid: Array[int] = [], forced_order: Array[int] = []) -> void:
	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	isometric = p_isometric
	colors = p_colors
	origin = GridSkin.origin_offset(rows, cell_size, isometric)
	custom_minimum_size = GridSkin.board_size(cols, rows, cell_size, isometric)
	if forced_grid.size() == cols * rows:
		grid = forced_grid.duplicate()
		construction_order = forced_order.duplicate()
	else:
		_generate(tile_count)
	queue_redraw()


## Builds the board by filling it the same way it will be EMPTIED, just in
## reverse: each step picks a random row/column + side and places a new
## tile at the first still-open cell scanning inward from that side
## (skipping past cells already placed, same as a real pop skips past
## cells already popped). Because whatever blocks a cell's own scan line
## was necessarily placed at an EARLIER step, replaying colors in placement
## order -- popping each from the side that placed it -- always finds its
## target still reachable. See TODOs.txt for the fuller argument.
func _generate(tile_count: int) -> void:
	grid.resize(cols * rows)
	grid.fill(-1)
	construction_order.clear()
	var guard := 0
	while construction_order.size() < tile_count and guard < tile_count * GEN_ATTEMPTS_PER_TILE:
		guard += 1
		var axis := "row" if randi() % 2 == 0 else "col"
		var target: int
		if axis == "row":
			var row := randi() % rows
			target = _first_open(row, true, randi() % 2 == 1)
		else:
			var col := randi() % cols
			target = _first_open(col, false, randi() % 2 == 1)
		if target != -1:
			var color := randi() % colors.size()
			grid[target] = color
			construction_order.append(color)


## The first (scanning from `from_end`) still-empty (-1) cell of `layer` --
## a row if `is_row`, a column otherwise -- or -1 if that layer has no open
## cell left at all.
func _first_open(layer: int, is_row: bool, from_end: bool) -> int:
	var length := cols if is_row else rows
	var order := range(length - 1, -1, -1) if from_end else range(length)
	for k: int in order:
		var i: int = layer * cols + k if is_row else k * cols + layer
		if grid[i] == -1:
			return i
	return -1


## Pops the outermost STANDING tile of `color` in `row`, scanning inward
## from the right if `from_right` else from the left -- empty cells are
## see-through, a differently-colored standing tile blocks anything behind
## it this pass. Returns true if a tile popped.
func pop_row(row: int, color: int, from_right: bool = false) -> bool:
	var order := range(cols - 1, -1, -1) if from_right else range(cols)
	for col: int in order:
		var i := row * cols + col
		if grid[i] == -1:
			continue
		if grid[i] == color:
			grid[i] = -1
			queue_redraw()
			return true
		return false
	return false


## Same as pop_row(), scanning `col` from the bottom if `from_bottom` else
## from the top.
func pop_col(col: int, color: int, from_bottom: bool = false) -> bool:
	var order := range(rows - 1, -1, -1) if from_bottom else range(rows)
	for row: int in order:
		var i := row * cols + col
		if grid[i] == -1:
			continue
		if grid[i] == color:
			grid[i] = -1
			queue_redraw()
			return true
		return false
	return false


## Non-mutating counterpart to pop_row()/pop_col() -- the column/row a pop
## with these exact args WOULD hit, or -1 if none (a caller that wants to
## aim a projectile visual at the real target calls this BEFORE popping,
## since popping itself only reports success/failure, not where).
func outermost_in_row(row: int, color: int, from_right: bool = false) -> int:
	var order := range(cols - 1, -1, -1) if from_right else range(cols)
	for col: int in order:
		var i := row * cols + col
		if grid[i] == -1:
			continue
		return col if grid[i] == color else -1
	return -1


func outermost_in_col(col: int, color: int, from_bottom: bool = false) -> int:
	var order := range(rows - 1, -1, -1) if from_bottom else range(rows)
	for row: int in order:
		var i := row * cols + col
		if grid[i] == -1:
			continue
		return row if grid[i] == color else -1
	return -1


func remaining() -> int:
	var n := 0
	for v in grid:
		if v >= 0:
			n += 1
	return n


## A travel marker's position for one ArcadeTrack step, in this board's own
## local space -- kept OFF the board's own cells, like a walkway running
## along the outside of a room's wall, not through the furniture: extrapolates
## GridSkin.cell_center() a fraction of a cell past whichever edge the step
## sits on (its affine formula handles the out-of-range input fine, see
## GridSkin's own doc comment).
## In cells past the board's own edge -- 1.0 would put the marker exactly
## where an extra empty tile's centre would be; well past that keeps a
## clearly empty gap between the track and the tiles at all times.
const TRACK_MARGIN := 2.5

func edge_point(step: Dictionary) -> Vector2:
	if step["axis"] == "row":
		var col: float = (cols - 1 + TRACK_MARGIN) if step["side"] == "right" else -TRACK_MARGIN
		return origin + GridSkin.cell_center(col, step["index"], cell_size, isometric)
	var row: float = (rows - 1 + TRACK_MARGIN) if step["side"] == "bottom" else -TRACK_MARGIN
	return origin + GridSkin.cell_center(step["index"], row, cell_size, isometric)


func _draw() -> void:
	if show_stack_beneath:
		draw_set_transform(origin + Vector2(0, cell_size * STACK_BENEATH_OFFSET_RATIO))
		for row in rows:
			for col in cols:
				var i := row * cols + col
				if i < stack_beneath_grid.size() and stack_beneath_grid[i] >= 0:
					var c := _grayscale(stack_beneath_colors[stack_beneath_grid[i]])
					GridSkin.draw_block(self, col, row, cell_size, isometric, c, STACK_BENEATH_HEIGHT)

	draw_set_transform(origin)
	for row in rows:
		for col in cols:
			var i := row * cols + col
			if grid[i] >= 0:
				GridSkin.draw_block(self, col, row, cell_size, isometric, colors[grid[i]])
