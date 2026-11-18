extends Node
## Phase 7 minigame (minigame_id "card_battler"): Card/CardDb lookups
## (including the melee/ranged/healer unit_type split), ArcadeCardBattlerBoard's
## 3-depth-per-side lane combat resolution (frontmost tanking, mid-round
## target cascading when the frontmost dies, ranged parity with melee,
## healers scoped to their own lane, unblocked units hitting life directly),
## and ArcadeCardBattler's hand/energy/turn bookkeeping (including the
## opening coin flip, the genuinely alternating turns, the growing per-turn
## energy schedule, and the AI's depth-preference-by-type placement) and
## win/lose flow. Also confirms PlacedObject->MinigameLauncher
## opens the real minigame (not the placeholder) with the launching world's
## own shape.
##   <godot> --headless res://tests/card_battler_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _ready() -> void:
	_test_card_db_lookup()
	_test_card_unit_types()
	_test_placed_unit_battler_matches_its_card()
	_test_lane_bounds_checks()
	_test_front_line_trade_damage_and_weaker_dies()
	_test_only_enemy_present_hits_player_life_directly()
	_test_only_player_present_hits_enemy_life_directly()
	_test_empty_lane_does_nothing()
	_test_ranged_targets_the_enemy_frontmost_same_as_melee()
	_test_cascading_target_within_one_sides_own_turn()
	_test_healer_heals_only_its_own_lane()
	_test_isometric_click_resolves_correct_lane_depth_and_side()
	_test_game_initial_state()
	_test_preferred_depth_by_unit_type()
	_test_placing_a_card_spends_energy_and_occupies_the_chosen_depth()
	_test_cannot_place_on_opponents_side_or_without_selection_or_on_occupied_slot()
	_test_ai_never_overspends_its_own_energy()
	_test_energy_grows_by_an_increasing_amount_each_turn()
	_test_catch_up_bonus_only_applies_once()
	_test_end_turn_win_flow()
	_test_end_turn_lose_flow_and_retry_resets()
	await _test_launcher_uses_world_shape()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_card_db_lookup() -> void:
	var recruit := CardDb.get_card(&"recruit")
	_check("a known id resolves to the matching card", recruit != null and recruit.id == &"recruit" and recruit.attack == 2)
	_check("an unknown id resolves to null", CardDb.get_card(&"nonexistent") == null)


func _test_card_unit_types() -> void:
	_check("an old card with no explicit type defaults to melee", CardDb.get_card(&"recruit").unit_type == &"melee")
	_check("archer is ranged", CardDb.get_card(&"archer").unit_type == &"ranged")
	_check("ballistera is ranged", CardDb.get_card(&"ballistera").unit_type == &"ranged")
	_check("medico is a healer", CardDb.get_card(&"medico").unit_type == &"healer")


func _test_placed_unit_battler_matches_its_card() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	var card := CardDb.get_card(&"shieldbearer")
	board.place_player_unit(2, ArcadeCardBattlerBoard.DEPTH_FRONT, card)
	var unit: ArcadeCardBattlerUnit = board._lanes[2]["player"][ArcadeCardBattlerBoard.DEPTH_FRONT]
	_check("a spawned unit's Battler matches its card's own stats",
			unit.battler.max_hp == card.hp and unit.battler.attack == card.attack and unit.battler.defense == card.defense)

	board.queue_free()


func _test_lane_bounds_checks() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	_check("an out-of-range lane or depth index is never considered occupied",
			not board.has_player_unit(-1, 0) and not board.has_player_unit(3, 0)
			and not board.has_player_unit(0, -1) and not board.has_player_unit(0, 3)
			and not board.has_enemy_unit(-1, 0) and not board.has_enemy_unit(3, 0))

	board.queue_free()


