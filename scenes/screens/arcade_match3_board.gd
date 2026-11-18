class_name ArcadeMatch3Board
extends Control
## The board for ArcadeMatch3 (minigame_id "match3") -- a cube in Isometric,
## a beveled block in Top-Down (GridSkin.draw_block), same convention as
## every other minigame board. Unlike ArcadeShooterBoard, every cell always
## holds a tile (no empty background) and the board owns the whole match/
## swap/gravity/refill loop itself -- ArcadeMatch3 just forwards clicks in
## and awaits how many tiles a swap popped.
##
## Falling is real: `grid` always holds the CURRENT logical state (updated
## synchronously, so gameplay logic never has to wait), but each cell that
## moved this cascade also gets a starting entry in `_offset` -- how far
## (in fractional col/row DATA space) it's currently drawn from its own
## resting cell -- which a Tween decays to Vector2.ZERO. Everything still
## renders through this board's own single _draw() call (GridSkin.draw_block
## just gets called with col+offset.x/row+offset.y instead of the bare
## integer cell) -- no per-tile child nodes needed. New tiles fall in from
## ABOVE the board (a negative starting row, like they're queued above row
## 0), same as a swap's two tiles slide sideways into each other's cell.

signal cell_clicked(index: int)

var cols: int
var rows: int
var cell_size: float
var isometric: bool
var colors: Array[Color] = []
## -1 = empty (mid-cascade only -- never left standing after _resolve()),
## >= 0 = a tile, index into `colors`. Row-major (i = row*cols+col).
var grid: Array[int] = []
var origin: Vector2
## The currently selected cell (first click of a swap), or -1 -- purely
## visual (ArcadeMatch3 owns the actual selection logic), drawn as a
## highlighted outline around its actual visible TOP face.
var selected := -1
## Tests set this true to skip every animation (grid still updates
## normally, just instantly) -- a real fall/swap takes real wall-clock
## seconds via Tween, far too slow for a headless test to sit through.
var instant := false

## index -> how far (col, row) THIS CELL is currently drawn from its own
## resting position, decaying to Vector2.ZERO as it animates in.
var _offset: Dictionary = {}

const SWAP_DURATION := 0.18
const FALL_DURATION_PER_UNIT := 0.10
const FALL_DURATION_MIN := 0.12


func setup(p_cols: int, p_rows: int, p_cell_size: float, p_isometric: bool, p_colors: Array[Color]) -> void:
	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	isometric = p_isometric
	colors = p_colors
	origin = GridSkin.origin_offset(rows, cell_size, isometric)
	custom_minimum_size = GridSkin.board_size(cols, rows, cell_size, isometric)
	_offset.clear()
	_generate()
	queue_redraw()


## Fills every cell with a random color, checking its own left-2 and up-2
## neighbours so nothing starts pre-matched (the standard match-3 generation
## trick -- row-major fill means those are the only neighbours that could
## already form a run when this cell is placed).
func _generate() -> void:
	grid.resize(cols * rows)
	for row in rows:
		for col in cols:
			var avoid: Array[int] = []
			if col >= 2 and grid[row * cols + col - 1] == grid[row * cols + col - 2]:
				avoid.append(grid[row * cols + col - 1])
			if row >= 2 and grid[(row - 1) * cols + col] == grid[(row - 2) * cols + col]:
				avoid.append(grid[(row - 1) * cols + col])
			var choices: Array[int] = []
			for c in colors.size():
				if not avoid.has(c):
					choices.append(c)
			grid[row * cols + col] = choices[randi() % choices.size()]


func is_adjacent(a: int, b: int) -> bool:
	var ra := a / cols
	var ca := a % cols
	var rb := b / cols
	var cb := b % cols
	return absi(ra - rb) + absi(ca - cb) == 1


## Swaps `a` and `b` (must be adjacent), animated both ways. If that
## creates no match, slides them back and returns 0. Otherwise resolves
## the full cascade (pop, animated gravity, refill, repeat while new
## matches keep forming) and returns how many tiles popped in total.
func try_swap(a: int, b: int) -> int:
	if not is_adjacent(a, b):
		return 0
	var pos_a := Vector2(a % cols, a / cols)
	var pos_b := Vector2(b % cols, b / cols)
	var tmp := grid[a]
	grid[a] = grid[b]
	grid[b] = tmp
	await _animate({a: pos_b - pos_a, b: pos_a - pos_b}, SWAP_DURATION)

	if _find_matches().is_empty():
		tmp = grid[a]
		grid[a] = grid[b]
		grid[b] = tmp
		await _animate({a: pos_b - pos_a, b: pos_a - pos_b}, SWAP_DURATION)
		return 0

	return await _resolve()


