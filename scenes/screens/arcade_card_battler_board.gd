class_name ArcadeCardBattlerBoard
extends Control
## The board for ArcadeCardBattler (minigame_id "card_battler") -- a `cols` x
## 6 grid (diamond cells in Isometric, square in Top-Down, same GridSkin
## convention as every other minigame board): 3 rows of DEPTH (front/mid/
## back) per side, the two sides' front rows sitting on the middle line
## (rows DEPTH_COUNT-1 and DEPTH_COUNT) so they face off directly, backs on
## the board's outer edges. Each (lane, depth) slot holds AT MOST one unit
## (ArcadeCardBattlerUnit, a real Battler-backed CharacterSprite, same
## "walking NPC" treatment as ArcadeTowerDefenseTower/-Enemy).
##
## Turn-based, not real-time (unlike Tower Defense/Runner), and turns
## genuinely ALTERNATE between sides now -- a coin flip at
## match start (see ArcadeCardBattler._new_game()) can hand either side the
## slight edge of acting first, instead of the player always resolving
## before the enemy at every depth. The owning ArcadeCardBattler places that
## side's cards into empty (lane, depth) slots on ITS OWN side only, then
## calls resolve_side(is_player) once per turn -- the OTHER side's units sit
## completely idle until their own next turn comes around. Per lane, depth 0
## (front) to 2 (back), the acting side's occupied slots each act once
## ("un ataque de cada uno presente, pero solo del lado en turno"):
##   - melee/ranged units attack the OTHER side's current FRONTMOST occupied
##     unit in that lane (the "tank") -- if that unit dies mid-resolution (an
##     earlier, more-forward slot on the SAME acting side already killed it
##     this same turn), a later slot's attack lands on whichever unit is now
##     frontmost instead. If the other side has no unit anywhere in the lane,
##     the attack lands directly on that side's own life total instead (see
##     resolve_side()'s returned total).
##   - healer units don't attack at all -- they heal every living ally in
##     their OWN lane (including themselves) by their own `attack` stat,
##     repurposed as heal power (see Card.unit_type/_apply_heal()).
## This board only knows lanes/units/combat math -- life totals, energy,
## hands/decks, whose turn it is, and win/lose all live on ArcadeCardBattler
## (same Board-owns-mechanics/Game-owns-bookkeeping split as every other
## minigame here).

signal lane_clicked(lane: int, depth: int, is_player_row: bool)
## Emits the unit currently under the mouse, or null once it's over an empty
## cell or off the board entirely -- ArcadeCardBattler listens to show/hide
## its stat tooltip (see _gui_input()'s mouse-motion handling below).
signal unit_hovered(unit: ArcadeCardBattlerUnit)

const DEPTH_FRONT := 0
const DEPTH_MID := 1
const DEPTH_BACK := 2
const DEPTH_COUNT := 3
const ROWS := DEPTH_COUNT * 2

## Extra headroom above row 0, as a multiple of `cell_size` -- a unit's own
## sprite (lifted well above its nominal grid position by CharacterSprite's
## feet-anchor offset, see ArcadeCardBattlerUnit's class doc) plus its
## floating health bar can overshoot the board's own top edge by close to a
## full cell at ArcadeCardBattler.ISO_CELL_SIZE's bigger scale, poking up
## into the header UI above the board once actually seen. Padding
## `origin`/custom_minimum_size by this (see setup()) instead of a flat pixel
## constant keeps it correct at any cell_size, Top-Down's small one included.
const TOP_PADDING_RATIO := 1.0

var cols: int
var cell_size: float
var isometric: bool
var origin: Vector2

## lane (int) -> {"player": Array[ArcadeCardBattlerUnit or null] (size
## DEPTH_COUNT, index 0 = front), "enemy": same shape}
var _lanes: Array[Dictionary] = []

## Every unit is a child of THIS, not of the board Control directly -- a
## Control can't itself be y-sorted, but a y_sort_enabled Node2D nested
## inside one still sorts its own CanvasItem children by on-screen Y just
## fine. Without it, units drew in whatever order they were ADDED
## (place_player_unit()/place_enemy_unit() call order) instead of by depth,
## so a back-row unit placed after a front-row one would wrongly draw ON TOP
## of it in Isometric -- row_for()'s Y already
## increases from back to front on both sides, so plain Y-sort is exactly
## the "nearer the viewer draws on top" rule Isometric needs here.
var _units_layer: Node2D

