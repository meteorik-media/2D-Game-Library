class_name ArcadeCardBattler
extends HBoxContainer
## Phase 7 minigame, minigame_id "card_battler": a turn-based lane battler on
## ArcadeCardBattlerBoard (LANES columns x 3 rows of DEPTH per side, front
## rows facing off on the middle line, backs on the board's outer edges --
## see that board's own class doc for the full combat rules: melee/ranged
## always hit the enemy lane's current frontmost unit, a healer heals its
## own lane instead of attacking, and an attack against a totally empty
## enemy lane lands on that side's life total directly).
##
## Each side has its own life total (LIFE_START); placing a card into an
## empty (lane, depth) slot on your own side costs its `cost` in energy.
## Turns genuinely ALTERNATE now -- a coin flip at the very start
## of the match (_new_game()) decides who takes turn 1, then turns pass back
## and forth one side at a time via _start_player_turn()/_start_enemy_turn():
## only the side whose turn it is gains energy, places cards, and attacks
## (ArcadeCardBattlerBoard.resolve_side()) that turn -- the other side's
## units and hand sit untouched until their own turn comes back around.
## Energy for a side's OWN Nth turn is _energy_gain_for_turn(N) = N + 2 (its
## 1st turn grants 3, 2nd grants 4, 3rd grants 5, and so on), on top of
## whatever that side didn't spend last time, never capped -- and BOTH sides
## use this exact same schedule against their own turn count, so neither
## side's per-turn income ever outpaces the other's. The only asymmetry is a
## ONE-TIME +1 "catch-up" on the very first turn of whichever side the coin
## flip put SECOND (the side going first gets 3, the one going second gets
## 4), never repeated after that -- a first pass gave that +1 on every
## matching turn number forever instead of just the once, which meant
## whichever side sat on the "goes second" parity kept out-earning the other
## by a growing amount round after round in play, rather than the flat,
## constant one-time head start intended.
## "Terminar turno" ends the player's own turn and immediately hands control
## to a simple AI heuristic (_ai_place_cards():
## a random affordable CARD_POOL card into a random empty enemy slot,
## preferring each card's own unit_type's natural depth (melee up front,
## ranged mid, healer at the back) when that depth is free, repeating until
## it can't afford anything left or every enemy slot is full -- no hand/deck
## bookkeeping on that side, unlike the player's), then back to the player.
## Whichever side's life total hits 0 first loses; reducing the opponent's
## to 0 wins (cleared() -> win()).
##
## The player's own deck (DECK_COPIES of each CARD_POOL entry, shuffled once
## per game) is drawn from into a HAND_SIZE hand, refilled back up to that
## size at the start of every one of the player's own turns it can -- Card
## resource + CardDb mirror Item/ItemDb, same idea, different domain (see
## card.gd/card_db.gd).

const CARD_POOL: Array[StringName] = [&"recruit", &"archer", &"squire", &"shieldbearer", &"knight", &"champion", &"ballistera", &"medico"]
const DECK_COPIES := 3
const HAND_SIZE := 4

const LANES := 5
## Same ballpark as every other minigame board -- Top-Down's own cells.
const CELL_SIZE := 56.0
## Isometric gets a noticeably bigger cell than Top-Down's own CELL_SIZE, same
## fix/same numbers as ArcadeRunner's own ISO_CELL_SIZE: GridSkin.board_size()'s
## diamond footprint comes out much shorter than a square board's for the
## SAME cell_size, which reads as "the whole game is tiny" on the fullscreen
## panel once seen. ArcadeCardBattlerUnit.setup() scales each unit (and its
## health bar) proportionally to whichever cell_size it's handed, so the
## unit/board size balance stays the same as Top-Down's regardless.
const ISO_CELL_SIZE := 96.0

const LIFE_START := 20
const REWARD := 45

signal cleared(reward: int)

var _isometric: bool
var _board: ArcadeCardBattlerBoard

var _player_deck: Array[StringName] = []
var _player_hand: Array[StringName] = []
var _selected_hand_index := -1

