extends Node
## Phase 5 minigame (minigame_id "tower_defense"): Battler's damage/defense
## floor, ArcadeTowerDefenseBoard's U-shaped path/placement rules and its 3
## tower types (melee instant hit, ranged projectile-delayed hit, AOE
## multi-target hit) plus enemy leaking, and ArcadeTowerDefense's wave/
## lives/energy bookkeeping and win/lose flow. Also confirms
## PlacedObject->MinigameLauncher opens the real minigame (not the
## placeholder) with the launching world's own shape.
##   <godot> --headless res://tests/tower_defense_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const MELEE := ArcadeTowerDefenseBoard.TowerType.MELEE
const RANGED := ArcadeTowerDefenseBoard.TowerType.RANGED
const AOE := ArcadeTowerDefenseBoard.TowerType.AOE

## A small board (still big enough for a real U with PATH_MARGIN=1) shared
## by every board-level test below -- the left stroke always sits at col 1
## regardless of board size, so a tower at (0, 1) sits right next to it
## without needing the full-size real game board.
const TEST_COLS := 9
const TEST_ROWS := 5

var _failures := 0


func _ready() -> void:
	_test_battler_damage_floor_and_death()
	_test_board_placement_rules()
	_test_melee_tower_kills_enemy_in_range()
	_test_ranged_tower_damage_lands_after_flight()
	_test_aoe_tower_hits_everyone_in_radius_only()
	_test_enemy_leak_removes_it_and_emits_signal()
	_test_tough_enemy_is_stronger_than_a_plain_one()
	_test_game_spawns_a_tough_enemy_every_nth()
	_test_isometric_click_uses_flat_cell_not_lifted_top()
	_test_upgrade_cost_scales_with_level()
	_test_tower_upgrades_cap_at_max_level_and_improve_stats()
	_test_game_places_tower_and_spends_energy()
	_test_game_process_spawns_over_time()
	_test_game_wave_progression_and_win()
	_test_game_lose_flow()
	_test_game_tower_selection_and_upgrade_flow()
	await _test_launcher_uses_world_shape()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_battler_damage_floor_and_death() -> void:
	var b := Battler.new()
	b.setup(10, 0, 3)
	_check("damage is reduced by defense but always deals at least 1", b.take_damage(1) == 1 and b.hp == 9)
	b.take_damage(100)
	_check("hp is clamped at 0 and is_dead() becomes true", b.hp == 0 and b.is_dead())
	_check("a dead battler absorbs no further damage", b.take_damage(5) == 0)


func _test_board_placement_rules() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)

	_check("can't place a tower on the U path's left stroke", not board.can_place_tower(Vector2i(1, 1)))
	_check("placing just outside the path is allowed", board.can_place_tower(Vector2i(0, 1)))
	_check("placing there succeeds", board.place_tower(Vector2i(0, 1), MELEE))
	_check("can't place a second tower on an already-occupied cell", not board.can_place_tower(Vector2i(0, 1)))
	_check("an out-of-bounds cell is rejected", not board.can_place_tower(Vector2i(-1, 1)))

	board.queue_free()


## Freezing enemies at speed 0 and placing them by hand (setting `progress`
## directly, rather than ticking them into position) keeps the exact
## distance-to-tower deterministic -- the mechanic under test here is
## targeting/damage/cooldown, not movement (see
## _test_enemy_leak_removes_it_and_emits_signal() for that). All 3 board-
## level attack tests share the same tower cell (0, 1), right next to the
## path's left stroke (col 1).
func _test_melee_tower_kills_enemy_in_range() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.place_tower(Vector2i(0, 1), MELEE)
	board.spawn_enemy(20, 0.0)
	board.enemies[0].progress = 1.0  # -> path position (1, 1), within MELEE's range of (0, 1)

	var captured := {"kills": 0}
	board.enemy_killed.connect(func() -> void: captured["kills"] += 1)
	# attack 9, cooldown 0.6s: 20 hp needs 3 hits (9, 9, 2).
	for i in 3:
		board.tick(ArcadeTowerDefenseBoard.TOWER_STATS[MELEE]["cooldown"])
	_check("a melee tower kills an enemy standing in its range after enough hits", board.enemies.is_empty() and captured["kills"] == 1)

	board.queue_free()


