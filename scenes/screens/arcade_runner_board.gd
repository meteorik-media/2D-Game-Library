class_name ArcadeRunnerBoard
extends Control
## The board for ArcadeRunner (minigame_id "runner") -- LANES columns x
## VISIBLE_ROWS rows, drawn the GridSkin way (a diamond in Isometric, a
## square in Top-Down, same convention as every other minigame board), so
## Top-Down reads as straight vertical lanes and Isometric as diagonal lanes
## along the same screen axes iso player movement already uses -- no extra
## per-shape code needed, GridSkin's own cell_center()/cell_polygon() already
## do that (see the class doc there). `cell_size` is a plain caller-chosen
## number, not a fixed constant here -- ArcadeRunner passes a bigger one for
## Isometric specifically (see its own ISO_CELL_SIZE), since board_size()'s
## diamond footprint comes out much shorter than Top-Down's square one for
## the SAME cell_size (roughly half as tall for the same cols/rows), which
## read as "the whole game is tiny" next to the rest of the fullscreen panel
## once actually seen on screen. A Control's `scale` doesn't work
## for this -- CenterContainer (this board's parent) resets a managed
## child's scale back to 1.0 every layout pass, found by actually checking
## it frame-by-frame after a first attempt silently did nothing on screen.
##
## Runs continuously in real time (tick(delta), same idea as
## ArcadeTowerDefenseBoard) rather than turn by turn: obstacles spawn at
## row -1 (one row off the board, so they visibly scroll on) and advance
## toward the player's fixed row (PLAYER_ROW, the row closest to the
## viewer) at whatever speed the owning ArcadeRunner passes in -- that
## outer game owns spawn timing/difficulty ramp, this board only owns lane
## math/collision, same Board-owns-mechanics/Game-owns-bookkeeping split as
## every other minigame here.
##
## The player (`player`, an ArcadeRunnerPlayer -- a real "walking NPC", not a
## flat shape) sits fixed at PLAYER_ROW and only ever moves LATERALLY between
## lanes (`lane`, the authoritative target; `_visual_lane` slides toward it
## over LANE_SLIDE_SPEED so a lane change reads as a run, not a teleport) --
## or jumps in place (jump(), forwarded to the player -- see
## ArcadeRunnerPlayer.jump()). Obstacles stay flat GridSkin.draw_block()s
## (like Match-3/Shooter's own tiles) -- the ask for real NPC units was
## specifically for Tower Defense's towers/enemies, not every future
## minigame's every element.
##
## Every hazard has a `height` (LOW_HEIGHT or HIGH_HEIGHT, in cell-heights --
## see draw_block()'s own `height` param): a LOW one can be jumped over
## (the player takes no hit if it's mid-jump -- see is_player_jumping() --
## when the hazard reaches PLAYER_ROW), a HIGH one can't be, regardless of
## jump state, so lane-dodging is still sometimes the only way through.
## Coins ignore jump state entirely -- always collected if they're in the
## player's lane when they arrive, jumping or not.
##
## An obstacle crossing PLAYER_ROW this tick is resolved exactly once (hit
## test against `lane`, the authoritative target -- not the mid-slide visual
## position) and removed either way: a HAZARD the player didn't/couldn't
## jump emits `hazard_hit`, a COIN emits `coin_collected`; anything in
## another lane just passes by unresolved.

signal hazard_hit
signal coin_collected
signal lane_clicked(lane: int)

enum ObstacleType { HAZARD, COIN }

const LANES := 3
const VISIBLE_ROWS := 6

## In cell-heights (see draw_block()) -- LOW is jumpable, HIGH never is.
## HIGH_HEIGHT is capped well under 2.0 on purpose: GridSkin's Top-Down
## bevel fakes height by shrinking the top face's own visible slice by
## `height` (see _draw_bevel()'s `lip`), which INVERTS into a degenerate,
## even THINNER-looking sliver once height pushes lip past half the cell
## -- found by actually trying HIGH_HEIGHT 3.0 and seeing the "taller"
## block render smaller than the short one. TALL_HAZARD_COLOR (below) is
## what actually carries "more marked" in Top-Down; this only needs to stay
## safely on the right side of that limit while still reading as visibly
## taller in Isometric, where a real cube has no such ceiling.
const LOW_HEIGHT := 1.0
const HIGH_HEIGHT := 1.7