## recruit (atk 2, def 0, hp 4) vs. archer (atk 4, def 0, hp 3), both up
## front: turns alternate now, so the player's turn resolves first (archer
## takes 2 into 3 hp, survives with 1 left), then the enemy's own turn
## resolves (archer's now-1-hp counterattack still lands its full 4 into
## recruit's 4 hp, killing it) -- neither side's LIFE total takes any of it,
## since both hits landed on units.
func _test_front_line_trade_damage_and_weaker_dies() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	board.place_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"recruit"))
	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"archer"))

	var to_enemy := board.resolve_side(true)
	var to_player := board.resolve_side(false)
	_check("a mutual front-line fight (across both sides' own turns) deals no unblocked damage to either life total",
			to_player == 0 and to_enemy == 0)
	_check("the weaker unit dies and is removed from its slot", not board.has_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))
	_check("the stronger unit survives in place", board.has_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))

	board.queue_free()


func _test_only_enemy_present_hits_player_life_directly() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	board.place_enemy_unit(1, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"knight"))  # attack 5

	var to_player := board.resolve_side(false)
	_check("an unblocked enemy deals its attack straight to the player's life", to_player == 5)
	_check("...and stays on the board, still holding its slot", board.has_enemy_unit(1, ArcadeCardBattlerBoard.DEPTH_FRONT))

	board.queue_free()


func _test_only_player_present_hits_enemy_life_directly() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	board.place_player_unit(1, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"champion"))  # attack 7

	var to_enemy := board.resolve_side(true)
	_check("an unblocked player unit deals its attack straight to the enemy's life", to_enemy == 7)
	_check("...and stays on the board, still holding its slot", board.has_player_unit(1, ArcadeCardBattlerBoard.DEPTH_FRONT))

	board.queue_free()


func _test_empty_lane_does_nothing() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	_check("no units anywhere means no damage to either side",
			board.resolve_side(true) == 0 and board.resolve_side(false) == 0)

	board.queue_free()


## A ranged unit's attack lands on the same target a melee unit would (the
## enemy lane's frontmost) -- the type only changes the card's own stat
## shape/animation/AI placement preference, not who it hits -- always the
## frontmost, by design.
func _test_ranged_targets_the_enemy_frontmost_same_as_melee() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"shieldbearer"))  # def 4, hp 10
	board.place_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"archer"))  # ranged, attack 4

	board.resolve_side(true)
	var shieldbearer: ArcadeCardBattlerUnit = board._lanes[0]["enemy"][ArcadeCardBattlerBoard.DEPTH_FRONT]
	_check("a ranged unit deals damage to the enemy's frontmost exactly like melee would",
			shieldbearer.battler.hp == shieldbearer.battler.max_hp - maxi(1, 4 - shieldbearer.battler.defense))

	board.queue_free()


## champion (front, atk 7) kills the enemy's weak recruit (hp 4) before
## squire (mid, atk 2) even acts -- both are on the PLAYER's own turn, so
## squire's own hit then cascades onto whichever enemy unit is frontmost
## NOW (knight, mid, hp 8, def 2), not onto the already-dead recruit. Since
## turns genuinely alternate, the enemy side hasn't acted at all yet -- its
## knight only ever took squire's hit, and champion/squire are both still at
## full hp, since the enemy's own turn hasn't happened.
func _test_cascading_target_within_one_sides_own_turn() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)
	board.place_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"champion"))  # atk 7, def 3, hp 12
	board.place_player_unit(0, ArcadeCardBattlerBoard.DEPTH_MID, CardDb.get_card(&"squire"))  # atk 2, def 2, hp 6
	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"recruit"))  # atk 2, def 0, hp 4
	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_MID, CardDb.get_card(&"knight"))  # atk 5, def 2, hp 8

	var to_enemy := board.resolve_side(true)
	_check("the player's front kills the weaker enemy front within its own turn",
			not board.has_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))
	var knight: ArcadeCardBattlerUnit = board._lanes[0]["enemy"][ArcadeCardBattlerBoard.DEPTH_MID]
	_check("the player's mid unit's hit cascades onto the new frontmost instead of the corpse", knight.battler.hp == 8 - 1)
	var champion: ArcadeCardBattlerUnit = board._lanes[0]["player"][ArcadeCardBattlerBoard.DEPTH_FRONT]
	var squire: ArcadeCardBattlerUnit = board._lanes[0]["player"][ArcadeCardBattlerBoard.DEPTH_MID]
	_check("neither player unit has taken any damage back -- the enemy's own turn hasn't happened yet",
			champion.battler.hp == champion.battler.max_hp and squire.battler.hp == squire.battler.max_hp)
	_check("no unblocked life damage happened -- everything landed on a unit", to_enemy == 0)

	board.queue_free()


