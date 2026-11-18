extends Node
## Phase 6 minigame (minigame_id "runner"): ArcadeRunnerBoard's lane
## clamping/click hit-testing, obstacle resolution (a hazard in the player's
## own lane vs. one that just passes by, a coin collected) and the jump
## mechanic (a LOW hazard is jumpable, a HIGH one never is), plus
## ArcadeRunner's spawn timing, difficulty ramp, and one-hit-and-you-lose/
## score/win flow. Also confirms PlacedObject->MinigameLauncher opens the
## real minigame (not the placeholder) with the launching world's own shape.
##   <godot> --headless res://tests/runner_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const HAZARD := ArcadeRunnerBoard.ObstacleType.HAZARD
const COIN := ArcadeRunnerBoard.ObstacleType.COIN
const LOW := ArcadeRunnerBoard.LOW_HEIGHT
const HIGH := ArcadeRunnerBoard.HIGH_HEIGHT

## Small enough that a single tick's speed*delta reliably crosses from the
## spawn row (-1) to player_row without needing several tick() calls.
const TEST_COLS := 3
const TEST_ROWS := 3

var _failures := 0


func _ready() -> void:
	_test_lane_changes_clamp_to_the_board()
	_test_low_hazard_in_players_lane_costs_a_hit()
	_test_hazard_in_another_lane_passes_by_unresolved()
	_test_coin_in_players_lane_is_collected()
	_test_jumping_clears_a_low_hazard()
	_test_jumping_does_not_clear_a_high_hazard()
	_test_coin_is_collected_even_while_jumping()
	_test_player_jump_timer_and_repeated_presses()
	_test_isometric_click_selects_the_clicked_lane()
	_test_game_process_spawns_over_time()
	_test_game_difficulty_ramps_up_over_time()
	_test_game_one_hazard_hit_ends_the_run()
	_test_game_score_accrues_and_wins_at_target()
	await _test_launcher_uses_world_shape()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_lane_changes_clamp_to_the_board() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)

	board.set_lane(1)
	_check("set_lane sets the authoritative target lane", board.lane == 1)
	board.set_lane(-5)
	_check("set_lane clamps below 0", board.lane == 0)
	board.move_left()
	_check("move_left can't go below lane 0", board.lane == 0)
	board.set_lane(99)
	_check("set_lane clamps above the last lane", board.lane == TEST_COLS - 1)
	board.move_right()
	_check("move_right can't go past the last lane", board.lane == TEST_COLS - 1)

	board.queue_free()


## Spawning at row -1 and ticking with speed*delta far bigger than
## player_row - (-1) guarantees the obstacle crosses and resolves within
## this one tick() call, same trick ArcadeTowerDefenseBoard's own tests use
## for a single deterministic step.
func _test_low_hazard_in_players_lane_costs_a_hit() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(1)
	board.spawn_obstacle(1, HAZARD, LOW)

	var captured := {"hits": 0}
	board.hazard_hit.connect(func() -> void: captured["hits"] += 1)
	board.tick(1.0, 10.0)
	_check("a LOW hazard reaching the player's own lane fires hazard_hit and is removed (not jumping)",
			board.obstacles.is_empty() and captured["hits"] == 1)

	board.queue_free()


func _test_hazard_in_another_lane_passes_by_unresolved() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(1)
	board.spawn_obstacle(0, HAZARD, LOW)

	var captured := {"hits": 0}
	board.hazard_hit.connect(func() -> void: captured["hits"] += 1)
	board.tick(1.0, 10.0)
	_check("a hazard in a DIFFERENT lane never fires hazard_hit, just gets removed",
			board.obstacles.is_empty() and captured["hits"] == 0)

	board.queue_free()


func _test_coin_in_players_lane_is_collected() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(2)
	board.spawn_obstacle(2, COIN)

	var captured := {"coins": 0}
	board.coin_collected.connect(func() -> void: captured["coins"] += 1)
	board.tick(1.0, 10.0)
	_check("a coin reaching the player's own lane fires coin_collected and is removed",
			board.obstacles.is_empty() and captured["coins"] == 1)

	board.queue_free()


## tick()'s single `delta` drives BOTH the obstacle's movement and (via
## player.tick()) the jump timer's own countdown, so a delta chosen only to
## guarantee the obstacle crosses the board (like the plain-hazard tests
## above use) would also fully decay a JUMP_DURATION=0.45 jump in that same
## call, landing the player before _resolve() even runs. 0.4s at speed 20
## still crosses TEST_ROWS (3) in one tick while staying under JUMP_DURATION,
## so the player is still genuinely airborne at the moment of resolution.
func _test_jumping_clears_a_low_hazard() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(1)
	board.jump()
	_check("jump() puts the player mid-air", board.is_player_jumping())
	board.spawn_obstacle(1, HAZARD, LOW)

	var captured := {"hits": 0}
	board.hazard_hit.connect(func() -> void: captured["hits"] += 1)
	board.tick(0.4, 20.0)
	_check("still jumping at the moment of resolution", board.is_player_jumping())
	_check("a LOW hazard in the player's own lane is cleared harmlessly while jumping",
			board.obstacles.is_empty() and captured["hits"] == 0)

	board.queue_free()


