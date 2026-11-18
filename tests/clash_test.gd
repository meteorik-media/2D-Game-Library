extends Node
## Phase 8 minigame (minigame_id "clash", shown as "High Value Target"):
## Troop/TroopDb lookups (including the deploy palette excluding the tower
## entry), ArcadeClashBoard's open-battlefield rules -- terrain (water
## strip, each side's own safe zone AND own half), deploy validity scoped
## to a troop/building's own domain-matched terrain across its whole half
## (not just the safe zone -- deploying a water-exclusive unit like
## Barcaza on dry land used to leave it stuck forever), move-tower
## validity staying scoped to just the safe zone, BFS pathfinding scoped
## to a troop's own domain (land never crosses water, water never leaves
## it, amphibious crosses both, flying ignores terrain AND buildings),
## engaging/combat once something's in range, a building's own lifespan
## expiring regardless of HP, a building blocking pathfinding and being a
## valid target (aggro stealing), a 0-attack shield never actually landing
## a hit, an artillery card's instant AOE (hits either side's troops/
## buildings, never a tower, no deploy-zone restriction at all), the
## isometric click-resolves-the-right-cell regression -- and ArcadeClash's
## energy regen/cap, the AI's real-time buying (troop-first so it never
## strands a domain-restricted unit), deploy/move-tower/artillery-cast
## rules, and the tower-destroyed win/lose/Reintentar flow. Also confirms
## PlacedObject->MinigameLauncher opens the real minigame (not the
## placeholder) with the launching world's own shape.
##   <godot> --headless res://tests/clash_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _ready() -> void:
	_test_troop_db_lookup_and_deployable_excludes_the_tower()
	_test_setup_spawns_one_tower_per_side_and_matches_troop_stats()
	_test_terrain_helpers()
	_test_deploy_validity()
	_test_deploy_validity_is_scoped_to_domain_matched_terrain()
	_test_move_tower()
	_test_land_path_never_crosses_water()
	_test_water_path_never_leaves_water()
	_test_amphibious_path_crosses_water_directly()
	_test_flying_ignores_terrain_entirely()
	_test_troop_walks_toward_the_enemy_tower()
	_test_engaging_freezes_movement_and_the_stronger_kills_the_weaker()
	_test_building_self_destructs_after_its_lifespan()
	_test_building_blocks_pathfinding()
	_test_turret_building_attacks_but_shield_never_does()
	_test_artillery_hits_everything_but_towers_within_its_radius()
	_test_isometric_click_resolves_the_clicked_cell()
	_test_game_deploying_spends_energy_and_requires_a_selection()
	_test_game_can_deploy_across_its_whole_half_but_not_the_enemys()
	_test_game_refuses_domain_mismatched_deploys()
	_test_game_casts_artillery_with_no_deploy_zone_restriction()
	_test_game_move_tower_action()
	_test_game_energy_regenerates_over_time_and_caps_at_max()
	_test_game_ai_buys_something_once_it_can_afford_it()
	_test_game_tower_destroyed_win_flow()
	_test_game_own_tower_destroyed_lose_flow_and_retry_resets()
	_test_guard_troop_holds_its_cell_but_still_fights()
	_test_game_guard_toggle_arms_one_deploy_and_is_exclusive_with_move_tower()
	_test_game_ai_posts_a_guard_near_its_own_tower()
	await _test_launcher_uses_world_shape()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_troop_db_lookup_and_deployable_excludes_the_tower() -> void:
	var lancero := TroopDb.get_troop(&"lancero")
	_check("a known id resolves to the matching troop", lancero != null and lancero.id == &"lancero" and lancero.cost == 4)
	_check("an unknown id resolves to null", TroopDb.get_troop(&"nonexistent") == null)

	var deployable := TroopDb.deployable()
	var has_tower := false
	for t in deployable:
		if t.kind == &"tower":
			has_tower = true
	_check("the deploy palette never includes the tower entry",
			not has_tower and deployable.size() == TroopDb.ALL.size() - 1)