## A healer only reaches its OWN lane's allies, never a different one, by
## design -- even though both lanes have a wounded ally here.
func _test_healer_heals_only_its_own_lane() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, false)

	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_BACK, CardDb.get_card(&"recruit"))
	var healed_ally: ArcadeCardBattlerUnit = board._lanes[0]["enemy"][ArcadeCardBattlerBoard.DEPTH_BACK]
	healed_ally.battler.take_damage(2)  # 2 / 4 hp
	board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_MID, CardDb.get_card(&"medico"))  # heal power 3

	board.place_enemy_unit(1, ArcadeCardBattlerBoard.DEPTH_BACK, CardDb.get_card(&"recruit"))
	var untouched_ally: ArcadeCardBattlerUnit = board._lanes[1]["enemy"][ArcadeCardBattlerBoard.DEPTH_BACK]
	untouched_ally.battler.take_damage(2)  # also wounded, but no healer shares its lane

	board.resolve_side(false)
	_check("a healer's heal reaches its own lane's wounded ally (capped at max hp)", healed_ally.battler.hp == 4)
	_check("...but never a different lane's ally, even one that's also wounded", untouched_ally.battler.hp == 2)

	board.queue_free()


## Regression, same lesson as ArcadeTowerDefenseBoard's own isometric click
## test: confirms a click resolves to the exact lane/depth/side it landed on.
func _test_isometric_click_resolves_correct_lane_depth_and_side() -> void:
	var board := ArcadeCardBattlerBoard.new()
	add_child(board)
	board.setup(3, 60.0, true)

	var captured := {"lane": -1, "depth": -1, "is_player": false}
	board.lane_clicked.connect(func(lane: int, depth: int, is_player_row: bool) -> void:
		captured["lane"] = lane
		captured["depth"] = depth
		captured["is_player"] = is_player_row)

	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	var row := ArcadeCardBattlerBoard.row_for(true, ArcadeCardBattlerBoard.DEPTH_MID)
	event.position = GridSkin.cell_center(1, row, 60.0, true) + board.origin
	board._gui_input(event)
	_check("clicking the player's own mid slot in Isometric resolves the right lane, depth, and side",
			captured["lane"] == 1 and captured["depth"] == ArcadeCardBattlerBoard.DEPTH_MID and captured["is_player"])

	board.queue_free()


## Who wins the opening coin flip is random, so neither side always gets
## the same edge -- but by the time _new_game() returns it's always
## the player's turn again, and always the player's OWN turn 1 (turn counts
## are per-side now, not a shared global one): if the enemy won the flip,
## its whole first turn (place + attack) already ran for real and handed
## back on its own (see _start_enemy_turn()), which can genuinely land an
## unblocked hit straight on the player's life (the board starts empty on
## both sides) -- so only the ENEMY's life is guaranteed untouched (the
## player hasn't had a turn to attack it yet either way). Energy on that
## first turn is either 3 (the player won the flip, no catch-up) or 4 (the
## enemy won it, so the player gets the one-time +1 catch-up -- see the
## class doc).
func _test_game_initial_state() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	_check("starts with the enemy's life untouched, a full hand, and it's the player's own turn 1",
			game._enemy_life == ArcadeCardBattler.LIFE_START
			and game._player_life <= ArcadeCardBattler.LIFE_START
			and game._player_turn
			and game._player_turn_number == 1
			and game._player_hand.size() == ArcadeCardBattler.HAND_SIZE)
	_check("energy is 3 (won the flip) or 4 (lost it, one-time catch-up) depending on the coin flip",
			game._energy == 3 or game._energy == 4)

	game.queue_free()


func _test_preferred_depth_by_unit_type() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	_check("melee prefers the front", game._preferred_depth(&"melee") == ArcadeCardBattlerBoard.DEPTH_FRONT)
	_check("ranged prefers the middle", game._preferred_depth(&"ranged") == ArcadeCardBattlerBoard.DEPTH_MID)
	_check("healer prefers the back", game._preferred_depth(&"healer") == ArcadeCardBattlerBoard.DEPTH_BACK)

	game.queue_free()


