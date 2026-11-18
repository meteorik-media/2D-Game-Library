class_name ArcadeRunner
extends HBoxContainer
## Phase 6 minigame, minigame_id "runner": a basic lane-runner on an
## ArcadeRunnerBoard (LANES columns x VISIBLE_ROWS rows -- diamond cells in
## Isometric, square in Top-Down, same GridSkin convention as every other
## minigame board; Top-Down reads as straight vertical lanes, Isometric as
## diagonal lanes along the same screen axes iso player movement already
## uses -- GridSkin's own affine cell math handles that, no extra code here).
##
## The player (a real "walking NPC", ArcadeRunnerPlayer) stays fixed at the
## board's front row and either changes LANE -- move_left()/move_right()
## (sidebar buttons, the world's own move_left/move_right keys, or clicking
## a lane directly on the board) -- or JUMPS in place (the sidebar's Saltar
## button, or Space/move_up i.e. W). Obstacles scroll toward the player in
## real time (tick(delta), same idea as ArcadeTowerDefenseBoard): a HAZARD
## reaching the player's own lane ends the run immediately (one hit, no
## lives, kept simple) UNLESS it's a LOW one and the
## player is mid-jump; a HIGH hazard always hits regardless of jumping. A
## COIN in the player's lane just adds score, jumping or not. Both the
## scroll speed and how often obstacles spawn ramp up the longer a run
## lasts, for the usual runner difficulty curve.
##
## Score also accrues automatically the longer you survive (DISTANCE_SCORE_PER_SEC,
## standing in for distance travelled) -- reaching TARGET_SCORE wins
## (`cleared`, wired to win() by MinigameLauncher).
##
## Only ever spawns ONE obstacle at a time, in a single random lane -- unlike
## Tower Defense's waves, there's no attempt here to guarantee a solvable
## layout by construction (see ArcadeShooterBoard's own note on that), so the
## simplest way to keep every spawn survivable is to never fill more than one
## of the 3 lanes at once; at least 2 always stay open (plus jumping clears a
## LOW hazard even in the player's own lane).

const COLS := ArcadeRunnerBoard.LANES
const ROWS := ArcadeRunnerBoard.VISIBLE_ROWS
## Same ballpark as every other minigame board (Match-3/Shooter's own
## cells) -- a bigger cell here made the player's own sprite read as "mini"
## next to a full-cell obstacle once actually seen on screen; see
## also ArcadeRunnerPlayer.SCALE_BOOST.
const CELL_SIZE := 56.0
## Isometric gets a noticeably bigger cell than Top-Down's own CELL_SIZE --
## GridSkin.board_size()'s diamond footprint comes out much shorter than a
## square board's for the SAME cell_size, which read as "the whole game is
## tiny" on the fullscreen panel once actually seen. A Control
## `scale` transform doesn't survive CenterContainer's own layout pass (see
## ArcadeRunnerBoard's class doc), so this is a real cell_size bump instead
## -- ArcadeRunnerPlayer.setup() scales the player (and its jump height)
## proportionally to whichever cell_size it's handed, so the player/obstacle
## size balance stays the same as Top-Down's regardless.
const ISO_CELL_SIZE := 96.0

## Rows/second the board scrolls at, ramping from BASE_SPEED up to MAX_SPEED
## the longer a run lasts.
const BASE_SPEED := 1.6
const SPEED_RAMP_PER_SEC := 0.05
const MAX_SPEED := 4.0

## Seconds between obstacle spawns, ramping DOWN from START to MIN the longer
## a run lasts -- obstacles come faster as a run goes on.
const SPAWN_INTERVAL_START := 0.9
const SPAWN_INTERVAL_MIN := 0.45
const SPAWN_RAMP_PER_SEC := 0.01
## Chance a spawn is a HAZARD to dodge rather than a COIN to grab.
const HAZARD_CHANCE := 0.7
## Of the hazards, the chance one is the tall, un-jumpable HIGH variant
## instead of the jumpable LOW one.
const TALL_HAZARD_CHANCE := 0.35

const COIN_SCORE := 5
## Score earned per second survived, standing in for distance travelled.
const DISTANCE_SCORE_PER_SEC := 4.0
const TARGET_SCORE := 150
const REWARD := 35

signal cleared(reward: int)

## Tests set this true so _ready() disables automatic per-frame ticking (see
## _process()) and drives the whole run itself via direct _process(dt)
## calls with chosen deltas instead of waiting out real seconds.
var fast_forward := false

var _isometric: bool
var _board: ArcadeRunnerBoard

var _score := 0.0
var _elapsed := 0.0
var _spawn_timer := 0.0
var _game_over := false
var _victory := false