func _test_setup_spawns_one_tower_per_side_and_matches_troop_stats() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)
	_check("setup() spawns exactly one tower per side automatically",
			board.count(true, &"tower") == 1 and board.count(false, &"tower") == 1)

	var troop := TroopDb.get_troop(&"lancero")
	var unit := board.spawn_player_unit(Vector2i(0, 15), troop)
	_check("a spawned unit's Battler matches its troop's own stats",
			unit.battler.max_hp == troop.hp and unit.battler.attack == troop.attack and unit.battler.defense == troop.defense)
	_check("it starts exactly at the cell it was deployed to", unit.cell == Vector2i(0, 15))

	board.queue_free()


func _test_terrain_helpers() -> void:
	_check("cols 2-3 in the middle rows are water", ArcadeClashBoard.is_water(Vector2i(2, 8)) and ArcadeClashBoard.is_water(Vector2i(3, 8)))
	_check("the same columns are NOT water inside either safe zone", not ArcadeClashBoard.is_water(Vector2i(2, 1)) and not ArcadeClashBoard.is_water(Vector2i(2, 14)))
	_check("cols 0/1/4/5 in the middle rows are never water", not ArcadeClashBoard.is_water(Vector2i(0, 8)) and not ArcadeClashBoard.is_water(Vector2i(5, 8)))
	_check("the bottom 4 rows are the player's own safe zone", ArcadeClashBoard.is_player_safe_zone(Vector2i(0, 12)) and ArcadeClashBoard.is_player_safe_zone(Vector2i(0, 15)))
	_check("the top 4 rows are the enemy's own safe zone", ArcadeClashBoard.is_enemy_safe_zone(Vector2i(0, 0)) and ArcadeClashBoard.is_enemy_safe_zone(Vector2i(0, 3)))
	_check("the open contested rows belong to neither safe zone", not ArcadeClashBoard.is_player_safe_zone(Vector2i(0, 8)) and not ArcadeClashBoard.is_enemy_safe_zone(Vector2i(0, 8)))
	_check("row 8 (top of the contested zone) is already the player's own half", ArcadeClashBoard.is_player_half(Vector2i(0, 8)) and not ArcadeClashBoard.is_enemy_half(Vector2i(0, 8)))
	_check("row 7 is already the enemy's own half instead", ArcadeClashBoard.is_enemy_half(Vector2i(0, 7)) and not ArcadeClashBoard.is_player_half(Vector2i(0, 7)))


func _test_deploy_validity() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	_check("a cell in the player's own safe zone is valid for the player", board.is_valid_deploy_cell(Vector2i(0, 15), true))
	_check("a cell in the enemy's safe zone is NOT valid for the player", not board.is_valid_deploy_cell(Vector2i(0, 0), true))
	_check("a troop/building may deploy anywhere in its own HALF now, not just the safe zone",
			board.is_valid_deploy_cell(Vector2i(0, 8), true) and not board.is_valid_deploy_cell(Vector2i(0, 8), false))
	_check("...but the OTHER side's half is still completely off-limits",
			not board.is_valid_deploy_cell(Vector2i(0, 7), true) and board.is_valid_deploy_cell(Vector2i(0, 7), false))
	_check("a cell already holding the tower is never valid", not board.is_valid_deploy_cell(board.player_tower.cell, true))

	board.queue_free()


func _test_deploy_validity_is_scoped_to_domain_matched_terrain() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	_check("a land-domain troop refuses a water cell even inside its own half",
			not board.is_valid_deploy_cell(Vector2i(2, 9), true, &"land"))
	_check("a water-domain troop refuses dry land -- exactly what left Barcaza stuck in place forever",
			not board.is_valid_deploy_cell(Vector2i(0, 9), true, &"water"))
	_check("...but a water-domain troop deploys fine directly onto an actual water cell",
			board.is_valid_deploy_cell(Vector2i(2, 9), true, &"water"))
	_check("amphibious doesn't care about terrain at all", board.is_valid_deploy_cell(Vector2i(2, 9), true, &"amphibious"))

	board.queue_free()


func _test_move_tower() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var target := Vector2i(4, 13)
	_check("move_tower succeeds into an empty cell of the same safe zone", board.move_tower(true, target))
	_check("the tower's own cell actually updated", board.player_tower.cell == target)
	_check("move_tower refuses a cell outside that side's own safe zone", not board.move_tower(true, Vector2i(4, 8)))

	board.queue_free()