func _test_placing_a_card_spends_energy_and_occupies_the_chosen_depth() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	game._player_turn = true  # deterministic regardless of the opening coin flip
	game._energy = 10
	game._player_hand = [&"recruit", &"archer", &"squire", &"knight"]
	game._selected_hand_index = 0
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_BACK, true)
	_check("placing the selected hand card spends its cost, removes it from hand, and lands in the depth you clicked",
			game._energy == 10 - CardDb.get_card(&"recruit").cost
			and not game._player_hand.has(&"recruit")
			and game._board.has_player_unit(0, ArcadeCardBattlerBoard.DEPTH_BACK)
			and not game._board.has_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))

	game.queue_free()


func _test_cannot_place_on_opponents_side_or_without_selection_or_on_occupied_slot() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	game._player_turn = true  # deterministic regardless of the opening coin flip
	game._energy = 10
	game._player_hand = [&"recruit", &"archer", &"squire", &"knight"]

	game._selected_hand_index = 0
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_FRONT, false)  # the opponent's side
	_check("clicking the opponent's side never places anything", not game._board.has_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))

	game._selected_hand_index = -1
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_FRONT, true)  # no card selected
	_check("clicking your own side with no card selected places nothing", not game._board.has_player_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT))

	game._selected_hand_index = 0
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_FRONT, true)  # this one lands
	game._selected_hand_index = 0
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_FRONT, true)  # that exact slot is taken now
	_check("a slot already holding a unit refuses a second card", game._player_hand.size() == 3)

	game.queue_free()


func _test_ai_never_overspends_its_own_energy() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	game._board.setup(ArcadeCardBattler.LANES, ArcadeCardBattler.CELL_SIZE, false)  # clear whatever the opening coin flip may have already placed
	game._enemy_energy = 3  # only "recruit" (cost 1) is ever affordable alone, cheaply stacked
	game._ai_place_cards()

	var spent := 0
	for lane in ArcadeCardBattler.LANES:
		for depth in ArcadeCardBattlerBoard.DEPTH_COUNT:
			if game._board.has_enemy_unit(lane, depth):
				var unit: ArcadeCardBattlerUnit = game._board._lanes[lane]["enemy"][depth]
				spent += CardDb.get_card(unit.card_id).cost
	_check("the AI never places more total cost than the energy it started the turn with", spent <= 3)
	_check("the AI's own energy tracker reflects exactly what it spent", game._enemy_energy == 3 - spent)

	game.queue_free()


## Forces a deterministic run through the player's OWN turns 1, 2, and 3
## with no catch-up bonus in play (isolating the plain per-own-turn
## schedule) -- the enemy's real turns run for real in between via
## _end_turn()'s own chain into _start_enemy_turn(), but a sky-high player
## life keeps a stray AI placement from ending the game early and cutting
## the chain short.
func _test_energy_grows_by_an_increasing_amount_each_turn() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	game._player_life = 999
	game._game_over = false
	game._victory = false
	game._player_turn = true
	game._player_turn_number = 0
	game._enemy_turn_number = 0
	game._catch_up_player = false
	game._catch_up_enemy = false
	game._energy = 0
	game._enemy_energy = 0
	game._start_player_turn()

	_check("the player's own turn 1 grants 3 energy", game._energy == 3 and game._player_turn_number == 1)
	game._end_turn()
	_check("the player's own turn 2 grants +4 on top of whatever was left unspent", game._energy == 3 + 4 and game._player_turn_number == 2)
	game._end_turn()
	_check("the player's own turn 3 grants +5, one more than turn 2's gain", game._energy == 3 + 4 + 5 and game._player_turn_number == 3)

	game.queue_free()


