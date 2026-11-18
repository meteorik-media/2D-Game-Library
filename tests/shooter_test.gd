extends Node
## Color Shooter (minigame_id "shooter") after the columns/ammo/NPC/2-level
## rewrite: ArcadeTrack's route generation and ArcadeShooterBoard's
## generation/pop-the-outermost/blocking rules (plus its non-mutating
## outermost_in_row/col() aiming helpers) are unchanged/additive and still
## covered here; the rest covers the new dispenser (mixed columns + ammo
## that must cover each color's tile count), the shared/unordered waiting
## POOL (any free spot, not tied to a shooter's origin column -- a returning
## shooter loses only when the whole pool is full) and its compaction on
## deploy, the shared route picker (locked while any shooter is travelling),
## ammo depletion, and the level1 -> level2-top -> level2-bottom double-stack
## gate (the bottom board provably doesn't exist until the top one's fully
## cleared). Also confirms PlacedObject->MinigameLauncher passes the
## LAUNCHING WORLD's own isometric flag through (not a hardcoded shape).
##   <godot> --headless res://tests/shooter_test.tscn

var _failures := 0


func _ready() -> void:
	_test_track_steps()
	_test_board_generation()
	_test_pop_outermost_only()
	_test_pop_blocked_by_wrong_color()
	_test_outermost_in_row_col_aiming()
	await _test_dispenser_matches_tile_counts_exactly()
	await _test_emptied_dispenser_column_keeps_its_slot()
	await _test_column_shifts_up_on_deploy()
	await _test_waiting_pool_compacts_on_deploy()
	await _test_route_locked_while_units_active()
	await _test_return_to_waiting_when_pool_has_room()
	await _test_returns_to_ANY_free_slot_not_just_origin_column()
	await _test_loss_only_when_whole_pool_is_full()
	await _test_ammo_depletion_despawns_shooter()
	await _test_level_progression_and_double_stack_gate()
	await _test_lose_in_level2_restarts_level2_only()
	await _test_launcher_uses_world_shape()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_track_steps() -> void:
	var vertical := ArcadeTrack.steps(ArcadeTrack.Type.VERTICAL, 4, 3)
	_check("vertical: 2 legs of `rows` steps each (there and back)", vertical.size() == 6)
	_check("vertical: only visits rows, never columns", vertical.all(func(s: Dictionary) -> bool: return s["axis"] == "row"))

	var horizontal := ArcadeTrack.steps(ArcadeTrack.Type.HORIZONTAL, 4, 3)
	_check("horizontal: 2 legs of `cols` steps each", horizontal.size() == 8)
	_check("horizontal: only visits columns, never rows", horizontal.all(func(s: Dictionary) -> bool: return s["axis"] == "col"))

	var loop_cw := ArcadeTrack.steps(ArcadeTrack.Type.LOOP_CW, 4, 3)
	var loop_ccw := ArcadeTrack.steps(ArcadeTrack.Type.LOOP_CCW, 4, 3)
	_check("loop: a full lap is 2*(cols+rows) steps, both directions", loop_cw.size() == 14 and loop_ccw.size() == 14)
	_check("loop CW and CCW walk in opposite order (not the same route)", loop_cw[0] != loop_ccw[0] or loop_cw[1] != loop_ccw[1])


func _test_board_generation() -> void:
	var board := ArcadeShooterBoard.new()
	board.setup(6, 5, 40.0, false, [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW], 14)
	_check("_generate() places exactly tile_count tiles", board.remaining() == 14)
	_check("construction_order has one color per placed tile", board.construction_order.size() == 14)
	var used := {}
	for v in board.grid:
		if v >= 0:
			used[v] = true
	var recorded := {}
	for c in board.construction_order:
		recorded[c] = true
	_check("every color on the board also appears in construction_order", used.keys().all(func(c: int) -> bool: return recorded.has(c)))
	board.queue_free()


