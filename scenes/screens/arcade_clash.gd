class_name ArcadeClash
extends HBoxContainer
## Phase 8 minigame, minigame_id "clash" (shown to the player as "High
## Value Target" -- see MinigameLauncher.MINIGAMES) on ArcadeClashBoard --
## see that board's own class doc for the full grid/movement/combat rules:
## an open COLS x ROWS battlefield with a water strip down the middle and a
## safe zone at each end where that side's own real, movable TOWER lives.
## A troop/building may deploy anywhere across that side's own HALF of the
## board -- wider than just the safe zone, "todo tu lado" -- as long as the
## terrain matches its own domain.
##
## Real time throughout (_process(delta) -> _board.tick(delta)), unlike
## Card Battler's turns: energy (renamed from the original "elixir")
## regenerates on its own clock
## (ENERGY_REGEN_INTERVAL, both sides, always running, no "end turn" at
## all) and a troop/building/artillery card can be played the instant you
## can afford it. The deploy palette (TroopDb.deployable() -- every troop,
## building AND artillery spell, never the tower itself) is always fully
## visible; select one, then click a cell:
##   - a troop/building deploys to any empty, domain-matched cell of your
##     own half (ArcadeClashBoard.is_valid_deploy_cell()).
##   - an artillery card (kind &"artillery") is a one-shot spell instead:
##     no unit gets deployed, it just deals instant AOE damage centered on
##     wherever you click, anywhere on the board, to any troop/building of
##     either side (ArcadeClashBoard.cast_artillery()) -- never a tower.
## A separate always-available "Mover Torre" action (MOVE_TOWER_COST
## energy) relocates your own tower instead, but only within your own
## (narrower) SAFE ZONE (ArcadeClashBoard.is_valid_tower_cell()).
##
## A "Guardia" toggle (orthogonal to the troop selection, exclusive with
## "Mover Torre") arms the NEXT troop deployed to hold its cell instead of
## marching on the enemy tower -- see ArcadeClashUnit.guarding.
##
## Each side's tower is a real ArcadeClashUnit with its own Battler (see
## ArcadeClashBoard.player_tower/enemy_tower) -- destroying the opponent's
## (tower_destroyed()) wins; losing your own is a real loss.
##
## The opponent AI (_ai_tick()) is a simple real-time heuristic: roughly
## every AI_DECISION_INTERVAL seconds, if it can afford any troop/building
## (never artillery -- see _ai_tick()'s own doc), it buys a random
## affordable one into a random empty, domain-matched cell of ITS OWN
## HALF -- no hand/deck/targeting smarts on that side, same spirit as Card
## Battler's own _ai_place_cards().

## Same ballpark as every other minigame board -- Top-Down's own cells.
const CELL_SIZE := 32.0
## Isometric gets a noticeably bigger cell than Top-Down's, same fix/same
## idea as every other real-time board here (Runner/Card Battler) --
## GridSkin.board_size()'s diamond footprint comes out much shorter than a
## square board's for the SAME cell_size, which reads as "the whole game is
## tiny" on the fullscreen panel otherwise. This board is also simply much
## BIGGER (6x16 cells) than Card Battler's own 5x6, on top of that fix --
## an earlier 3x6 board felt too cramped in play.
const ISO_CELL_SIZE := 56.0

const ENERGY_MAX := 10
const ENERGY_START := 5
## Seconds per +1 energy, both sides, always running.
const ENERGY_REGEN_INTERVAL := 1.2
## How often the AI even considers buying something -- not every frame, so
## it doesn't insta-spend the instant it can afford the cheapest troop.
const AI_DECISION_INTERVAL := 1.5
const MOVE_TOWER_COST := 1
## The AI keeps this many defenders (guarding troops/buildings) within
## AI_GUARD_RADIUS cells of its own tower before going back to pure attackers.
const AI_GUARDS_WANTED := 2
const AI_GUARD_RADIUS := 3.0
const REWARD := 60

signal cleared(reward: int)

## Tests set this true so _ready() disables automatic per-frame ticking (see
## _process()) and drive the whole match themselves via direct _process(dt)
## calls with a chosen delta instead of waiting out real seconds -- same
## convention as ArcadeRunner.fast_forward/ArcadeCardBattler's own tests.
var fast_forward := false

var _isometric: bool
var _board: ArcadeClashBoard