func _test_ranged_tower_damage_lands_after_flight() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.place_tower(Vector2i(0, 1), RANGED)
	board.spawn_enemy(20, 0.0)
	board.enemies[0].progress = 3.0  # -> path position (1, 3), within RANGED's (bigger) range of (0, 1)
	var battler: Battler = board.enemies[0].battler

	board.tick(0.01)  # fires immediately (fresh tower, cooldown starts at 0)
	_check("firing a ranged tower spawns a projectile instead of dealing damage right away",
			board.projectiles.size() == 1 and battler.hp == 20)

	# Past the flight duration (~0.37s at this distance) but still well
	# under the tower's own 1.0s cooldown -- a bigger delta here would let
	# a SECOND shot fire and resolve within this same tick(), overdamaging.
	board.tick(0.38)
	_check("the projectile's damage lands once it finishes flying",
			board.projectiles.is_empty() and battler.hp == 20 - ArcadeTowerDefenseBoard.TOWER_STATS[RANGED]["attack"])

	board.queue_free()


func _test_aoe_tower_hits_everyone_in_radius_only() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.place_tower(Vector2i(0, 1), AOE)
	board.spawn_enemy(20, 0.0)
	board.spawn_enemy(20, 0.0)
	board.spawn_enemy(20, 0.0)
	board.enemies[0].progress = 1.0  # (1, 1) -- in range
	board.enemies[1].progress = 1.5  # (1, 1.5) -- in range
	board.enemies[2].progress = 8.0  # far along the bottom stroke -- out of range

	board.tick(0.01)
	_check("an AOE tower damages every enemy within its radius",
			board.enemies[0].battler.hp < 20 and board.enemies[1].battler.hp < 20)
	_check("...but leaves enemies outside its radius untouched", board.enemies[2].battler.hp == 20)
	_check("firing an AOE tower leaves a fading ring effect behind", board.projectiles.is_empty() and not board._rings.is_empty())

	board.queue_free()


func _test_enemy_leak_removes_it_and_emits_signal() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.spawn_enemy(20, 1.0)
	board.enemies[0].progress = board.path.size() - 0.05

	var captured := {"leaks": 0}
	board.enemy_leaked.connect(func() -> void: captured["leaks"] += 1)
	board.tick(0.5)  # pushes progress past path.size()
	_check("an enemy that reaches the far edge leaks (removed, signal fired)", board.enemies.is_empty() and captured["leaks"] == 1)

	board.queue_free()


func _test_tough_enemy_is_stronger_than_a_plain_one() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)

	board.spawn_enemy(20, 1.0, false)
	board.spawn_enemy(20, 1.0, true)
	var plain: Battler = board.enemies[0].battler
	var tough: Battler = board.enemies[1].battler

	_check("a plain enemy keeps exactly the requested HP and no defense", plain.max_hp == 20 and plain.defense == 0)
	_check("a tough enemy has more HP than the same requested base", tough.max_hp > plain.max_hp)
	_check("...and some defense, so it isn't just a bigger number", tough.defense > 0)
	_check("a tough enemy actually survives a hit that would kill the plain one", not tough.is_dead() and tough.take_damage(20) > 0 and not tough.is_dead())
	_check("tough vs. plain is tracked on the enemy node itself", board.enemies[1].tough and not board.enemies[0].tough)

	board.queue_free()


func _test_game_spawns_a_tough_enemy_every_nth() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	# BASE_ENEMIES (3) covers exactly one full TOUGH_EVERY_NTH (3) cycle.
	for i in ArcadeTowerDefense.BASE_ENEMIES:
		game._process(ArcadeTowerDefense.SPAWN_INTERVAL)

	var toughness: Array[bool] = []
	for enemy in game._board.enemies:
		toughness.append(enemy.tough)
	_check("every TOUGH_EVERY_NTH spawn is the tougher variant, the rest plain",
			toughness == [false, false, true])

	game.queue_free()