func _test_pop_outermost_only() -> void:
	var board := ArcadeShooterBoard.new()
	# row 0 = [red, red, green] (cols 0,1,2) -- both reds standing.
	var forced: Array[int] = [0, 0, 1]
	board.setup(3, 1, 40.0, false, [Color.RED, Color.GREEN], 0, forced)
	_check("pop_row(from the left) only pops the outermost (index 0), not both reds", board.pop_row(0, 0, false) and board.grid[0] == -1 and board.grid[1] == 0)
	_check("a second same-side pop now reaches the newly-outermost red", board.pop_row(0, 0, false) and board.grid[1] == -1)
	board.queue_free()


func _test_pop_blocked_by_wrong_color() -> void:
	var board := ArcadeShooterBoard.new()
	# row 0 = [green, red] -- red is BEHIND green from the left.
	var forced: Array[int] = [1, 0]
	board.setup(2, 1, 40.0, false, [Color.RED, Color.GREEN], 0, forced)
	_check("a red shooter can't reach the red tile past the green one blocking it", not board.pop_row(0, 0, false) and board.grid[1] == 0)
	_check("but from the OTHER side, red is the outermost and pops fine", board.pop_row(0, 0, true) and board.grid[1] == -1)
	_check("the green tile is still standing -- only the reachable one popped", board.grid[0] == 1)
	board.queue_free()


func _test_outermost_in_row_col_aiming() -> void:
	var board := ArcadeShooterBoard.new()
	# row 0 = [green, red] -- red is BEHIND green from the left, reachable from the right.
	var forced: Array[int] = [1, 0]
	board.setup(2, 1, 40.0, false, [Color.RED, Color.GREEN], 0, forced)
	_check("outermost_in_row reports -1 when the real outermost tile is the wrong color", board.outermost_in_row(0, 0, false) == -1)
	_check("outermost_in_row reports the correct column when reachable", board.outermost_in_row(0, 0, true) == 1)
	_check("outermost_in_row doesn't mutate the board (still a pure query)", board.grid[0] == 1 and board.grid[1] == 0)
	_check("outermost_in_col reports -1 on an empty column", board.outermost_in_col(0, 0, false) == -1)
	board.queue_free()


func _test_dispenser_matches_tile_counts_exactly() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	var tiles_needed: Array[int] = []
	tiles_needed.resize(ArcadeShooter.COLORS.size())
	tiles_needed.fill(0)
	for v in game._board.grid:
		if v >= 0:
			tiles_needed[v] += 1

	# Reconstruct the actual DEALT order (row-major across columns -- see
	# _generate_dispenser()'s own doc comment on why array index and (row,
	# col) coincide) so "each color's first-dealt token" means the same
	# thing here as it does in the real game.
	var max_len := 0
	for column: Array in game._columns:
		max_len = maxi(max_len, column.size())
	var dealt: Array[Dictionary] = []
	for row in max_len:
		for col in ArcadeShooter.DISPENSER_COLUMNS:
			if row < game._columns[col].size():
				dealt.append(game._columns[col][row])

	var ammo_by_color: Array[int] = []
	ammo_by_color.resize(ArcadeShooter.COLORS.size())
	ammo_by_color.fill(0)
	var tokens_by_color: Array[int] = []
	tokens_by_color.resize(ArcadeShooter.COLORS.size())
	tokens_by_color.fill(0)
	var seen_first: Dictionary = {}
	var only_first_off_grid := true
	for token: Dictionary in dealt:
		var c: int = token["color"]
		ammo_by_color[c] += token["ammo"]
		tokens_by_color[c] += 1
		if seen_first.has(c):
			if token["ammo"] % ArcadeShooter.AMMO_STEP != 0:
				only_first_off_grid = false
		else:
			seen_first[c] = true

	var exact := true
	var split_enough := true
	for c in ArcadeShooter.COLORS.size():
		var expected: int = maxi(tiles_needed[c], ArcadeShooter.AMMO_STEP) if tiles_needed[c] > 0 else 0
		if ammo_by_color[c] != expected:
			exact = false
		# A color with enough tiles to support MIN_TOKENS_PER_COLOR (each
		# token >= AMMO_STEP) must actually come out as that many -- the
		# exact regression this test guards against: an earlier version of
		# the generator, once made exact, collapsed every color under
		# AMMO_MAX into a single giant token, which trivializes the
		# dispenser into "one shot per color".
		var min_needed_for_floor: int = ArcadeShooter.AMMO_STEP * ArcadeShooter.MIN_TOKENS_PER_COLOR
		if tiles_needed[c] >= min_needed_for_floor and tokens_by_color[c] < ArcadeShooter.MIN_TOKENS_PER_COLOR:
			split_enough = false

	_check("dispenser has DISPENSER_COLUMNS mixed columns", game._columns.size() == ArcadeShooter.DISPENSER_COLUMNS)
	_check("total ammo per color matches that color's tile count EXACTLY (no leftover pile)", exact)
	_check("only each color's first-dealt token is ever off the multiples-of-5 grid", only_first_off_grid)
	_check("every color with enough tiles hits the MIN_TOKENS_PER_COLOR floor", split_enough)
	_check("every token's ammo is within [AMMO_STEP, AMMO_MAX]", game._columns.all(func(column: Array) -> bool:
		return column.all(func(t: Dictionary) -> bool: return t["ammo"] >= ArcadeShooter.AMMO_STEP and t["ammo"] <= ArcadeShooter.AMMO_MAX)))
	_check("the waiting pool starts empty", game._waiting.is_empty())

	game.queue_free()
	await get_tree().process_frame