var _player_life := LIFE_START
var _enemy_life := LIFE_START
var _energy := 0
var _enemy_energy := 0
## How many of ITS OWN turns each side has taken -- energy income is figured
## against this, not a shared global turn count (see the class doc for why).
var _player_turn_number := 0
var _enemy_turn_number := 0
## Set for whichever side the opening coin flip put SECOND -- consumed (see
## _start_player_turn()/_start_enemy_turn()) as a one-time +1 on that side's
## very first turn only, never again.
var _catch_up_player := false
var _catch_up_enemy := false
## Whose turn it currently is -- see the class doc's coin-flip/alternating
## explanation. Always true by the time control returns to the player (if
## the enemy won the flip, its whole first turn already ran and handed back
## before anything outside this script gets a look).
var _player_turn := true
var _game_over := false
var _victory := false

var _life_label: Label
var _energy_label: Label
var _hand_box: HBoxContainer
var _hand_buttons: Array[Button] = []
var _status: Label
var _lose_box: VBoxContainer
var _end_turn_button: Button

## A small stat card that follows the mouse while it's over a placed unit
## (either side) and fades away shortly after it isn't -- ArcadeCardBattlerBoard
## has no idea what a Card even is, so it only reports WHICH unit is under
## the mouse (unit_hovered()) and this owns turning that into readable text.
const TOOLTIP_HIDE_DELAY := 0.4
var _tooltip: PanelContainer
var _tooltip_label: Label
var _tooltip_hide_timer: Timer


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
	_life_label = UiKit.label("", 18)
	_energy_label = UiKit.label("", 18)
	stats.add_child(_life_label)
	stats.add_child(_energy_label)
	main.add_child(stats)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(board_wrap)

	_board = ArcadeCardBattlerBoard.new()
	_board.lane_clicked.connect(_on_lane_clicked)
	_board.unit_hovered.connect(_on_unit_hovered)
	board_wrap.add_child(_board)

	_hand_box = HBoxContainer.new()
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.add_theme_constant_override("separation", 10)
	main.add_child(_hand_box)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220.0
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 10)
	add_child(sidebar)

	sidebar.add_child(UiKit.label("Duelo de Cartas", 16, UiKit.LOCKED))
	sidebar.add_child(UiKit.body_text("Elige una carta y toca una casilla vacía de tu lado (abajo). La fila de enfrente recibe los golpes del rival -- pon ahí a tus unidades resistentes, y a las de rango/curación más atrás.", 14, UiKit.LOCKED))

	_status = UiKit.body_text("", 15, UiKit.LOCKED)
	sidebar.add_child(_status)

	_end_turn_button = UiKit.button("Terminar turno", 16)
	_end_turn_button.custom_minimum_size = Vector2(0, 36)
	_end_turn_button.focus_mode = Control.FOCUS_NONE
	_end_turn_button.pressed.connect(_end_turn)
	sidebar.add_child(_end_turn_button)

	_lose_box = VBoxContainer.new()
	_lose_box.add_theme_constant_override("separation", 8)
	_lose_box.hide()
	var retry := UiKit.button("Reintentar", 16)
	retry.pressed.connect(_new_game)
	_lose_box.add_child(retry)
	sidebar.add_child(_lose_box)

	_tooltip = PanelContainer.new()
	_tooltip.top_level = true
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.PANEL_BG
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = UiKit.ACCENT
	sb.set_content_margin_all(8.0)
	_tooltip.add_theme_stylebox_override("panel", sb)
	_tooltip_label = UiKit.label("", 13, UiKit.TEXT)  # not body_text() -- its word-wrap needs a fixed width, and this floats free with none
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)
	_tooltip.hide()
	add_child(_tooltip)

	_tooltip_hide_timer = Timer.new()
	_tooltip_hide_timer.one_shot = true
	_tooltip_hide_timer.wait_time = TOOLTIP_HIDE_DELAY
	_tooltip_hide_timer.timeout.connect(_tooltip.hide)
	add_child(_tooltip_hide_timer)

	_new_game()


func _new_game() -> void:
	_board.setup(LANES, ISO_CELL_SIZE if _isometric else CELL_SIZE, _isometric)
	_player_life = LIFE_START
	_enemy_life = LIFE_START
	_energy = 0
	_enemy_energy = 0
	_player_turn_number = 0
	_enemy_turn_number = 0
	_catch_up_player = false
	_catch_up_enemy = false
	_game_over = false
	_victory = false
	_status.text = ""
	_lose_box.hide()
	_selected_hand_index = -1
	_tooltip_hide_timer.stop()
	_tooltip.hide()

	_player_deck.clear()
	for i in DECK_COPIES:
		for id in CARD_POOL:
			_player_deck.append(id)
	_player_deck.shuffle()
	_player_hand.clear()

	if randi() % 2 == 0:
		_status.text = Loc.t("Ganaste el volado: empiezas tú")
		_catch_up_enemy = true
		_start_player_turn()
	else:
		_status.text = Loc.t("El rival gana el volado y empieza")
		_catch_up_player = true
		_start_enemy_turn()