var _player_energy := ENERGY_START
var _enemy_energy := ENERGY_START
var _energy_accum := 0.0
var _ai_timer := AI_DECISION_INTERVAL
var _selected_troop_index := -1
## True while the "Mover Torre" action is armed -- the next cell click
## relocates the player's own tower instead of deploying anything (see
## _on_cell_clicked()). Mutually exclusive with _selected_troop_index.
var _move_tower_armed := false
## True while "Guardia" is armed -- the next TROOP deployed holds its cell
## (see _on_cell_clicked()); disarms itself once it is used.
var _guard_armed := false
var _game_over := false
var _victory := false

var _tower_label: Label
var _energy_label: Label
var _troop_box: HFlowContainer
var _troop_buttons: Array[Button] = []
var _move_tower_button: Button
var _guard_button: Button
var _status: Label
var _lose_box: VBoxContainer


func _init(isometric: bool) -> void:
	_isometric = isometric


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(main)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 48)
	_tower_label = UiKit.label("", 18)
	_energy_label = UiKit.label("", 18)
	stats.add_child(_tower_label)
	stats.add_child(_energy_label)
	main.add_child(stats)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(board_wrap)

	_board = ArcadeClashBoard.new()
	_board.tower_destroyed.connect(_on_tower_destroyed)
	_board.cell_clicked.connect(_on_cell_clicked)
	board_wrap.add_child(_board)

	# A flow container: the 10-card palette wraps onto a second row when the
	# viewport is narrow (a bigger GUI scale) instead of pushing the sidebar off-screen.
	_troop_box = HFlowContainer.new()
	_troop_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_troop_box.add_theme_constant_override("h_separation", 10)
	_troop_box.add_theme_constant_override("v_separation", 10)
	main.add_child(_troop_box)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220.0
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 10)
	add_child(sidebar)

	sidebar.add_child(UiKit.label("High Value Target", 16, UiKit.LOCKED))
	sidebar.add_child(UiKit.body_text("Elige una tropa, edificio o carta de artillería. Tropas/edificios se sueltan en cualquier casilla vacía de tu lado del mapa (según el terreno que soporten); la artillería se lanza en cualquier casilla del tablero. \"Mover Torre\" solo reubica tu torre dentro de tu zona segura. \"Guardia\" hace que la próxima tropa que sueltes se quede en su casilla defendiendo en vez de avanzar. Destruye la torre rival antes de que la tuya caiga.", 14, UiKit.LOCKED))

	_move_tower_button = UiKit.button("Mover Torre (%d)" % MOVE_TOWER_COST, 14)
	_move_tower_button.custom_minimum_size = Vector2(0, 36)
	_move_tower_button.toggle_mode = true
	_move_tower_button.focus_mode = Control.FOCUS_NONE
	_move_tower_button.pressed.connect(_toggle_move_tower)
	sidebar.add_child(_move_tower_button)

	_guard_button = UiKit.button("Guardia", 14)
	_guard_button.custom_minimum_size = Vector2(0, 36)
	_guard_button.toggle_mode = true
	_guard_button.focus_mode = Control.FOCUS_NONE
	_guard_button.pressed.connect(_toggle_guard)
	sidebar.add_child(_guard_button)

	_status = UiKit.body_text("", 15, UiKit.LOCKED)
	sidebar.add_child(_status)

	_lose_box = VBoxContainer.new()
	_lose_box.add_theme_constant_override("separation", 8)
	_lose_box.hide()
	var retry := UiKit.button("Reintentar", 16)
	retry.pressed.connect(_new_game)
	_lose_box.add_child(retry)
	sidebar.add_child(_lose_box)

	_new_game()
	if fast_forward:
		set_process(false)


func _new_game() -> void:
	_board.setup(ISO_CELL_SIZE if _isometric else CELL_SIZE, _isometric)
	_player_energy = ENERGY_START
	_enemy_energy = ENERGY_START
	_energy_accum = 0.0
	_ai_timer = AI_DECISION_INTERVAL
	_selected_troop_index = -1
	_move_tower_armed = false
	_guard_armed = false
	_guard_button.button_pressed = false
	_game_over = false
	_victory = false
	_status.text = ""
	_lose_box.hide()
	_build_troop_ui()
	_update_labels()


func _process(delta: float) -> void:
	if _game_over or _victory:
		return

	_board.tick(delta)
	_regen_energy(delta)
	_ai_tick(delta)
	_update_labels()