func _test_emptied_dispenser_column_keeps_its_slot() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	game._columns[0] = []
	game._refresh_dispenser_ui()
	await get_tree().process_frame  # let the old children's queue_free() actually land

	_check("an emptied dispenser column still renders one placeholder slot instead of collapsing (and shoving the rest left)",
		game._column_vboxes[0].get_child_count() == 1)
	_check("a still-stocked column keeps rendering its real tokens", game._column_vboxes[1].get_child_count() == game._columns[1].size())

	game.queue_free()
	await get_tree().process_frame


func _test_column_shifts_up_on_deploy() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	game._columns[0] = [{"color": 0, "ammo": 5}, {"color": 1, "ammo": 10}]
	game._refresh_dispenser_ui()

	game._deploy_from_column(0)
	_check("deploying the front token pops it off the column", game._columns[0].size() == 1 and game._columns[0][0]["color"] == 1)
	_check("the deployed shooter is tracked as an active unit", game._active_units.size() == 1)

	game._cancel_active_units()
	game.queue_free()
	await get_tree().process_frame


## The reported bug this pool replaces: waiting cells used to be 1-per-
## column, fixed and NOT interchangeable -- so a shooter could lose with
## empty cells sitting right there in a different column. Now there's a
## single pool with no fixed slots at all; removing entry `i` (deploying it)
## must visibly shift everything after it down by one, not leave a gap.
func _test_waiting_pool_compacts_on_deploy() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	game._waiting = [{"color": 0, "ammo": 5}, {"color": 1, "ammo": 10}, {"color": 2, "ammo": 15}]
	game._deploy_from_waiting(0)

	_check("deploying pool entry 0 removes it and shifts the rest down (no gap)",
		game._waiting.size() == 2 and game._waiting[0]["color"] == 1 and game._waiting[1]["color"] == 2)

	game._cancel_active_units()
	game.queue_free()
	await get_tree().process_frame


func _test_route_locked_while_units_active() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	_check("starts on the default route", game._track_type == ArcadeTrack.Type.LOOP_CW)
	game._select_track(ArcadeTrack.Type.VERTICAL)
	_check("route changes freely while nothing is travelling", game._track_type == ArcadeTrack.Type.VERTICAL)

	game._active_units.append(ArcadeShooterUnit.new())  # fake an in-flight shooter
	game._select_track(ArcadeTrack.Type.HORIZONTAL)
	_check("route is locked while ANY shooter is travelling", game._track_type == ArcadeTrack.Type.VERTICAL)

	game._active_units[0].free()
	game._active_units.clear()
	game._select_track(ArcadeTrack.Type.HORIZONTAL)
	_check("route unlocks again once no shooter is travelling", game._track_type == ArcadeTrack.Type.HORIZONTAL)

	game.queue_free()
	await get_tree().process_frame