func _draw_hand() -> void:
	while _player_hand.size() < HAND_SIZE and not _player_deck.is_empty():
		_player_hand.append(_player_deck.pop_back())


## How much energy a side gains on the Nth turn OF ITS OWN (own_turn_number,
## 1-based) -- 3 on its 1st turn, 4 on its 2nd, 5 on its 3rd, and so on, on
## top of whatever it didn't spend last time, never capped. Identical for
## both sides -- see the class doc for why the only asymmetry is the
## separate one-time catch-up bonus, not this schedule itself.
static func _energy_gain_for_turn(own_turn_number: int) -> int:
	return own_turn_number + 2


## Starts the player's own turn: gains this turn's energy (plus the one-time
## catch-up if the coin flip put the player second), refills the hand, and
## opens up input. Reached either straight from _new_game() (the player won
## the coin flip) or from the tail end of _start_enemy_turn() (the enemy's
## turn just finished and didn't end the game).
func _start_player_turn() -> void:
	_player_turn = true
	_player_turn_number += 1
	var gain := _energy_gain_for_turn(_player_turn_number)
	if _catch_up_player:
		gain += 1
		_catch_up_player = false
	_energy += gain
	_draw_hand()
	_set_controls_enabled(true)
	_update_labels()


## Runs the enemy's ENTIRE turn synchronously (place, then attack) and hands
## back to the player -- there's no separate "enemy turn" screen to wait
## through, same as the old shared-round flow felt from the player's side.
## Reached either straight from _new_game() (the enemy won the coin flip) or
## from _end_turn() once the player's own turn resolves without ending the
## game.
func _start_enemy_turn() -> void:
	_player_turn = false
	_set_controls_enabled(false)
	_enemy_turn_number += 1
	var gain := _energy_gain_for_turn(_enemy_turn_number)
	if _catch_up_enemy:
		gain += 1
		_catch_up_enemy = false
	_enemy_energy += gain
	_ai_place_cards()

	var dealt := _board.resolve_side(false)
	_player_life = maxi(0, _player_life - dealt)
	if _player_life <= 0:
		_lose()
		return

	_start_player_turn()


func _preferred_depth(unit_type: StringName) -> int:
	match unit_type:
		&"ranged":
			return ArcadeCardBattlerBoard.DEPTH_MID
		&"healer":
			return ArcadeCardBattlerBoard.DEPTH_BACK
		_:
			return ArcadeCardBattlerBoard.DEPTH_FRONT


func _type_label(unit_type: StringName) -> String:
	match unit_type:
		&"ranged":
			return Loc.t("A distancia")
		&"healer":
			return Loc.t("Curandera")
		_:
			return Loc.t("Cuerpo a cuerpo")


func _rebuild_hand_ui() -> void:
	for b in _hand_buttons:
		b.queue_free()
	_hand_buttons.clear()
	for i in _player_hand.size():
		var card := CardDb.get_card(_player_hand[i])
		var stat_line := ("CUR %d" % card.attack) if card.unit_type == &"healer" else ("ATK %d" % card.attack)
		var b := UiKit.button("%s (%d)\n%s\n%s DEF %d HP %d" % [Loc.t(card.display_name), card.cost, _type_label(card.unit_type), stat_line, card.defense, card.hp], 13)
		b.custom_minimum_size = Vector2(140, 76)
		b.toggle_mode = true
		b.button_pressed = i == _selected_hand_index
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = _energy < card.cost or _game_over or _victory or not _player_turn
		b.pressed.connect(_select_hand_card.bind(i))
		_hand_box.add_child(b)
		_hand_buttons.append(b)


func _select_hand_card(index: int) -> void:
	_selected_hand_index = -1 if _selected_hand_index == index else index
	_rebuild_hand_ui()