func _test_land_path_never_crosses_water() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var path := board._find_path(Vector2i(0, 6), Vector2i(5, 6), &"land")
	var crosses_water := false
	for cell in path:
		if ArcadeClashBoard.is_water(cell):
			crosses_water = true
	_check("a land path from one side of the water strip to the other detours around it entirely",
			not path.is_empty() and not crosses_water)

	board.queue_free()


func _test_water_path_never_leaves_water() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var path := board._find_path(Vector2i(2, 4), Vector2i(3, 11), &"water")
	var all_water := true
	for cell in path:
		if not ArcadeClashBoard.is_water(cell):
			all_water = false
	_check("a water-exclusive path only ever uses water cells", not path.is_empty() and all_water)

	board.queue_free()


func _test_amphibious_path_crosses_water_directly() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var path := board._find_path(Vector2i(0, 6), Vector2i(5, 6), &"amphibious")
	_check("an amphibious unit's path is the short way straight across, not detouring around the water",
			path.size() == 5)

	board.queue_free()


func _test_flying_ignores_terrain_entirely() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var flyer := board.spawn_player_unit(Vector2i(2, 6), TroopDb.get_troop(&"volador"))  # (2,6) is a water cell
	_check("a flyer can be deployed sitting right on a water cell -- terrain never applies to it",
			ArcadeClashBoard.is_water(flyer.cell))
	board.enemy_tower.cell = Vector2i(3, 5)  # also water, right next to it
	board.tick(0.1)
	_check("it keeps moving fine entirely within the water band, no detour/BFS involved",
			flyer.cell_pos != Vector2(2, 6))

	board.queue_free()


func _test_troop_walks_toward_the_enemy_tower() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var unit := board.spawn_player_unit(Vector2i(0, 15), TroopDb.get_troop(&"espadachin"))
	var start := unit.cell_pos
	for i in 20:
		board.tick(0.2)
	_check("with nothing in range, a troop keeps walking toward the enemy tower on its own",
			unit.cell_pos.distance_to(start) > 0.0)

	board.queue_free()


## gigante (atk 5, def 3, hp 16) vs. explorador (atk 2, def 0, hp 3), placed
## on the same cell (distance 0, already in range) -- the player's own pass
## resolves first within a tick (see ArcadeClashBoard.tick()), so the
## weaker enemy dies before it ever gets a turn to hit back this same tick
## (same "acts first" shape every other minigame's own turn/tick order has
## here -- utterly imperceptible at real framerates).
func _test_engaging_freezes_movement_and_the_stronger_kills_the_weaker() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var p := board.spawn_player_unit(Vector2i(3, 8), TroopDb.get_troop(&"gigante"))
	var e := board.spawn_enemy_unit(Vector2i(3, 8), TroopDb.get_troop(&"explorador"))

	board.tick(0.05)
	_check("engaging freezes the surviving unit's cell instead of advancing", p.cell_pos == Vector2(3, 8))
	_check("the weaker unit dies in one hit and is removed from the board", board.count(false, &"troop") == 0)
	_check("the stronger unit takes no damage back -- the weaker one never got a turn this tick",
			p.battler.hp == p.battler.max_hp)

	board.queue_free()


func _test_building_self_destructs_after_its_lifespan() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var shield := TroopDb.get_troop(&"escudo")
	board.spawn_player_unit(Vector2i(0, 15), shield)
	board.tick(shield.lifespan - 0.1)
	_check("a building survives right up until its own lifespan elapses", board.count(true, &"building") == 1)
	board.tick(0.2)
	_check("...and self-destructs once it does, regardless of remaining HP", board.count(true, &"building") == 0)

	board.queue_free()


func _test_building_blocks_pathfinding() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var wall_cell := Vector2i(0, 6)
	_check("(0,6) starts passable for a land unit", board._is_passable(wall_cell, &"land"))
	board.spawn_enemy_unit(wall_cell, TroopDb.get_troop(&"escudo"))
	_check("a building sitting there makes it impassable for a land unit", not board._is_passable(wall_cell, &"land"))

	board.queue_free()