func _test_jumping_does_not_clear_a_high_hazard() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(1)
	board.jump()
	board.spawn_obstacle(1, HAZARD, HIGH)

	var captured := {"hits": 0}
	board.hazard_hit.connect(func() -> void: captured["hits"] += 1)
	board.tick(0.4, 20.0)
	_check("a HIGH hazard in the player's own lane still hits even while jumping",
			board.obstacles.is_empty() and captured["hits"] == 1)

	board.queue_free()


func _test_coin_is_collected_even_while_jumping() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.set_lane(1)
	board.jump()
	board.spawn_obstacle(1, COIN)

	var captured := {"coins": 0}
	board.coin_collected.connect(func() -> void: captured["coins"] += 1)
	board.tick(0.4, 20.0)
	_check("a coin still counts while the player is jumping", captured["coins"] == 1)

	board.queue_free()


func _test_player_jump_timer_and_repeated_presses() -> void:
	var player := ArcadeRunnerPlayer.new()
	add_child(player)
	player.setup(false, Color.WHITE, "north")

	player.jump()
	_check("jump() starts a jump", player.is_jumping())

	player.tick(0.3)  # still short of JUMP_DURATION (0.45) -- still airborne
	player.jump()  # a repeated press while airborne must NOT restart/extend it
	_check("still airborne just past the halfway point", player.is_jumping())

	player.tick(0.2)  # 0.3 + 0.2 = 0.5s total, past JUMP_DURATION -- if the
	# repeated press above HAD reset the timer, this would still read
	# jumping (0.45 - 0.2 = 0.25s left); it doesn't, so it never reset.
	_check("a repeated jump press mid-air doesn't extend the original jump", not player.is_jumping())

	player.jump()
	_check("landing lets a new jump start again", player.is_jumping())

	player.queue_free()


## Regression-style check (same shape as Tower Defense's own isometric click
## test): clicking a cell's own flat centre must select THAT cell's lane,
## not a neighbour -- this board draws flat cells (draw_cell), so the click
## hit-test (cell_polygon()) has to match that, not a lifted top face.
func _test_isometric_click_selects_the_clicked_lane() -> void:
	var board := ArcadeRunnerBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, true)

	var captured := {"lane": -99}
	board.lane_clicked.connect(func(lane: int) -> void: captured["lane"] = lane)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = GridSkin.cell_center(2, 1, 52.0, true) + board.origin
	board._gui_input(event)
	_check("clicking a cell's own flat centre in Isometric selects that exact lane", captured["lane"] == 2)

	board.queue_free()


func _test_game_process_spawns_over_time() -> void:
	var game := ArcadeRunner.new(false)
	game.fast_forward = true
	add_child(game)

	_check("no obstacle is on the board before the first spawn interval elapses", game._board.obstacles.is_empty())
	game._process(ArcadeRunner.SPAWN_INTERVAL_START)
	_check("a full spawn interval spawns exactly one obstacle", game._board.obstacles.size() == 1)

	game.queue_free()


func _test_game_difficulty_ramps_up_over_time() -> void:
	var game := ArcadeRunner.new(false)
	game.fast_forward = true
	add_child(game)

	_check("speed starts at BASE_SPEED", is_equal_approx(game._speed(), ArcadeRunner.BASE_SPEED))
	_check("spawn interval starts at SPAWN_INTERVAL_START", is_equal_approx(game._spawn_interval(), ArcadeRunner.SPAWN_INTERVAL_START))

	game._elapsed = 1000.0
	_check("speed caps at MAX_SPEED over a long enough run", is_equal_approx(game._speed(), ArcadeRunner.MAX_SPEED))
	_check("spawn interval floors at SPAWN_INTERVAL_MIN over a long enough run", is_equal_approx(game._spawn_interval(), ArcadeRunner.SPAWN_INTERVAL_MIN))

	game.queue_free()


## No lives to track any more -- a single hazard hit ends the run outright,
## by design.
func _test_game_one_hazard_hit_ends_the_run() -> void:
	var game := ArcadeRunner.new(false)
	game.fast_forward = true
	add_child(game)

	game._on_hazard_hit()
	_check("a single hazard hit shows the lose UI and stops accepting input", game._game_over and game._lose_box.visible)

	game._process(1.0)
	_check("no more score accrues once the game is over", game._score == 0.0)

	game._new_game()
	_check("Reintentar resets score and hides the lose UI", game._score == 0.0 and not game._lose_box.visible)

	game.queue_free()


func _test_game_score_accrues_and_wins_at_target() -> void:
	var game := ArcadeRunner.new(false)
	game.fast_forward = true
	add_child(game)

	game._process(1.0)
	_check("score accrues automatically the longer a run lasts",
			game._score >= ArcadeRunner.DISTANCE_SCORE_PER_SEC and not game._victory)

	game._on_coin_collected()
	_check("collecting a coin adds its own score on top", game._score >= ArcadeRunner.DISTANCE_SCORE_PER_SEC + ArcadeRunner.COIN_SCORE)

	var captured := {"reward": -1}
	game.cleared.connect(func(reward: int) -> void: captured["reward"] = reward)
	game._score = ArcadeRunner.TARGET_SCORE - 1.0
	game._process(1.0)
	_check("reaching TARGET_SCORE emits cleared(REWARD) and stops the run", captured["reward"] == ArcadeRunner.REWARD and game._victory)

	game.queue_free()


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_runner"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real runner minigame, not the placeholder",
			launcher != null and launcher.content is ArcadeRunner)
	_check("it picks up the top-down world's own (non-isometric) shape", not launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