var _score_label: Label
var _lane_buttons: Array[Button] = []
var _jump_button: Button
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
	_score_label = UiKit.label("", 18)
	stats.add_child(_score_label)
	main.add_child(stats)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(board_wrap)

	_board = ArcadeRunnerBoard.new()
	_board.hazard_hit.connect(_on_hazard_hit)
	_board.coin_collected.connect(_on_coin_collected)
	_board.lane_clicked.connect(_on_lane_clicked)
	board_wrap.add_child(_board)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220.0
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 10)
	add_child(sidebar)

	sidebar.add_child(UiKit.label("Carril", 16, UiKit.LOCKED))
	var lane_row := HBoxContainer.new()
	lane_row.add_theme_constant_override("separation", 8)
	var left := UiKit.button("< Izquierda", 15)
	left.custom_minimum_size = Vector2(0, 36)
	left.focus_mode = Control.FOCUS_NONE
	left.pressed.connect(_move_left)
	lane_row.add_child(left)
	var right := UiKit.button("Derecha >", 15)
	right.custom_minimum_size = Vector2(0, 36)
	right.focus_mode = Control.FOCUS_NONE
	right.pressed.connect(_move_right)
	lane_row.add_child(right)
	sidebar.add_child(lane_row)
	_lane_buttons.append(left)
	_lane_buttons.append(right)

	_jump_button = UiKit.button("^ Saltar", 15)
	_jump_button.custom_minimum_size = Vector2(0, 36)
	_jump_button.focus_mode = Control.FOCUS_NONE
	_jump_button.pressed.connect(_jump)
	sidebar.add_child(_jump_button)
	_lane_buttons.append(_jump_button)

	sidebar.add_child(UiKit.spacer(8))
	sidebar.add_child(UiKit.body_text("Cambia de carril (botones, flechas, o toca un carril) o salta (Espacio/W) para librar los obstáculos bajos. Un golpe termina la carrera -- los obstáculos altos no se pueden saltar.", 14, UiKit.LOCKED))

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
	_board.setup(COLS, ROWS, ISO_CELL_SIZE if _isometric else CELL_SIZE, _isometric)
	_score = 0.0
	_elapsed = 0.0
	_spawn_timer = _spawn_interval()
	_game_over = false
	_victory = false
	_status.text = ""
	_lose_box.hide()
	_set_controls_enabled(true)
	_update_labels()


func _spawn_interval() -> float:
	return maxf(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_START - _elapsed * SPAWN_RAMP_PER_SEC)


func _speed() -> float:
	return minf(MAX_SPEED, BASE_SPEED + _elapsed * SPEED_RAMP_PER_SEC)


func _process(delta: float) -> void:
	if _game_over or _victory:
		return

	_elapsed += delta
	_score += DISTANCE_SCORE_PER_SEC * delta

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_random_obstacle()
		_spawn_timer = _spawn_interval()

	_board.tick(delta, _speed())
	_update_labels()

	if _score >= TARGET_SCORE:
		_win()


func _spawn_random_obstacle() -> void:
	if randf() < HAZARD_CHANCE:
		var height := ArcadeRunnerBoard.HIGH_HEIGHT if randf() < TALL_HAZARD_CHANCE else ArcadeRunnerBoard.LOW_HEIGHT
		_board.spawn_obstacle(randi() % COLS, ArcadeRunnerBoard.ObstacleType.HAZARD, height)
	else:
		_board.spawn_obstacle(randi() % COLS, ArcadeRunnerBoard.ObstacleType.COIN)


func _win() -> void:
	_victory = true
	_status.text = Loc.t("¡Meta alcanzada!")
	_set_controls_enabled(false)
	cleared.emit(REWARD)


## One hit, one loss -- no lives to track, kept simple.
func _on_hazard_hit() -> void:
	_lose()


func _on_coin_collected() -> void:
	_score += COIN_SCORE
	_update_labels()


func _lose() -> void:
	_game_over = true
	_status.text = Loc.t("Chocaste -- fin de la carrera")
	_set_controls_enabled(false)
	_lose_box.show()


func _move_left() -> void:
	if _game_over or _victory:
		return
	_board.move_left()


func _move_right() -> void:
	if _game_over or _victory:
		return
	_board.move_right()


func _jump() -> void:
	if _game_over or _victory:
		return
	_board.jump()


func _on_lane_clicked(lane: int) -> void:
	if _game_over or _victory:
		return
	_board.set_lane(lane)


func _unhandled_input(event: InputEvent) -> void:
	if _game_over or _victory:
		return
	if event.is_action_pressed("move_left"):
		_board.move_left()
	elif event.is_action_pressed("move_right"):
		_board.move_right()
	elif event.is_action_pressed("move_up") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE):
		_board.jump()


func _set_controls_enabled(enabled: bool) -> void:
	for b in _lane_buttons:
		b.disabled = not enabled


func _update_labels() -> void:
	_score_label.text = Loc.t("Puntos: %d / %d") % [int(_score), TARGET_SCORE]