## The catch-up bonus for whichever side the coin flip put second must land
## exactly ONCE, on that side's own turn 1, never again -- a first pass
## re-applied it every time that side's turn came up (using the shared
## global turn's parity instead of a one-shot flag), which meant the gap
## between the two sides' total income kept growing round after round
## instead of staying flat at 1 forever -- noticeable in play as one side
## quietly outpacing the other's energy income for no apparent reason.
func _test_catch_up_bonus_only_applies_once() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	# Fill every enemy slot first so _ai_place_cards() has nowhere to spend
	# into -- isolates the energy bookkeeping from AI placement noise.
	for lane in ArcadeCardBattler.LANES:
		for depth in ArcadeCardBattlerBoard.DEPTH_COUNT:
			game._board.place_enemy_unit(lane, depth, CardDb.get_card(&"recruit"))
	game._enemy_turn_number = 0
	game._enemy_energy = 0
	game._catch_up_enemy = true  # simulates the enemy having lost the coin flip (goes second)
	game._player_life = 999
	game._player_turn = false
	game._start_enemy_turn()

	_check("the side that goes second gets exactly +1 (a 4, not the plain schedule's 3) on its own very first turn",
			game._enemy_energy == 4 and not game._catch_up_enemy)

	game._end_turn()
	_check("...and never again after that -- its own 2nd turn just adds the plain schedule's next value, no repeat bonus",
			game._enemy_energy == 4 + 4)

	game.queue_free()


func _test_end_turn_win_flow() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)
	var captured := {"reward": -1}
	game.cleared.connect(func(reward: int) -> void: captured["reward"] = reward)

	game._player_turn = true  # deterministic regardless of the opening coin flip
	# The opening coin flip may have already run a real enemy turn (see
	# _new_game()) that placed a real enemy unit in lane 0 -- clearing the
	# board guarantees it's actually empty, so champion's attack below is
	# really unblocked instead of intermittently landing on a leftover unit.
	game._board.setup(ArcadeCardBattler.LANES, ArcadeCardBattler.CELL_SIZE, false)
	game._enemy_energy = 0  # the AI can't afford to place anything this turn -- keeps this deterministic
	game._enemy_life = 1
	game._player_hand = [&"champion"]
	game._energy = 99
	game._selected_hand_index = 0
	game._on_lane_clicked(0, ArcadeCardBattlerBoard.DEPTH_FRONT, true)  # an unblocked champion (attack 7) lands in lane 0
	game._end_turn()

	_check("reducing the opponent's life to 0 emits cleared(REWARD) and shows victory",
			captured["reward"] == ArcadeCardBattler.REWARD and game._victory)

	game.queue_free()


func _test_end_turn_lose_flow_and_retry_resets() -> void:
	var game := ArcadeCardBattler.new(false)
	add_child(game)

	game._player_turn = true  # deterministic regardless of the opening coin flip
	game._board.place_enemy_unit(0, ArcadeCardBattlerBoard.DEPTH_FRONT, CardDb.get_card(&"champion"))  # unblocked, attack 7
	game._player_life = 5
	game._energy = 0  # the player places nothing more this turn
	game._end_turn()

	_check("the player's life hitting 0 shows the lose UI and stops accepting input",
			game._game_over and game._lose_box.visible)

	game._new_game()
	_check("Reintentar resets enemy life/energy/turn/hand back to a fresh game, and it's the player's own turn 1 again",
			game._enemy_life == ArcadeCardBattler.LIFE_START
			and game._player_life <= ArcadeCardBattler.LIFE_START
			and not game._game_over and not game._lose_box.visible
			and game._player_turn and game._player_turn_number == 1
			and (game._energy == 3 or game._energy == 4))

	game.queue_free()


func _test_launcher_uses_world_shape() -> void:
	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame

	var player: Node = world.get_node("Player")
	var machine := PlacedObject.spawn(world, ItemDb.get_item(&"arcade_card_battler"), world.room_cell("west", 1, 1), true)
	machine.interact(player)
	await get_tree().process_frame

	var launcher := get_tree().get_first_node_in_group("minigame_launcher") as MinigameLauncher
	_check("interact opens the real card-battler minigame, not the placeholder",
			launcher != null and launcher.content is ArcadeCardBattler)
	_check("it picks up the top-down world's own (non-isometric) shape", not launcher.isometric)

	launcher.close()
	world.queue_free()
	await get_tree().process_frame