## Regression: this board draws FLAT cells (draw_cell, no lift), unlike
## Match-3's board of actual lifted cubes -- _gui_input() briefly copied
## Match-3's block_top_polygon() hit-testing anyway, which in Isometric
## tested against a cube's lifted top face that's never actually drawn
## here, so a click landed on the WRONG cell (you had to click above the
## square you actually wanted). Confirms clicking a cell's own flat centre
## now resolves to that exact cell.
func _test_isometric_click_uses_flat_cell_not_lifted_top() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, true)

	var captured := {"cell": Vector2i(-99, -99)}
	board.cell_clicked.connect(func(cell: Vector2i) -> void: captured["cell"] = cell)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = GridSkin.cell_center(3, 2, 52.0, true) + board.origin
	board._gui_input(event)
	_check("clicking a cell's own flat centre in Isometric selects that exact cell", captured["cell"] == Vector2i(3, 2))

	board.queue_free()


func _test_upgrade_cost_scales_with_level() -> void:
	var base := ArcadeTowerDefenseBoard.UPGRADE_BASE_COST
	_check("an upgrade's cost scales with the level being bought (1st, 2nd, 3rd)",
			ArcadeTowerDefenseBoard.upgrade_cost(0) == base
			and ArcadeTowerDefenseBoard.upgrade_cost(1) == base * 2
			and ArcadeTowerDefenseBoard.upgrade_cost(2) == base * 3)


func _test_tower_upgrades_cap_at_max_level_and_improve_stats() -> void:
	var board := ArcadeTowerDefenseBoard.new()
	add_child(board)
	board.setup(TEST_COLS, TEST_ROWS, 52.0, false)
	board.place_tower(Vector2i(0, 1), MELEE)
	var cell := Vector2i(0, 1)
	var tower: ArcadeTowerDefenseTower = board.towers[cell]
	var base_cooldown := board.effective_cooldown(tower)
	var base_attack := board.effective_attack(tower)

	for i in ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL:
		_check("SPEED upgrade %d/%d succeeds while under the cap" % [i + 1, ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL],
				board.upgrade_tower(cell, ArcadeTowerDefenseBoard.UpgradeTrack.SPEED))
	_check("one more SPEED upgrade is refused once maxed", not board.upgrade_tower(cell, ArcadeTowerDefenseBoard.UpgradeTrack.SPEED))
	_check("SPEED upgrades shrink the tower's effective cooldown", board.effective_cooldown(tower) < base_cooldown)

	for i in ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL:
		_check("POWER upgrade %d/%d succeeds while under the cap" % [i + 1, ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL],
				board.upgrade_tower(cell, ArcadeTowerDefenseBoard.UpgradeTrack.POWER))
	_check("one more POWER upgrade is refused once maxed", not board.upgrade_tower(cell, ArcadeTowerDefenseBoard.UpgradeTrack.POWER))
	_check("POWER upgrades grow the tower's effective attack", board.effective_attack(tower) > base_attack)
	_check("the 2 upgrade tracks are independent (SPEED maxed didn't touch POWER's own level)",
			tower.attack_speed_level == ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL and tower.attack_power_level == ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL)

	board.queue_free()


func _test_game_places_tower_and_spends_energy() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	var cost: int = ArcadeTowerDefenseBoard.TOWER_STATS[MELEE]["cost"]
	game._energy = cost
	game._on_cell_clicked(Vector2i(0, 1))
	_check("placing a tower spends exactly its energy cost", game._energy == 0 and game._board.towers.has(Vector2i(0, 1)))

	game._on_cell_clicked(Vector2i(0, 2))
	_check("placement is refused once energy runs out", not game._board.towers.has(Vector2i(0, 2)))

	game._energy = 100
	var path_cell: Vector2i = game._board.path[0]
	game._on_cell_clicked(path_cell)
	_check("placement on the path is refused regardless of energy", not game._board.towers.has(path_cell))

	game.queue_free()