const HAZARD_COLOR := Color(0.85, 0.25, 0.25)
## A visibly different (not just taller) color for a HIGH hazard, on top of
## HIGH_HEIGHT's own bigger lift -- Top-Down's bevel-lip height difference
## alone read as too subtle to reliably notice at a glance, so a
## HIGH hazard is now unmistakable by color too, in either world shape.
const TALL_HAZARD_COLOR := Color(0.55, 0.1, 0.65)
const COIN_COLOR := Color(0.95, 0.85, 0.25)
## Lanes/second the player's drawn position slides toward `lane` -- fast
## enough to feel snappy without being a flat teleport.
const LANE_SLIDE_SPEED := 10.0
## Below this, the slide is considered "arrived" -- switches the player back
## to facing forward_direction instead of the (now near-zero) slide direction.
const ARRIVED_EPSILON := 0.02

var cols: int
var rows: int
var cell_size: float
var isometric: bool
var origin: Vector2
## The row the player -- and every obstacle's resolution check -- sits on;
## always the last row (closest to the viewer).
var player_row: int

var player: ArcadeRunnerPlayer
## Authoritative target lane (0..cols-1) -- what obstacles are actually hit
## tested against.
var lane := 0
## Current drawn lane, sliding toward `lane` every tick() -- purely visual.
var _visual_lane := 0.0

## Array of {"lane": int, "row": float, "type": ObstacleType, "height": float}
var obstacles: Array[Dictionary] = []


func setup(p_cols: int, p_rows: int, p_cell_size: float, p_isometric: bool) -> void:
	if player:
		player.queue_free()
	obstacles.clear()

	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	isometric = p_isometric
	player_row = rows - 1
	lane = cols / 2
	_visual_lane = float(lane)

	origin = GridSkin.origin_offset(rows, cell_size, isometric)
	custom_minimum_size = GridSkin.board_size(cols, rows, cell_size, isometric)

	var forward: String = GridSkin.facing_from_delta(
			GridSkin.cell_center(lane, player_row - 1, cell_size, isometric) - GridSkin.cell_center(lane, player_row, cell_size, isometric),
			isometric)
	player = ArcadeRunnerPlayer.new()
	player.setup(isometric, Color(0.35, 0.65, 0.95), forward, cell_size)
	player.position = origin + GridSkin.cell_center(_visual_lane, player_row, cell_size, isometric)
	add_child(player)
	queue_redraw()


func set_lane(p_lane: int) -> void:
	lane = clampi(p_lane, 0, cols - 1)


func move_left() -> void:
	set_lane(lane - 1)


func move_right() -> void:
	set_lane(lane + 1)


func jump() -> void:
	player.jump()


func is_player_jumping() -> bool:
	return player.is_jumping()


## Adds one obstacle at `lane`, one row off the board so it visibly scrolls
## on instead of popping into view -- the caller (ArcadeRunner) decides
## which lane, type, and (for a hazard) height, and how often, same as
## ArcadeTowerDefenseBoard.spawn_enemy() takes its stats from the caller
## rather than rolling its own. `height` is ignored for a COIN (always
## collectible regardless of jump state).
func spawn_obstacle(p_lane: int, type: ObstacleType, height: float = LOW_HEIGHT) -> void:
	obstacles.append({"lane": clampi(p_lane, 0, cols - 1), "row": -1.0, "type": type, "height": height})