func _test_return_to_waiting_when_pool_has_room() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	# Empty board -- the shooter never hits anything, so it always finishes
	# its full lap still carrying its whole ammo count.
	var empty: Array[int] = []
	empty.resize(ArcadeShooter.COLS * ArcadeShooter.ROWS)
	empty.fill(-1)
	game._board.setup(ArcadeShooter.COLS, ArcadeShooter.ROWS, ArcadeShooter.CELL_SIZE, false, ArcadeShooter.COLORS, 0, empty)

	var token := {"color": 0, "ammo": 15}
	var unit := ArcadeShooterUnit.new()
	unit.setup(false, ArcadeShooter.COLORS[0])
	game._board.add_child(unit)
	await game._run_unit(unit, token, game._board)

	_check("a shooter that survives a full lap with ammo left joins the waiting pool", game._waiting.size() == 1 and game._waiting[0]["ammo"] == 15)
	_check("it's no longer tracked as an active (travelling) unit", game._active_units.is_empty())

	game.queue_free()
	await get_tree().process_frame


## The exact bug reported: 3 of the 4 waiting spots are already taken by
## OTHER shooters (from other columns/deploys), but a 4th spot is free --
## a returning shooter must be able to take that free spot even though it
## has nothing to do with which ones are already occupied.
func _test_returns_to_ANY_free_slot_not_just_origin_column() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	var empty: Array[int] = []
	empty.resize(ArcadeShooter.COLS * ArcadeShooter.ROWS)
	empty.fill(-1)
	game._board.setup(ArcadeShooter.COLS, ArcadeShooter.ROWS, ArcadeShooter.CELL_SIZE, false, ArcadeShooter.COLORS, 0, empty)

	game._waiting = [{"color": 1, "ammo": 5}, {"color": 2, "ammo": 5}, {"color": 3, "ammo": 5}]
	_check("3 of 4 pool spots are already occupied, 1 free", game._waiting.size() == ArcadeShooter.WAITING_CAPACITY - 1)

	var token := {"color": 0, "ammo": 15}
	var unit := ArcadeShooterUnit.new()
	unit.setup(false, ArcadeShooter.COLORS[0])
	game._board.add_child(unit)
	await game._run_unit(unit, token, game._board)

	_check("it takes the one remaining free spot instead of losing", game._waiting.size() == ArcadeShooter.WAITING_CAPACITY and not game._game_over)

	game.queue_free()
	await get_tree().process_frame


func _test_loss_only_when_whole_pool_is_full() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	var empty: Array[int] = []
	empty.resize(ArcadeShooter.COLS * ArcadeShooter.ROWS)
	empty.fill(-1)
	game._board.setup(ArcadeShooter.COLS, ArcadeShooter.ROWS, ArcadeShooter.CELL_SIZE, false, ArcadeShooter.COLORS, 0, empty)

	# All WAITING_CAPACITY spots occupied -- nowhere left for a returnee.
	game._waiting = []
	for c in ArcadeShooter.WAITING_CAPACITY:
		game._waiting.append({"color": c, "ammo": 5})

	var token := {"color": 0, "ammo": 15}
	var unit := ArcadeShooterUnit.new()
	unit.setup(false, ArcadeShooter.COLORS[0])
	game._board.add_child(unit)
	await game._run_unit(unit, token, game._board)

	_check("a returning shooter loses only once the WHOLE pool is full", game._game_over)
	_check("the lose/retry UI shows", game._lose_box.visible)

	game.queue_free()
	await get_tree().process_frame