func _test_turret_building_attacks_but_shield_never_does() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	board.spawn_player_unit(Vector2i(3, 8), TroopDb.get_troop(&"torreta"))
	var target1 := board.spawn_enemy_unit(Vector2i(3, 8), TroopDb.get_troop(&"explorador"))
	board.tick(0.05)
	_check("a turret building damages whatever's in range", target1.battler.hp < target1.battler.max_hp)

	board.spawn_player_unit(Vector2i(4, 8), TroopDb.get_troop(&"escudo"))
	var target2 := board.spawn_enemy_unit(Vector2i(4, 8), TroopDb.get_troop(&"explorador"))
	board.tick(0.05)
	_check("a 0-attack shield building never actually lands a hit even with an enemy right on top of it",
			target2.battler.hp == target2.battler.max_hp)

	board.queue_free()


func _test_artillery_hits_everything_but_towers_within_its_radius() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var friendly := board.spawn_player_unit(Vector2i(2, 8), TroopDb.get_troop(&"explorador"))
	var enemy := board.spawn_enemy_unit(Vector2i(3, 8), TroopDb.get_troop(&"explorador"))
	var far := board.spawn_enemy_unit(Vector2i(5, 0), TroopDb.get_troop(&"explorador"))

	board.cast_artillery(Vector2i(2, 8), 2, 1.5)
	_check("artillery damages a friendly troop right at its center", friendly.battler.hp == friendly.battler.max_hp - 2)
	_check("...and an enemy one within its radius too -- it doesn't care whose side anyone's on",
			enemy.battler.hp == enemy.battler.max_hp - 2)
	_check("...but leaves anything outside its radius completely untouched", far.battler.hp == far.battler.max_hp)

	board.cast_artillery(board.player_tower.cell, 999, 5.0)
	_check("a tower is never affected by artillery, even sitting right on top of it and taking lethal damage",
			not board.player_tower.battler.is_dead())

	board.spawn_enemy_unit(Vector2i(4, 2), TroopDb.get_troop(&"explorador"))  # a third enemy troop, `victim`
	board.cast_artillery(Vector2i(4, 2), 999, 1.0)
	_check("lethal artillery damage kills and removes the unit from the board", board.count(false, &"troop") == 2)  # `enemy` and `far` remain, `victim` doesn't

	board.queue_free()


## Regression, same lesson as every other board here: a click resolves to
## the exact cell it landed on.
func _test_isometric_click_resolves_the_clicked_cell() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, true)

	var captured := {"cell": Vector2i(-99, -99)}
	board.cell_clicked.connect(func(cell: Vector2i) -> void: captured["cell"] = cell)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = GridSkin.cell_center(2, 3, 20.0, true) + board.origin
	board._gui_input(event)
	_check("clicking a cell in Isometric resolves the right cell", captured["cell"] == Vector2i(2, 3))

	board.queue_free()


func _test_game_deploying_spends_energy_and_requires_a_selection() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	var troop := TroopDb.deployable()[0]
	game._player_energy = 10

	game._on_cell_clicked(Vector2i(0, 15))
	_check("clicking a cell with nothing selected places nothing", game._board.count(true, &"troop") == 0)

	game._selected_troop_index = 0
	game._on_cell_clicked(Vector2i(0, 15))
	_check("deploying the selected troop spends its cost and adds a unit at that cell",
			game._player_energy == 10 - troop.cost and game._board.count(true, &"troop") == 1)

	game.queue_free()


func _test_game_can_deploy_across_its_whole_half_but_not_the_enemys() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)

	game._player_energy = 10
	game._selected_troop_index = 0  # explorador -- a land troop
	game._on_cell_clicked(Vector2i(0, 8))  # the open contested zone -- but still the player's own half
	_check("deploying anywhere across your own half now works, not just the safe zone", game._board.count(true, &"troop") == 1)

	game._on_cell_clicked(Vector2i(0, 0))  # the enemy's own half
	_check("deploying into the enemy's half is still refused", game._board.count(true, &"troop") == 1)

	game._player_energy = 0
	game._on_cell_clicked(Vector2i(0, 15))
	_check("not enough energy also refuses to deploy", game._board.count(true, &"troop") == 1)

	game.queue_free()


func _test_game_refuses_domain_mismatched_deploys() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	game._player_energy = 10

	var deployable := TroopDb.deployable()
	var barcaza_index := -1
	for i in deployable.size():
		if deployable[i].id == &"barcaza":
			barcaza_index = i
	game._selected_troop_index = barcaza_index

	game._on_cell_clicked(Vector2i(0, 15))  # dry land, still the player's own half
	_check("Barcaza refuses to deploy on dry land -- exactly the stuck-forever bug this fixes",
			game._board.count(true, &"troop") == 0)

	game._on_cell_clicked(Vector2i(2, 9))  # actual water, still the player's own half
	_check("...but deploys fine directly onto water", game._board.count(true, &"troop") == 1)

	game.queue_free()