func _test_game_process_spawns_over_time() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	_check("wave 1 starts with its full enemy count queued", game._spawns_left == ArcadeTowerDefense.BASE_ENEMIES)
	game._process(0.01)
	_check("the first tick spawns the wave's first enemy immediately", game._board.enemies.size() == 1 and game._spawns_left == ArcadeTowerDefense.BASE_ENEMIES - 1)
	game._process(ArcadeTowerDefense.SPAWN_INTERVAL)
	_check("waiting a full spawn interval spawns the next one", game._board.enemies.size() == 2)

	game.queue_free()


## Wave/win bookkeeping is exercised directly (mirrors ArcadeMatch3's own
## tests forcing _moves/_score rather than actually playing to the target
## score) -- the underlying combat mechanics (targeting/damage/cooldowns)
## are already covered board-side above.
func _test_game_wave_progression_and_win() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	var captured := {"reward": -1}
	game.cleared.connect(func(reward: int) -> void: captured["reward"] = reward)
	_check("starts on wave 1 with full lives and energy", game._wave == 0
			and game._lives == ArcadeTowerDefense.START_LIVES and game._energy == ArcadeTowerDefense.START_ENERGY)

	for i in range(ArcadeTowerDefense.WAVE_COUNT - 1):
		game._spawns_left = 0
		game._board.enemies.clear()
		game._on_wave_cleared()
	_check("clearing every wave but the last just advances, no reward yet",
			game._wave == ArcadeTowerDefense.WAVE_COUNT - 1 and captured["reward"] == -1)

	game._spawns_left = 0
	game._board.enemies.clear()
	game._on_wave_cleared()
	_check("clearing the FINAL wave emits cleared(REWARD)", captured["reward"] == ArcadeTowerDefense.REWARD)

	game.queue_free()


func _test_game_lose_flow() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	for i in range(ArcadeTowerDefense.START_LIVES):
		game._on_enemy_leaked()
	_check("losing every life shows the lose UI and stops accepting input", game._game_over and game._lose_box.visible)

	game._energy = 100
	game._on_cell_clicked(Vector2i(0, 1))
	_check("no placement lands once the game is over", not game._board.towers.has(Vector2i(0, 1)))

	game._new_game()
	_check("Reintentar resets lives/energy/wave and hides the lose UI", game._lives == ArcadeTowerDefense.START_LIVES
			and game._energy == ArcadeTowerDefense.START_ENERGY and game._wave == 0 and not game._lose_box.visible)

	game.queue_free()


func _test_game_tower_selection_and_upgrade_flow() -> void:
	var game := ArcadeTowerDefense.new(false)
	game.fast_forward = true
	add_child(game)

	var cell := Vector2i(0, 1)
	game._energy = 100
	game._on_cell_clicked(cell)  # buys a tower there (default _selected_type)
	_check("buying a tower doesn't leave it selected for upgrades", game._selected_cell == Vector2i(-1, -1))
	_check("...and its upgrade panel stays hidden", not game._upgrade_box.visible)

	game._on_cell_clicked(cell)  # clicking the tower itself this time
	_check("clicking a placed tower selects it instead of buying a new one", game._selected_cell == cell)
	_check("the upgrade panel shows once a tower is selected", game._upgrade_box.visible)

	var tower: ArcadeTowerDefenseTower = game._board.towers[cell]
	game._energy = ArcadeTowerDefenseBoard.upgrade_cost(0)
	game._on_upgrade_pressed(ArcadeTowerDefenseBoard.UpgradeTrack.SPEED)
	_check("upgrading spends exactly its cost and levels up that track", game._energy == 0 and tower.attack_speed_level == 1)

	game._on_upgrade_pressed(ArcadeTowerDefenseBoard.UpgradeTrack.POWER)
	_check("upgrading is refused without enough energy left", tower.attack_power_level == 0)

	game._select_placed_tower(Vector2i(-1, -1))
	_check("deselecting hides the upgrade panel again", not game._upgrade_box.visible)

	game.queue_free()


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_tower_defense"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real tower-defense minigame, not the placeholder",
			launcher != null and launcher.content is ArcadeTowerDefense)
	_check("it picks up the top-down world's own (non-isometric) shape", not launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