func _test_ammo_depletion_despawns_shooter() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	# 10 tiles of color 0, one per row at col 0 (rows 0..9) -- LOOP_CW's
	# first leg visits rows 0..ROWS-1 from the left in order, popping col 0
	# every time, so a 5-ammo shooter pops exactly rows 0..4 then runs dry
	# with rows 5..9 (and the rest of the lap) never reached.
	var forced: Array[int] = []
	forced.resize(ArcadeShooter.COLS * ArcadeShooter.ROWS)
	forced.fill(-1)
	for r in range(10):
		forced[r * ArcadeShooter.COLS] = 0
	game._board.setup(ArcadeShooter.COLS, ArcadeShooter.ROWS, ArcadeShooter.CELL_SIZE, false, ArcadeShooter.COLORS, 0, forced)

	var token := {"color": 0, "ammo": 5}
	var unit := ArcadeShooterUnit.new()
	unit.setup(false, ArcadeShooter.COLORS[0])
	game._board.add_child(unit)
	await game._run_unit(unit, token, game._board)

	_check("running out of ammo mid-lap despawns the shooter instead of returning it", game._waiting.is_empty() and game._active_units.is_empty())
	_check("it left the rest of its color's tiles standing (never finished the lap)", game._board.remaining() == 5)

	game.queue_free()
	await get_tree().process_frame


func _test_level_progression_and_double_stack_gate() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	# A plain captured int wouldn't see mutations made inside the lambda
	# (GDScript closures capture value types by value) -- a Dictionary is
	# captured by reference, same trick the original test used.
	var captured := {"reward": -1}
	game.cleared.connect(func(r: int) -> void: captured["reward"] = r)

	_check("starts at level 1", game._level == 1)
	_check("level 1's board has no placeholder stack beneath it", not game._board.show_stack_beneath)

	game._on_board_cleared()
	_check("clearing level 1 advances to level 2's TOP phase", game._level == 2 and game._level2_phase == "top")
	_check("level 2's top phase gets its own fresh, uncleared board", game._board.remaining() > 0)
	_check("level 2's top phase shows the hidden-bottom-board placeholder stack", game._board.show_stack_beneath)
	_check("the placeholder preview is fed the REAL (already pre-generated) bottom board's own grid",
		not game._pending_bottom_grid.is_empty() and game._board.stack_beneath_grid == game._pending_bottom_grid)
	_check("the placeholder preview uses the real palette too", game._board.stack_beneath_colors == ArcadeShooter.COLORS)
	_check("no win yet -- the bottom layer hasn't even been generated", captured["reward"] == -1)

	var previewed_grid: Array[int] = game._board.stack_beneath_grid.duplicate()

	game._on_board_cleared()
	_check("clearing level 2's top phase swaps in the BOTTOM phase (still level 2)", game._level == 2 and game._level2_phase == "bottom")
	_check("the newly swapped-in bottom board is itself fresh/uncleared", game._board.remaining() > 0)
	_check("the bottom phase is the real live board -- no placeholder stack beneath IT", not game._board.show_stack_beneath)
	_check("the real bottom board's layout is EXACTLY what the top phase already previewed (the preview isn't a lie)",
		game._board.grid == previewed_grid)
	_check("still no win -- only the top layer of level 2 has been cleared so far", captured["reward"] == -1)

	game._on_board_cleared()
	_check("clearing level 2's bottom phase wins the whole machine", captured["reward"] == ArcadeShooter.REWARD)

	game.queue_free()
	await get_tree().process_frame


func _test_lose_in_level2_restarts_level2_only() -> void:
	var game := ArcadeShooter.new(false)
	game.fast_forward = true
	add_child(game)
	await get_tree().process_frame

	game._on_board_cleared()  # now level 2, top phase
	game._level2_phase = "bottom"  # pretend the top phase is already behind us
	game._lose(Loc.t("test loss"))
	_check("losing shows the lose UI", game._lose_box.visible)

	game._retry()
	_check("Reintentar after a level-2 loss restarts level 2's OWN top phase", game._level == 2 and game._level2_phase == "top")
	_check("level 1 is never replayed on a level-2 loss", game._level != 1)
	_check("the lose UI hides again", not game._lose_box.visible)

	game.queue_free()
	await get_tree().process_frame


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load("res://scenes/worlds/isometric_world/isometric_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_shooter"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real shooter minigame, not the placeholder", launcher != null and launcher.content is ArcadeShooter)
	_check("it picks up the isometric world's own shape", launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