func _test_game_casts_artillery_with_no_deploy_zone_restriction() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	game._player_energy = 10

	var deployable := TroopDb.deployable()
	var bombardeo_index := -1
	for i in deployable.size():
		if deployable[i].id == &"bombardeo":
			bombardeo_index = i
	var bombardeo := deployable[bombardeo_index]

	var target := game._board.spawn_enemy_unit(Vector2i(3, 3), TroopDb.get_troop(&"explorador"))  # deep in the enemy's own half
	game._selected_troop_index = bombardeo_index
	game._on_cell_clicked(target.cell)  # a spell can target anywhere, unlike deploying a unit
	_check("casting artillery spends its own cost", game._player_energy == 10 - bombardeo.cost)
	_check("...and damages the target even deep inside the enemy's own half", target.battler.hp < target.battler.max_hp)
	_check("artillery never spawns a unit of its own",
			game._board.count(true, &"troop") == 0 and game._board.count(true, &"building") == 0)

	game.queue_free()


func _test_game_move_tower_action() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	game._player_energy = 10

	game._move_tower_armed = true
	var target := Vector2i(4, 13)
	game._on_cell_clicked(target)
	_check("the move-tower action relocates the tower and spends its own cost",
			game._board.player_tower.cell == target and game._player_energy == 10 - ArcadeClash.MOVE_TOWER_COST)

	game.queue_free()


func _test_game_energy_regenerates_over_time_and_caps_at_max() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)

	_check("starts at ENERGY_START for both sides",
			game._player_energy == ArcadeClash.ENERGY_START and game._enemy_energy == ArcadeClash.ENERGY_START)
	game._process(ArcadeClash.ENERGY_REGEN_INTERVAL)
	_check("a full regen interval grants +1 energy to both sides, on its own clock",
			game._player_energy == ArcadeClash.ENERGY_START + 1 and game._enemy_energy == ArcadeClash.ENERGY_START + 1)

	game._player_energy = ArcadeClash.ENERGY_MAX
	game._enemy_energy = ArcadeClash.ENERGY_MAX
	game._ai_timer = 999.0  # keep the AI from spending the enemy's energy mid-check
	game._process(ArcadeClash.ENERGY_REGEN_INTERVAL)
	_check("energy never exceeds ENERGY_MAX",
			game._player_energy == ArcadeClash.ENERGY_MAX and game._enemy_energy == ArcadeClash.ENERGY_MAX)

	game.queue_free()


func _test_game_ai_buys_something_once_it_can_afford_it() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)

	game._enemy_energy = 0
	game._ai_timer = 0.0
	game._process(0.01)
	_check("the AI buys nothing with 0 energy even when its decision timer is due",
			game._board.count(false, &"troop") + game._board.count(false, &"building") == 0)

	game._enemy_energy = ArcadeClash.ENERGY_MAX
	game._ai_timer = 0.0
	game._process(0.01)
	var total := game._board.count(false, &"troop") + game._board.count(false, &"building")
	_check("the AI deploys exactly one deployable once its decision timer is due and it can afford at least one", total == 1)

	game.queue_free()


func _test_game_tower_destroyed_win_flow() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	var captured := {"reward": -1}
	game.cleared.connect(func(reward: int) -> void: captured["reward"] = reward)

	game._on_tower_destroyed(false)  # the enemy's own tower falling
	_check("destroying the enemy tower emits cleared(REWARD) and shows victory",
			captured["reward"] == ArcadeClash.REWARD and game._victory)

	game.queue_free()


func _test_game_own_tower_destroyed_lose_flow_and_retry_resets() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)

	game._on_tower_destroyed(true)  # the player's own tower falling
	_check("the player's own tower being destroyed shows the lose UI and stops accepting input",
			game._game_over and game._lose_box.visible)

	game._new_game()
	_check("Reintentar rebuilds a fresh tower per side and resets energy",
			game._board.count(true, &"tower") == 1 and game._board.count(false, &"tower") == 1
			and game._player_energy == ArcadeClash.ENERGY_START
			and not game._game_over and not game._lose_box.visible)

	game.queue_free()