## The last unit unit_hovered() reported, so it only re-emits on an actual
## change (moving the mouse within the same occupied cell shouldn't spam it).
var _last_hovered: ArcadeCardBattlerUnit = null


func setup(p_cols: int, p_cell_size: float, p_isometric: bool) -> void:
	_last_hovered = null
	for slot: Dictionary in _lanes:
		for key in ["player", "enemy"]:
			var arr: Array = slot[key]
			for u: ArcadeCardBattlerUnit in arr:
				if u != null:
					u.queue_free()

	cols = p_cols
	cell_size = p_cell_size
	isometric = p_isometric
	_lanes.clear()
	for i in cols:
		var player_slots: Array[ArcadeCardBattlerUnit] = [null, null, null]
		var enemy_slots: Array[ArcadeCardBattlerUnit] = [null, null, null]
		_lanes.append({"player": player_slots, "enemy": enemy_slots})
	var top_padding := cell_size * TOP_PADDING_RATIO
	origin = GridSkin.origin_offset(ROWS, cell_size, isometric) + Vector2(0, top_padding)
	custom_minimum_size = GridSkin.board_size(cols, ROWS, cell_size, isometric) + Vector2(0, top_padding)

	if _units_layer == null:
		_units_layer = Node2D.new()
		_units_layer.y_sort_enabled = true
		add_child(_units_layer)
		mouse_exited.connect(func() -> void: _set_hovered(null))

	queue_redraw()


## The board row a (is_player, depth) slot sits on -- the two front rows
## (depth 0) meet on the middle line, backs (depth 2) sit on the board's
## outer top/bottom edge.
static func row_for(is_player: bool, depth: int) -> int:
	return DEPTH_COUNT + depth if is_player else DEPTH_COUNT - 1 - depth


func has_player_unit(lane: int, depth: int) -> bool:
	if lane < 0 or lane >= cols or depth < 0 or depth >= DEPTH_COUNT:
		return false
	return _lanes[lane]["player"][depth] != null


func has_enemy_unit(lane: int, depth: int) -> bool:
	if lane < 0 or lane >= cols or depth < 0 or depth >= DEPTH_COUNT:
		return false
	return _lanes[lane]["enemy"][depth] != null


func place_player_unit(lane: int, depth: int, card: Card) -> void:
	_lanes[lane]["player"][depth] = _spawn_unit(lane, row_for(true, depth), card)


func place_enemy_unit(lane: int, depth: int, card: Card) -> void:
	_lanes[lane]["enemy"][depth] = _spawn_unit(lane, row_for(false, depth), card)


func _spawn_unit(lane: int, row: int, card: Card) -> ArcadeCardBattlerUnit:
	var unit := ArcadeCardBattlerUnit.new()
	var battler := Battler.new()
	battler.setup(card.hp, card.attack, card.defense)
	unit.battler = battler
	unit.card_id = card.id
	unit.setup(isometric, card.color, cell_size)
	unit.position = origin + GridSkin.cell_center(lane, row, cell_size, isometric)
	_units_layer.add_child(unit)
	return unit


## The depth of `lane`'s frontmost occupied slot on the given side, or -1 if
## every slot in that lane on that side is empty.
func _frontmost_depth(lane: int, is_player: bool) -> int:
	var arr: Array = _lanes[lane]["player" if is_player else "enemy"]
	for d in DEPTH_COUNT:
		if arr[d] != null:
			return d
	return -1


func _facing_towards(lane: int, from_row: int, to_row: int) -> String:
	var delta: Vector2 = GridSkin.cell_center(lane, to_row, cell_size, isometric) \
			- GridSkin.cell_center(lane, from_row, cell_size, isometric)
	return GridSkin.facing_from_delta(delta, isometric)