## Both sides gain +1 energy (capped at ENERGY_MAX) every ENERGY_REGEN_INTERVAL
## seconds, on its own clock -- entirely independent of anything either side
## does (unlike Card Battler's per-turn energy).
func _regen_energy(delta: float) -> void:
	_energy_accum += delta
	while _energy_accum >= ENERGY_REGEN_INTERVAL:
		_energy_accum -= ENERGY_REGEN_INTERVAL
		_player_energy = mini(ENERGY_MAX, _player_energy + 1)
		_enemy_energy = mini(ENERGY_MAX, _enemy_energy + 1)


## Roughly every AI_DECISION_INTERVAL seconds, buys one random affordable
## troop/building into a random empty, domain-matched cell of its OWN HALF
## of the board if it can afford anything at all -- no targeting/placement
## smarts, same spirit as Card Battler's own _ai_place_cards() heuristic.
## Picks the troop FIRST, then scans for cells that troop's own domain can
## actually stand on -- picking a cell before the troop (the original
## approach) could hand a water-exclusive unit a dry cell and leave it
## permanently stuck, the same bug that shows up deploying Barcaza by hand.
## Artillery never enters this rotation at all -- casting it well (a real
## target, not a random empty cell) needs targeting smarts this simple
## heuristic doesn't have; it's here for the player to use, not the AI.
func _ai_tick(delta: float) -> void:
	_ai_timer -= delta
	if _ai_timer > 0.0:
		return
	_ai_timer = AI_DECISION_INTERVAL

	var affordable: Array[Troop] = []
	for troop in TroopDb.deployable():
		if troop.kind != &"artillery" and troop.cost <= _enemy_energy:
			affordable.append(troop)
	if affordable.is_empty():
		return

	# Post a guard first: while it has fewer than AI_GUARDS_WANTED defenders
	# near its own tower, buy a real (non-water) troop into guard mode on the
	# empty cell nearest that tower instead of the random pick below.
	if _board.count_guards_near(false, Vector2(_board.enemy_tower.cell), AI_GUARD_RADIUS) < AI_GUARDS_WANTED:
		var guard_troops: Array[Troop] = []
		for t in affordable:
			if t.kind == &"troop" and t.domain != &"water":
				guard_troops.append(t)
		if not guard_troops.is_empty():
			var guard_troop: Troop = guard_troops[randi() % guard_troops.size()]
			var guard_cell := _nearest_free_cell_to_tower(guard_troop)
			if guard_cell.x >= 0:
				_board.spawn_enemy_unit(guard_cell, guard_troop, true)
				_enemy_energy -= guard_troop.cost
				return

	var troop: Troop = affordable[randi() % affordable.size()]
	var empty_cells: Array[Vector2i] = []
	for row in range(ArcadeClashBoard.ROWS / 2):
		for col in range(ArcadeClashBoard.COLS):
			var cell := Vector2i(col, row)
			if _board.is_valid_deploy_cell(cell, false, troop.domain):
				empty_cells.append(cell)
	if empty_cells.is_empty():
		return

	var cell: Vector2i = empty_cells[randi() % empty_cells.size()]
	_board.spawn_enemy_unit(cell, troop)
	_enemy_energy -= troop.cost


## The empty, domain-matched cell of the AI half closest to its tower
## (Vector2i(-1, -1) if there is none) -- where a guard gets posted.
func _nearest_free_cell_to_tower(troop: Troop) -> Vector2i:
	var tower_pos := Vector2(_board.enemy_tower.cell)
	var best := Vector2i(-1, -1)
	var best_dist := INF
	for row in range(ArcadeClashBoard.ROWS / 2):
		for col in range(ArcadeClashBoard.COLS):
			var cell := Vector2i(col, row)
			if not _board.is_valid_deploy_cell(cell, false, troop.domain):
				continue
			var dist := tower_pos.distance_to(Vector2(cell))
			if dist < best_dist:
				best_dist = dist
				best = cell
	return best


func _select_troop(index: int) -> void:
	_selected_troop_index = -1 if _selected_troop_index == index else index
	_move_tower_armed = false
	_move_tower_button.button_pressed = false
	_refresh_troop_ui()


func _toggle_move_tower() -> void:
	_move_tower_armed = _move_tower_button.button_pressed
	if _move_tower_armed:
		_selected_troop_index = -1
		_guard_armed = false
		_guard_button.button_pressed = false
	_refresh_troop_ui()


func _toggle_guard() -> void:
	_guard_armed = _guard_button.button_pressed
	if _guard_armed:
		_move_tower_armed = false
		_move_tower_button.button_pressed = false
	_refresh_troop_ui()