func _test_guard_troop_holds_its_cell_but_still_fights() -> void:
	var board := ArcadeClashBoard.new()
	add_child(board)
	board.setup(20.0, false)

	var guard := board.spawn_player_unit(Vector2i(0, 15), TroopDb.get_troop(&"espadachin"), true)
	var walker := board.spawn_player_unit(Vector2i(5, 15), TroopDb.get_troop(&"espadachin"))
	var start := guard.cell_pos
	for i in 20:
		board.tick(0.2)
	_check("a guard-mode troop never leaves its deploy cell", guard.cell_pos == start)
	_check("...while a normal troop beside it does march on", walker.cell_pos != Vector2(5, 15))
	_check("a guard only counts for the AI check while near the given point",
			board.count_guards_near(true, Vector2(start), 1.0) == 1 and board.count_guards_near(false, Vector2(start), 1.0) == 0)

	var intruder := board.spawn_enemy_unit(Vector2i(0, 15), TroopDb.get_troop(&"explorador"))
	board.tick(0.05)
	_check("a guard fights an enemy that wanders into its range", intruder.battler.hp < intruder.battler.max_hp or board.count(false, &"troop") == 0)
	_check("...and still never moves while doing it", guard.cell_pos == start)

	var shield := board.spawn_player_unit(Vector2i(1, 15), TroopDb.get_troop(&"escudo"), true)
	_check("guard mode is ignored for non-troops (a building keeps its own rules)", not shield.guarding)

	board.queue_free()


func _test_game_guard_toggle_arms_one_deploy_and_is_exclusive_with_move_tower() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)
	game._player_energy = 10

	game._guard_button.button_pressed = true
	game._toggle_guard()
	game._select_troop(TroopDb.deployable().find(TroopDb.get_troop(&"espadachin")))
	_check("selecting a troop leaves Guardia armed (orthogonal)", game._guard_armed)
	game._on_cell_clicked(Vector2i(0, 14))
	var deployed: ArcadeClashUnit = game._board._occupant_at(Vector2i(0, 14))
	var guards: int = game._board.count_guards_near(true, Vector2(0, 14), 0.5)
	_check("the armed deploy spawns a guarding troop", guards == 1)
	_check("...and Guardia disarms itself after that one deploy", not game._guard_armed and not game._guard_button.button_pressed)
	_check("(troops never occupy a cell, so no occupant)", deployed == null)

	game._on_cell_clicked(Vector2i(1, 14))
	_check("the next deploy is a normal attacker again", game._board.count_guards_near(true, Vector2(1, 14), 0.5) == 0)

	game._guard_button.button_pressed = true
	game._toggle_guard()
	game._move_tower_button.button_pressed = true
	game._toggle_move_tower()
	_check("arming Mover Torre disarms Guardia", game._move_tower_armed and not game._guard_armed)
	game._guard_button.button_pressed = true
	game._toggle_guard()
	_check("...and arming Guardia disarms Mover Torre", game._guard_armed and not game._move_tower_armed)

	game.queue_free()


func _test_game_ai_posts_a_guard_near_its_own_tower() -> void:
	var game := ArcadeClash.new(false)
	game.fast_forward = true
	add_child(game)

	var tower_pos := Vector2(game._board.enemy_tower.cell)
	_check("the AI starts with no defenders", game._board.count_guards_near(false, tower_pos, ArcadeClash.AI_GUARD_RADIUS) == 0)
	game._enemy_energy = ArcadeClash.ENERGY_MAX
	game._ai_timer = 0.0
	game._process(0.01)
	_check("its first purchase is a guard posted near its own tower",
			game._board.count_guards_near(false, tower_pos, ArcadeClash.AI_GUARD_RADIUS) == 1)

	game._enemy_energy = ArcadeClash.ENERGY_MAX
	game._ai_timer = 0.0
	game._process(0.01)
	_check("...and a second one right after", game._board.count_guards_near(false, tower_pos, ArcadeClash.AI_GUARD_RADIUS) == ArcadeClash.AI_GUARDS_WANTED)

	game.queue_free()


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_clash"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real clash minigame, not the placeholder",
			launcher != null and launcher.content is ArcadeClash)
	_check("it picks up the top-down world's own (non-isometric) shape", not launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