## Resolves ONE side's turn across every lane -- see the class doc. Only
## `is_player`'s units act (front to back, cascading to whichever enemy unit
## is frontmost at the moment each one swings); the other side's units sit
## untouched until their own turn. Returns the UNBLOCKED damage this turn
## dealt straight to the OTHER side's own life total (the owning
## ArcadeCardBattler applies it; this board has no idea what "life" even is).
func resolve_side(is_player: bool) -> int:
	var to_opponent := 0
	var side := "player" if is_player else "enemy"
	for lane in cols:
		for depth in DEPTH_COUNT:
			var actor: ArcadeCardBattlerUnit = _lanes[lane][side][depth]
			if actor != null:
				to_opponent += _resolve_action(lane, depth, is_player, actor)
	return to_opponent


## Plays `actor`'s one action for this round and returns the unblocked
## damage (if any) it dealt straight to the OTHER side's life total -- 0 for
## a heal, or for an attack that landed on a unit instead of life.
func _resolve_action(lane: int, actor_depth: int, is_player: bool, actor: ArcadeCardBattlerUnit) -> int:
	var card := CardDb.get_card(actor.card_id)
	var actor_row := row_for(is_player, actor_depth)

	if card.unit_type == &"healer":
		_apply_heal(lane, is_player, actor)
		actor.play_heal()
		return 0

	var target_side := "enemy" if is_player else "player"
	var target_depth := _frontmost_depth(lane, not is_player)
	if target_depth == -1:
		actor.play_attack(_facing_towards(lane, actor_row, row_for(not is_player, DEPTH_FRONT)))
		return actor.battler.attack

	var target: ArcadeCardBattlerUnit = _lanes[lane][target_side][target_depth]
	actor.play_attack(_facing_towards(lane, actor_row, row_for(not is_player, target_depth)))
	target.battler.take_damage(actor.battler.attack)
	target.queue_redraw()  # its health bar reflects the hit immediately
	if target.battler.is_dead():
		target.die()
		_lanes[lane][target_side][target_depth] = null
		if target == _last_hovered:
			_set_hovered(null)  # about to be queue_free()'d -- don't leave the tooltip pointed at it
	return 0


## Heals every living unit in `actor`'s own lane and side (itself included)
## by its own `attack` stat, repurposed as heal power.
func _apply_heal(lane: int, is_player: bool, actor: ArcadeCardBattlerUnit) -> void:
	var allies: Array = _lanes[lane]["player" if is_player else "enemy"]
	for ally: ArcadeCardBattlerUnit in allies:
		if ally != null:
			ally.battler.heal(actor.battler.attack)
			ally.queue_redraw()  # its health bar reflects the heal immediately


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover(event.position)
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event.position - origin
	for row in ROWS:
		for col in cols:
			if Geometry2D.is_point_in_polygon(point, GridSkin.cell_polygon(col, row, cell_size, isometric)):
				accept_event()
				var is_player_row := row >= DEPTH_COUNT
				var depth := (row - DEPTH_COUNT) if is_player_row else (DEPTH_COUNT - 1 - row)
				lane_clicked.emit(col, depth, is_player_row)
				return


## Same cell hit-test as the click handler above, but reporting whatever
## unit (if any) sits in the cell under the mouse instead of placing/acting.
func _update_hover(mouse_pos: Vector2) -> void:
	var point := mouse_pos - origin
	for row in ROWS:
		for col in cols:
			if Geometry2D.is_point_in_polygon(point, GridSkin.cell_polygon(col, row, cell_size, isometric)):
				var is_player_row := row >= DEPTH_COUNT
				var depth := (row - DEPTH_COUNT) if is_player_row else (DEPTH_COUNT - 1 - row)
				_set_hovered(_lanes[col]["player" if is_player_row else "enemy"][depth])
				return
	_set_hovered(null)


func _set_hovered(unit: ArcadeCardBattlerUnit) -> void:
	if unit == _last_hovered:
		return
	_last_hovered = unit
	unit_hovered.emit(unit)


func _draw() -> void:
	draw_set_transform(origin)
	for row in ROWS:
		for col in cols:
			var is_player_row := row >= DEPTH_COUNT
			var is_front := row == DEPTH_COUNT - 1 or row == DEPTH_COUNT
			var base := Color(0.22, 0.26, 0.36) if is_player_row else Color(0.36, 0.24, 0.24)
			GridSkin.draw_cell(self, col, row, cell_size, isometric, base.lightened(0.18) if is_front else base)
	draw_set_transform(Vector2.ZERO)