func _on_cell_clicked(cell: Vector2i) -> void:
	if _game_over or _victory:
		return

	if _move_tower_armed:
		if _player_energy < MOVE_TOWER_COST:
			_status.text = Loc.t("No hay suficiente energía")
			return
		if not _board.move_tower(true, cell):
			_status.text = Loc.t("Esa casilla no es válida -- debe ser de tu zona segura y estar vacía")
			return
		_player_energy -= MOVE_TOWER_COST
		_move_tower_armed = false
		_move_tower_button.button_pressed = false
		_status.text = ""
		_update_labels()
		return

	if _selected_troop_index < 0:
		_status.text = Loc.t("Elige una tropa, edificio o artillería primero")
		return
	var troop := TroopDb.deployable()[_selected_troop_index]
	if _player_energy < troop.cost:
		_status.text = Loc.t("No hay suficiente energía")
		return

	if troop.kind == &"artillery":
		_board.cast_artillery(cell, troop.attack, troop.radius)
		_player_energy -= troop.cost
		_status.text = ""
		_update_labels()
		return

	if not _board.is_valid_deploy_cell(cell, true, troop.domain):
		_status.text = Loc.t("Esa casilla no es válida -- debe ser de tu lado del mapa y del terreno correcto")
		return

	var guard := _guard_armed and troop.kind == &"troop"
	_board.spawn_player_unit(cell, troop, guard)
	if guard:
		_guard_armed = false
		_guard_button.button_pressed = false
	_player_energy -= troop.cost
	_status.text = ""
	_update_labels()


func _on_tower_destroyed(is_player: bool) -> void:
	if _game_over or _victory:
		return
	if is_player:
		_lose()
	else:
		_win()


func _win() -> void:
	_victory = true
	_status.text = Loc.t("¡Destruiste la torre rival!")
	_update_labels()
	cleared.emit(REWARD)


func _lose() -> void:
	_game_over = true
	_status.text = Loc.t("Tu torre fue destruida")
	_lose_box.show()
	_update_labels()


## Builds the deploy palette's buttons ONCE (the roster never changes
## mid-match) -- see _refresh_troop_ui() for the part that actually changes
## every frame. Rebuilding (queue_free() + recreate) every _process() tick
## silently broke clicking a troop entirely: a fresh Button every frame means whatever button
## received the mouse press is a different, already-freed instance by the
## time the release lands on it, so "pressed" never fires.
func _build_troop_ui() -> void:
	for b in _troop_buttons:
		b.queue_free()
	_troop_buttons.clear()
	var deployable := TroopDb.deployable()
	for i in deployable.size():
		var troop := deployable[i]
		var stat_line: String
		if troop.kind == &"artillery":
			stat_line = "DAÑO %d  RADIO %.1f" % [troop.attack, troop.radius]
		elif troop.attack <= 0:
			stat_line = "DEF %d HP %d" % [troop.defense, troop.hp]
		else:
			stat_line = "ATK %d DEF %d HP %d" % [troop.attack, troop.defense, troop.hp]
		var b := UiKit.button("%s (%d)\n%s" % [Loc.t(troop.display_name), troop.cost, stat_line], 13)
		b.custom_minimum_size = Vector2(140, 64)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select_troop.bind(i))
		_troop_box.add_child(b)
		_troop_buttons.append(b)
	_refresh_troop_ui()


## The part of the deploy palette that DOES need to change every frame
## (afford-ability tracks energy, which regenerates continuously) -- just
## flips existing buttons' own disabled/button_pressed, never touches the
## node tree, so an in-progress click always lands on the same instance
## that received the press.
func _refresh_troop_ui() -> void:
	var deployable := TroopDb.deployable()
	for i in _troop_buttons.size():
		_troop_buttons[i].button_pressed = i == _selected_troop_index
		_troop_buttons[i].disabled = _player_energy < deployable[i].cost or _game_over or _victory
	_move_tower_button.disabled = _player_energy < MOVE_TOWER_COST or _game_over or _victory
	_guard_button.disabled = _game_over or _victory


func _update_labels() -> void:
	var player_hp := _board.player_tower.battler.hp if is_instance_valid(_board.player_tower) else 0
	var enemy_hp := _board.enemy_tower.battler.hp if is_instance_valid(_board.enemy_tower) else 0
	_tower_label.text = Loc.t("Tu torre: %d  /  Rival: %d") % [player_hp, enemy_hp]
	_energy_label.text = Loc.t("Energía: %d") % _player_energy
	_refresh_troop_ui()