func _resolve() -> int:
	var total := 0
	while true:
		var marked := _find_matches()
		if marked.is_empty():
			break
		total += marked.size()
		for i in marked:
			grid[i] = -1
		await _animate(_apply_gravity())
	queue_redraw()
	return total


## Every cell that's part of a run of 3+ of the same color, horizontal or
## vertical -- as a Dictionary used purely as a set (index -> true).
func _find_matches() -> Dictionary:
	var marked := {}
	for row in rows:
		var run_color := -2
		var run_start := 0
		for col in cols + 1:
			var color := (grid[row * cols + col] if col < cols else -2)
			if color != run_color:
				if run_color >= 0 and col - run_start >= 3:
					for c in range(run_start, col):
						marked[row * cols + c] = true
				run_color = color
				run_start = col
	for col in cols:
		var run_color := -2
		var run_start := 0
		for row in rows + 1:
			var color := (grid[row * cols + col] if row < rows else -2)
			if color != run_color:
				if run_color >= 0 and row - run_start >= 3:
					for r in range(run_start, row):
						marked[r * cols + col] = true
				run_color = color
				run_start = row
	return marked


## Popped cells fall (increasing row = further down, same in both worlds --
## gravity is a data concept here, not a screen-space one) and the gap left
## at the top of each column refills with new random colors. Returns, per
## moved/new index, how far (col, row) it started from its resting cell --
## an existing tile starts at however many rows above it fell from; a new
## one starts `new_count` rows above the board, `new_count` being how many
## tiles that column needed, so a whole stack of new arrivals falls in
## together keeping their relative spacing (never overtaking each other).
func _apply_gravity() -> Dictionary:
	var offsets := {}
	for col in cols:
		var write_row := rows - 1
		for row in range(rows - 1, -1, -1):
			var i := row * cols + col
			if grid[i] != -1:
				var j := write_row * cols + col
				if j != i:
					grid[j] = grid[i]
					grid[i] = -1
					offsets[j] = Vector2(0, row - write_row)
				write_row -= 1
		var new_count := write_row + 1
		if new_count > 0:
			for row in range(write_row, -1, -1):
				var i := row * cols + col
				grid[i] = randi() % colors.size()
				offsets[i] = Vector2(0, -new_count)
	return offsets


## Animates every index in `starts` from its given (col, row) offset down
## to Vector2.ZERO, all in parallel, and awaits the whole group. A fixed
## `duration` (swaps: always 1 cell) or, if <= 0, one proportional to each
## entry's own distance (falls: further means longer, more physical).
func _animate(starts: Dictionary, duration: float = -1.0) -> void:
	if starts.is_empty():
		return
	for i in starts:
		_offset[i] = starts[i]
	queue_redraw()
	if instant:
		for i in starts:
			_offset.erase(i)
		queue_redraw()
		return
	var tween := create_tween()
	tween.set_parallel(true)
	for i in starts:
		var from: Vector2 = starts[i]
		var d: float = duration if duration > 0.0 else maxf(FALL_DURATION_MIN, from.length() * FALL_DURATION_PER_UNIT)
		tween.tween_method(_set_offset.bind(i), from, Vector2.ZERO, d)
	await tween.finished
	for i in starts:
		_offset.erase(i)
	queue_redraw()


## `i` is appended by .bind() AFTER the interpolated value tween_method()
## itself passes in, hence the parameter order here.
func _set_offset(value: Vector2, i: int) -> void:
	_offset[i] = value
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event.position - origin
	for row in rows:
		for col in cols:
			if Geometry2D.is_point_in_polygon(point, GridSkin.block_top_polygon(col, row, cell_size, isometric)):
				accept_event()
				cell_clicked.emit(row * cols + col)
				return


func _draw() -> void:
	draw_set_transform(origin)
	for row in rows:
		for col in cols:
			var i := row * cols + col
			if grid[i] >= 0:
				var off: Vector2 = _offset.get(i, Vector2.ZERO)
				GridSkin.draw_block(self, col + off.x, row + off.y, cell_size, isometric, colors[grid[i]])
	if selected >= 0:
		var poly := GridSkin.block_top_polygon(selected % cols, selected / cols, cell_size, isometric)
		var outline := poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, Color.WHITE, 4.0)