## Advances the whole simulation by `delta` seconds at `speed` (rows/second):
## counts down the player's jump (if any), slides it toward its target
## lane, scrolls every obstacle forward, and resolves (hit test + remove)
## any obstacle that crosses the player's row this tick. Called every real
## frame during actual play (ArcadeRunner._process()); tests call it
## directly with a chosen delta.
func tick(delta: float, speed: float) -> void:
	player.tick(delta)
	_slide_player(delta)

	for i in range(obstacles.size() - 1, -1, -1):
		var obstacle: Dictionary = obstacles[i]
		var old_row: float = obstacle["row"]
		var new_row: float = old_row + speed * delta
		obstacle["row"] = new_row
		obstacles[i] = obstacle
		if old_row < float(player_row) and new_row >= float(player_row):
			_resolve(obstacle)
			obstacles.remove_at(i)

	queue_redraw()


func _slide_player(delta: float) -> void:
	var target := float(lane)
	if absf(target - _visual_lane) <= ARRIVED_EPSILON:
		_visual_lane = target
		if not player.is_jumping():
			player.face_forward()
	else:
		var from_pos := GridSkin.cell_center(_visual_lane, player_row, cell_size, isometric)
		var step := clampf(target - _visual_lane, -LANE_SLIDE_SPEED * delta, LANE_SLIDE_SPEED * delta)
		_visual_lane += step
		var to_pos := GridSkin.cell_center(_visual_lane, player_row, cell_size, isometric)
		if not player.is_jumping():
			player.face(GridSkin.facing_from_delta(to_pos - from_pos, isometric))
	player.position = origin + GridSkin.cell_center(_visual_lane, player_row, cell_size, isometric)


## A COIN always resolves as collected if it's in the player's lane,
## jumping or not. A HAZARD only resolves as harmless if it's LOW height AND
## the player is mid-jump right now -- a HIGH one always hits regardless,
## since jumping only clears one block's worth of height, not two.
func _resolve(obstacle: Dictionary) -> void:
	if obstacle["lane"] != lane:
		return
	if obstacle["type"] == ObstacleType.COIN:
		coin_collected.emit()
		return
	if float(obstacle["height"]) <= LOW_HEIGHT and player.is_jumping():
		return
	player.hit_feedback()
	hazard_hit.emit()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event.position - origin
	for row in rows:
		for col in cols:
			if Geometry2D.is_point_in_polygon(point, GridSkin.cell_polygon(col, row, cell_size, isometric)):
				accept_event()
				lane_clicked.emit(col)
				return


func _draw() -> void:
	draw_set_transform(origin)
	for row in rows:
		for col in cols:
			# Alternating per-lane shade (not per-row) so the 3 lanes read as
			# distinct corridors instead of a flat undifferentiated grid.
			var shade := Color(0.24, 0.26, 0.3) if col % 2 == 0 else Color(0.2, 0.22, 0.25)
			GridSkin.draw_cell(self, col, row, cell_size, isometric, shade)
	# Painter's algorithm: GridSkin's isometric y is affine in (col + row), so
	# drawing back-to-front by that same sum (ascending) means a nearer
	# obstacle's cube always overpaints whatever's actually behind it on
	# screen -- without this, obstacles drew in plain array (spawn) order,
	# which could put a FURTHER one on top of a NEARER one whenever their
	# on-screen footprints overlapped (2 hazards a lane apart, close in row),
	# clipping through it instead of being correctly occluded. A no-op sort
	# in Top-Down (nothing there ever bleeds outside its own cell -- see
	# GridSkin.draw_block()'s own doc on _draw_bevel()'s height ceiling).
	var sorted_obstacles := obstacles.duplicate()
	sorted_obstacles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["lane"] + a["row"]) < (b["lane"] + b["row"]))
	for obstacle: Dictionary in sorted_obstacles:
		var row: float = obstacle["row"]
		if row < 0.0 or row > float(rows - 1):
			continue
		var height: float = obstacle["height"] if obstacle["type"] == ObstacleType.HAZARD else LOW_HEIGHT
		var color: Color = COIN_COLOR
		if obstacle["type"] == ObstacleType.HAZARD:
			color = TALL_HAZARD_COLOR if height > LOW_HEIGHT else HAZARD_COLOR
		GridSkin.draw_block(self, obstacle["lane"], row, cell_size, isometric, color, height)
	draw_set_transform(Vector2.ZERO)