func _on_lane_clicked(lane: int, depth: int, is_player_row: bool) -> void:
	if _game_over or _victory or not _player_turn:
		return
	if not is_player_row:
		_status.text = Loc.t("Ese lado es del oponente")
		return
	if _selected_hand_index < 0:
		_status.text = Loc.t("Elige una carta de tu mano primero")
		return
	if _board.has_player_unit(lane, depth):
		_status.text = Loc.t("Ya hay una carta ahí")
		return
	var card := CardDb.get_card(_player_hand[_selected_hand_index])
	if _energy < card.cost:
		_status.text = Loc.t("No hay suficiente energía")
		return

	_board.place_player_unit(lane, depth, card)
	_energy -= card.cost
	_player_hand.remove_at(_selected_hand_index)
	_selected_hand_index = -1
	_status.text = ""
	_update_labels()


## Shows a small floating stat card for whichever unit (player's or enemy's)
## the mouse is currently over, following it there; once the mouse leaves
## that unit (unit == null), the tooltip lingers for TOOLTIP_HIDE_DELAY
## before actually hiding, instead of vanishing the instant the mouse drifts
## off by a pixel.
func _on_unit_hovered(unit: ArcadeCardBattlerUnit) -> void:
	if unit == null:
		_tooltip_hide_timer.start()
		return
	_tooltip_hide_timer.stop()
	var card := CardDb.get_card(unit.card_id)
	var stat_line := ("CUR %d" % unit.battler.attack) if card.unit_type == &"healer" else ("ATK %d  DEF %d" % [unit.battler.attack, unit.battler.defense])
	_tooltip_label.text = "%s (%s)\n%s\nHP %d/%d" % [Loc.t(card.display_name), _type_label(card.unit_type), stat_line, unit.battler.hp, unit.battler.max_hp]
	_tooltip.reset_size()
	_tooltip.global_position = get_global_mouse_position() + Vector2(18, 18)
	_tooltip.show()


## Ends the PLAYER's own turn: resolves only the player's units' attacks,
## then -- unless that alone just won the duel -- hands the turn to the
## enemy (_start_enemy_turn(), which runs its whole turn and hands back to
## _start_player_turn() on its own, see both docs).
func _end_turn() -> void:
	if _game_over or _victory or not _player_turn:
		return
	_selected_hand_index = -1

	var dealt := _board.resolve_side(true)
	_enemy_life = maxi(0, _enemy_life - dealt)
	if _enemy_life <= 0:
		_victory = true
		_status.text = Loc.t("¡Ganaste el duelo!")
		_set_controls_enabled(false)
		_update_labels()
		cleared.emit(REWARD)
		return

	_start_enemy_turn()


## Keeps buying random affordable CARD_POOL cards into random empty enemy
## (lane, depth) slots -- preferring each card's own unit_type's natural
## depth (_preferred_depth()) when it's free in that lane, else any depth --
## until it can't afford anything left or every enemy slot is full. See the
## class doc for why this side has no real hand/deck.
func _ai_place_cards() -> void:
	var lanes_order: Array[int] = []
	for lane in LANES:
		lanes_order.append(lane)
	lanes_order.shuffle()

	for lane in lanes_order:
		for depth in ArcadeCardBattlerBoard.DEPTH_COUNT:
			if _board.has_enemy_unit(lane, depth):
				continue
			var affordable: Array[StringName] = []
			for id in CARD_POOL:
				if CardDb.get_card(id).cost <= _enemy_energy:
					affordable.append(id)
			if affordable.is_empty():
				return
			var preferred: Array[StringName] = []
			for id in affordable:
				if _preferred_depth(CardDb.get_card(id).unit_type) == depth:
					preferred.append(id)
			var pool: Array[StringName] = preferred if not preferred.is_empty() else affordable
			var pick: StringName = pool[randi() % pool.size()]
			var card := CardDb.get_card(pick)
			_board.place_enemy_unit(lane, depth, card)
			_enemy_energy -= card.cost


func _lose() -> void:
	_game_over = true
	_status.text = Loc.t("Tu vida llegó a 0")
	_set_controls_enabled(false)
	_lose_box.show()
	_update_labels()


func _set_controls_enabled(enabled: bool) -> void:
	_end_turn_button.disabled = not enabled


func _update_labels() -> void:
	_life_label.text = Loc.t("Vida: %d  /  Oponente: %d") % [_player_life, _enemy_life]
	_energy_label.text = Loc.t("Energía: %d") % _energy
	_rebuild_hand_ui()
