extends Node
## Phase 4 minigame (minigame_id "match3"): ArcadeMatch3Board's generation
## (no pre-existing matches), match-finding, gravity/refill, swap validity,
## and ArcadeMatch3's move/score/win/lose bookkeeping in both board shapes.
## Also confirms PlacedObject->MinigameLauncher opens the real minigame
## (not the placeholder) with the launching world's own shape.
##   <godot> --headless res://tests/match3_test.tscn

var _failures := 0


func _ready() -> void:
	_test_generation_has_no_matches()
	_test_find_matches_horizontal_and_vertical()
	await _test_swap_requires_adjacency()
	await _test_swap_reverts_without_a_match()
	await _test_swap_resolves_a_match()
	_test_gravity_shifts_and_refills()
	await _test_win_flow(false)
	await _test_win_flow(true)
	await _test_lose_flow()
	await _test_launcher_uses_world_shape()
	_test_isometric_click_uses_lifted_top_face()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _colors4() -> Array[Color]:
	return [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW]


func _test_generation_has_no_matches() -> void:
	for i in 20:  # random -- run it a bunch of times to catch rare edge cases
		var board := ArcadeMatch3Board.new()
		board.setup(8, 8, 40.0, false, ArcadeMatch3.COLORS)
		_check("_generate() never starts with a pre-existing match (run %d)" % i, board._find_matches().is_empty())
		board.queue_free()


func _test_find_matches_horizontal_and_vertical() -> void:
	var row_board := ArcadeMatch3Board.new()
	row_board.setup(3, 1, 40.0, false, _colors4())
	row_board.grid = [0, 0, 0]  # three reds in a row
	var row_marked := row_board._find_matches()
	_check("a horizontal run of 3 is fully marked", row_marked.has(0) and row_marked.has(1) and row_marked.has(2))
	row_board.queue_free()

	var col_board := ArcadeMatch3Board.new()
	col_board.setup(1, 3, 40.0, false, _colors4())
	col_board.grid = [0, 0, 0]  # three reds in a column
	var col_marked := col_board._find_matches()
	_check("a vertical run of 3 is fully marked", col_marked.has(0) and col_marked.has(1) and col_marked.has(2))
	col_board.queue_free()

	var short_board := ArcadeMatch3Board.new()
	short_board.setup(3, 1, 40.0, false, _colors4())
	short_board.grid = [0, 0, 1]  # only 2 reds -- not a match
	_check("a 2-run alone is NOT marked (needs 3+)", short_board._find_matches().is_empty())
	short_board.queue_free()


func _test_swap_requires_adjacency() -> void:
	var board := ArcadeMatch3Board.new()
	board.instant = true
	board.setup(4, 4, 40.0, false, _colors4())
	_check("adjacent cells (same row) register as adjacent", board.is_adjacent(0, 1))
	_check("adjacent cells (same col) register as adjacent", board.is_adjacent(0, 4))
	_check("diagonal cells are NOT adjacent", not board.is_adjacent(0, 5))
	var popped: int = await board.try_swap(0, 5)
	_check("a non-adjacent swap attempt is refused (returns 0) regardless of color", popped == 0)
	board.queue_free()


func _test_swap_reverts_without_a_match() -> void:
	var board := ArcadeMatch3Board.new()
	board.instant = true
	board.setup(3, 1, 40.0, false, _colors4())
	# red, green, blue -- swapping 0<->1 gives green,red,blue: no run either way.
	board.grid = [0, 1, 2]
	var before := board.grid.duplicate()
	var popped: int = await board.try_swap(0, 1)
	_check("a swap that forms no match pops nothing", popped == 0)
	_check("the board reverts to its exact original state", board.grid == before)
	board.queue_free()


func _test_swap_resolves_a_match() -> void:
	var board := ArcadeMatch3Board.new()
	board.instant = true
	board.setup(4, 1, 40.0, false, _colors4())
	# red, green, red, red -- swapping 0<->1 gives green, red, red, red: a clean 3-run.
	# (The refill afterwards is random and could, rarely, chain into another
	# match of its own -- real match-3 behaviour -- so this only checks
	# AT LEAST those 3, not exactly 3.)
	board.grid = [0, 1, 0, 0]
	var popped: int = await board.try_swap(0, 1)
	_check("a swap that forms a 3-run pops at least those 3 tiles", popped >= 3)
	_check("popped cells are refilled, nothing left standing empty", board.grid.all(func(v: int) -> bool: return v >= 0))
	board.queue_free()


func _test_gravity_shifts_and_refills() -> void:
	var board := ArcadeMatch3Board.new()
	board.setup(1, 4, 40.0, false, _colors4())
	# One column, top to bottom: empty, red, empty, green.
	board.grid = [-1, 0, -1, 1]
	board._apply_gravity()
	_check("a standing tile falls to fill a gap below it (red lands on row 2)", board.grid[2] == 0)
	_check("a tile already at the bottom doesn't move (green stays on row 3)", board.grid[3] == 1)
	_check("the vacated rows at the top are refilled, not left empty", board.grid[0] >= 0 and board.grid[1] >= 0)
	board.queue_free()


