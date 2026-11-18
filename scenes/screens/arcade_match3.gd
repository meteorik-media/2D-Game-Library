class_name ArcadeMatch3
extends VBoxContainer
## Phase 4 minigame, minigame_id "match3": a classic swap-adjacent-tiles
## match-3 on an ArcadeMatch3Board (cubes in Isometric, beveled blocks in
## Top-Down, same as every other minigame board).
##
## Click a tile to select it (a white outline marks it), then click an
## adjacent tile to swap them -- both slide into place. A swap that doesn't
## form a run of 3+ same-colored tiles (horizontal or vertical) slides back
## and reverts for free -- it doesn't cost a move. One that does pops the
## match and resolves the whole cascade (gravity, refill, repeat while new
## matches keep forming), every fallen/new tile animating in -- see
## ArcadeMatch3Board. Input locks while any of this is playing out.
##
## Reach TARGET_SCORE before MOVES_LIMIT successful swaps run out to win
## (`cleared`, wired to win() by MinigameLauncher); running out first is a
## real loss -- Reintentar deals a fresh board (no gold either way).

const COLS := 8
const ROWS := 8
const CELL_SIZE := 52.0
const MOVES_LIMIT := 20
const TARGET_SCORE := 300
const POINTS_PER_TILE := 10
const COLORS: Array[Color] = [
	Color(0.85, 0.25, 0.25),  # red
	Color(0.3, 0.8, 0.35),    # green
	Color(0.3, 0.55, 0.95),   # blue
	Color(0.9, 0.8, 0.2),     # yellow
	Color(0.6, 0.3, 0.85),    # purple
]
const REWARD := 30

signal cleared(reward: int)

## Tests set this true to skip real animation durations (see
## ArcadeMatch3Board.instant) -- a swap + cascade can genuinely take a
## couple of real seconds to play out, far too slow for a headless test.
var fast_forward := false

var _isometric: bool
var _board: ArcadeMatch3Board
var _selected := -1
var _busy := false
var _moves := MOVES_LIMIT
var _score := 0

var _moves_label: Label
var _score_label: Label
var _status: Label
var _lose_box: VBoxContainer


func _init(isometric: bool) -> void:
	_isometric = isometric


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 48)
	_moves_label = UiKit.label("", 18)
	_score_label = UiKit.label("", 18)
	stats.add_child(_moves_label)
	stats.add_child(_score_label)
	add_child(stats)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(board_wrap)

	_board = ArcadeMatch3Board.new()
	_board.cell_clicked.connect(_on_cell_clicked)
	board_wrap.add_child(_board)

	_status = UiKit.body_text("", 15, UiKit.LOCKED)
	add_child(_status)

	_lose_box = VBoxContainer.new()
	_lose_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_lose_box.hide()
	var retry := UiKit.button("Reintentar", 16)
	retry.pressed.connect(_new_game)
	_lose_box.add_child(retry)
	add_child(_lose_box)

	_new_game()


func _new_game() -> void:
	_board.instant = fast_forward
	_board.setup(COLS, ROWS, CELL_SIZE, _isometric, COLORS)
	_select(-1)
	_busy = false
	_moves = MOVES_LIMIT
	_score = 0
	_status.text = ""
	_lose_box.hide()
	_update_labels()


func _update_labels() -> void:
	_moves_label.text = Loc.t("Movimientos: %d") % _moves
	_score_label.text = Loc.t("Puntos: %d / %d") % [_score, TARGET_SCORE]


func _select(index: int) -> void:
	_selected = index
	_board.selected = index
	_board.queue_redraw()


func _on_cell_clicked(index: int) -> void:
	if _busy or _moves <= 0:
		return
	if _selected == -1 or _selected == index:
		_select(-1 if _selected == index else index)
		return
	if not _board.is_adjacent(_selected, index):
		_select(index)  # too far to swap -- just move the selection here
		return

	var a := _selected
	_select(-1)
	_busy = true
	var popped: int = await _board.try_swap(a, index)
	_busy = false
	if popped == 0:
		_status.text = Loc.t("Ese movimiento no forma un combo")
		return

	_moves -= 1
	_score += popped * POINTS_PER_TILE
	_status.text = ""
	_update_labels()
	if _score >= TARGET_SCORE:
		_status.text = Loc.t("¡Meta alcanzada!")
		cleared.emit(REWARD)
	elif _moves <= 0:
		_status.text = Loc.t("Sin movimientos -- no llegaste a la meta")
		_lose_box.show()