func _test_win_flow(isometric: bool) -> void:
	var game := ArcadeMatch3.new(isometric)
	game.fast_forward = true
	add_child(game)

	var expected_size := GridSkin.board_size(ArcadeMatch3.COLS, ArcadeMatch3.ROWS, ArcadeMatch3.CELL_SIZE, isometric)
	_check("board (isometric=%s) is sized via GridSkin" % isometric, game._board.custom_minimum_size == expected_size)
	_check("starts with the full move budget and zero score", game._moves == ArcadeMatch3.MOVES_LIMIT and game._score == 0)

	# Shrink to a single controllable row so one exact swap's outcome is
	# fully predictable -- the CONTROLLER bookkeeping under test here (moves/
	# score/win threshold) doesn't care about board size, only
	# ArcadeMatch3Board's own generation/matching does (covered above).
	game._board.setup(4, 1, ArcadeMatch3.CELL_SIZE, isometric, ArcadeMatch3.COLORS)
	game._board.grid = [0, 1, 0, 0]  # red, green, red, red
	game._moves = 1
	game._score = ArcadeMatch3.TARGET_SCORE - 3 * ArcadeMatch3.POINTS_PER_TILE

	var captured := {"reward": -1}
	game.cleared.connect(func(reward: int) -> void: captured["reward"] = reward)
	game._on_cell_clicked(0)  # select
	await game._on_cell_clicked(1)  # swap(0,1) -> green,red,red,red: pops (at least) 3
	# The refill after a pop is random and can, rarely, chain into another
	# match on its own (real match-3 behaviour, not a bug) -- so the score
	# gain is only guaranteed to be AT LEAST the 3-tile match's worth, not
	# exactly it.

	_check("a matching swap spends exactly one move", game._moves == 0)
	_check("score increases by at least popped*POINTS_PER_TILE", game._score >= ArcadeMatch3.TARGET_SCORE)
	_check("reaching TARGET_SCORE emits cleared(REWARD)", captured["reward"] == ArcadeMatch3.REWARD)

	game.queue_free()


func _test_lose_flow() -> void:
	var game := ArcadeMatch3.new(false)
	game.fast_forward = true
	add_child(game)

	game._board.setup(4, 1, ArcadeMatch3.CELL_SIZE, false, ArcadeMatch3.COLORS)
	game._board.grid = [0, 1, 2, 2]  # red, green, blue, blue -- swap(0,1) forms no run
	game._moves = 1
	game._score = 0
	game._on_cell_clicked(0)
	await game._on_cell_clicked(1)
	_check("a non-matching swap does not spend a move", game._moves == 1)
	_check("...and shows feedback instead of failing silently", game._status.text != "")

	game._board.grid = [0, 1, 0, 0]  # red, green, red, red -- DOES match
	game._on_cell_clicked(0)
	await game._on_cell_clicked(1)
	_check("a matching swap with the last move still spends it", game._moves == 0)
	_check("falling short of TARGET_SCORE with no moves left shows the lose UI", game._lose_box.visible)

	await game._on_cell_clicked(0)
	_check("once moves hit 0, further clicks are ignored entirely", game._selected == -1)

	game._new_game()
	_check("Reintentar resets moves, score and hides the lose UI",
			game._moves == ArcadeMatch3.MOVES_LIMIT and game._score == 0 and not game._lose_box.visible)

	game.queue_free()


## Regression for Phase 4.1(2): in Isometric, a cube's visible top face sits
## lifted above its flat ground footprint (GridSkin.block_top_polygon() vs
## cell_polygon()) -- _gui_input() used to test clicks against the ground
## footprint, so a click on the visibly-lifted top could miss (or land on
## the wrong cell). Confirms the lifted top centre falls outside the cell's
## own ground polygon (proving the two really differ), then confirms a click
## there still resolves to the right cell now that _gui_input() uses
## block_top_polygon().
func _test_isometric_click_uses_lifted_top_face() -> void:
	var board := ArcadeMatch3Board.new()
	board.instant = true
	add_child(board)
	board.setup(3, 3, 64.0, true, ArcadeMatch3.COLORS)

	var top_local := GridSkin.cell_center(1, 1, 64.0, true) + Vector2(0, -64.0 * GridSkin.DEPTH_RATIO)
	_check("a cell's lifted top-face centre sits outside its own flat ground footprint",
			not Geometry2D.is_point_in_polygon(top_local, GridSkin.cell_polygon(1, 1, 64.0, true)))

	var captured := {"index": -1}
	board.cell_clicked.connect(func(i: int) -> void: captured["index"] = i)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = top_local + board.origin
	board._gui_input(event)
	_check("clicking the visible top face of cell (1,1) selects cell (1,1), not the one behind/below it",
			captured["index"] == 1 * 3 + 1)

	board.queue_free()


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_match3"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real match-3 minigame, not the placeholder", launcher != null and launcher.content is ArcadeMatch3)
	_check("it picks up the top-down world's own (non-isometric) shape", not launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
