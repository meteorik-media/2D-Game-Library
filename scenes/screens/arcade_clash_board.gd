class_name ArcadeClashBoard
extends Control
## The board for ArcadeClash (minigame_id "clash", shown to the player as
## "High Value Target" -- see MinigameLauncher.MINIGAMES) -- a single open
## COLS x ROWS battlefield (6x16) instead of Card Battler's lanes: a WATER
## strip runs across the middle (cols WATER_COL_START..WATER_COL_END, rows
## SAFE_ZONE_ROWS..ROWS-SAFE_ZONE_ROWS-1), and each side has its own
## SAFE_ZONE_ROWS-deep safe zone at its own edge (rows 0..SAFE_ZONE_ROWS-1
## for the enemy, ROWS-SAFE_ZONE_ROWS..ROWS-1 for the player) where its
## TOWER lives. A troop/building may be deployed anywhere across that
## side's own HALF of the board ("todo tu lado" -- the safe zone plus its
## own half of the contested zone up to the water), not just the safe zone
## itself -- see is_valid_deploy_cell(). Only relocating the TOWER stays
## scoped to just the safe zone -- see is_valid_tower_cell(). Also see
## is_water()/is_player_safe_zone()/is_enemy_safe_zone()/is_player_half()/
## is_enemy_half().
## Land layout, top to bottom (X land, O water):
##   XXXXXX  <- enemy safe zone (SAFE_ZONE_ROWS rows), enemy tower somewhere in here
##   XXOOXX  <- contested zone (ROWS - 2*SAFE_ZONE_ROWS rows) -- water down the middle
##   XXXXXX  <- player safe zone (SAFE_ZONE_ROWS rows), player tower somewhere in here
##
## Real time (tick(delta), same idea as ArcadeTowerDefenseBoard), and
## everything on the board -- a deployed troop, a deployed building, and
## each side's own TOWER -- is the same ArcadeClashUnit (a Battler-backed
## CharacterSprite), just a different Troop.kind:
##   &"tower"    -- exactly one per side (see setup()), never moves on its
##                  own (the "Mover Torre" action -- move_tower() --
##                  relocates it directly, anywhere still empty in its own
##                  safe zone). Destroying the opponent's is the win
##                  condition (tower_destroyed()).
##   &"building" -- deployed like a troop, but never moves either (its own
##                  `speed` is ignored) and self-destructs after its own
##                  Troop.lifespan seconds regardless of HP (see
##                  _tick_buildings()) -- a 0-attack one is a pure
##                  aggro-stealing shield instead of a turret, since
##                  nothing ever actually gets hit for 0 (Battler.take_damage()
##                  always deals at least 1 -- see _tick_stationary()'s own
##                  guard).
##   &"troop"    -- paths on its own (BFS over _is_passable(), scoped to its
##                  own Troop.domain -- &"land" never enters water, &"water"
##                  never leaves it, &"amphibious" crosses both, &"flying"
##                  ignores terrain AND buildings entirely, a straight line)
##                  toward the OPPOSING tower, UNLESS something enemy is
##                  already within its own Troop.attack_range -- then it
##                  just stops and fights whatever's nearest instead (see
##                  _nearest_enemy_in_range()/_fight()), same cooldown-driven
##                  combat every other minigame's towers/units already use
##                  here. A building placed in a chokepoint "steals aggro"
##                  for free this way -- it's simply the nearest enemy thing
##                  once something walks close enough, no separate priority
##                  system needed. A troop deployed in GUARD mode (see
##                   ArcadeClashUnit.guarding, the "Guardia" stance) never
##                   paths at all -- it holds its deploy cell and fights
##                   whatever wanders into range, like a building but
##                   permanent (a real defensive play for either side).
##
## This board only knows the grid/units/movement/combat -- energy, the
## deploy palette, and win/lose all live on ArcadeClash (same Board-owns-
## mechanics/Game-owns-bookkeeping split as every other minigame here);
## tower_destroyed() lets it react to a dead tower without knowing what
## "winning" even means.

signal tower_destroyed(is_player: bool)
signal cell_clicked(cell: Vector2i)

const COLS := 6
const ROWS := 16
## How many rows deep each side's own safe zone is, at its own edge of the
## board -- see the class doc's land layout.
const SAFE_ZONE_ROWS := 4
## The water strip's column span (inclusive), sitting inside the contested
## rows between the two safe zones.
const WATER_COL_START := 2
const WATER_COL_END := 3

## Where each side's tower starts (see setup()) -- roughly centered
## column-wise, one row in from its own zone's OUTER edge, near the center
## of the safe zone, so it isn't sitting flush against the board's own
## border.
const TOWER_COL := 2
const TOWER_ROW_INSET := 1

var cell_size: float
var isometric: bool
var origin: Vector2

## Every unit on the board, both sides, all 3 kinds, in one flat list --
## unlike Card Battler's per-lane depth slots, this is a genuinely open
## battlefield.
var _units: Array[ArcadeClashUnit] = []
var player_tower: ArcadeClashUnit
var enemy_tower: ArcadeClashUnit

## Same y_sort_enabled fix Card Battler needed -- a Control can't itself be
## y-sorted, but a y-sort Node2D nested inside one still works, so units
## always draw nearer-in-front regardless of deploy order.
var _units_layer: Node2D


func setup(p_cell_size: float, p_isometric: bool) -> void:
	for u: ArcadeClashUnit in _units:
		u.queue_free()
	_units.clear()

	cell_size = p_cell_size
	isometric = p_isometric
	origin = GridSkin.origin_offset(ROWS, cell_size, isometric)
	custom_minimum_size = GridSkin.board_size(COLS, ROWS, cell_size, isometric)

	if _units_layer == null:
		_units_layer = Node2D.new()
		_units_layer.y_sort_enabled = true
		add_child(_units_layer)

	var tower_troop := TroopDb.get_troop(TroopDb.TOWER_TROOP_ID)
	player_tower = _spawn_unit(Vector2(TOWER_COL, ROWS - 1 - TOWER_ROW_INSET), tower_troop, true)
	enemy_tower = _spawn_unit(Vector2(TOWER_COL, TOWER_ROW_INSET), tower_troop, false)

	queue_redraw()


static func is_water(cell: Vector2i) -> bool:
	return cell.y >= SAFE_ZONE_ROWS and cell.y < ROWS - SAFE_ZONE_ROWS \
			and cell.x >= WATER_COL_START and cell.x <= WATER_COL_END


static func is_player_safe_zone(cell: Vector2i) -> bool:
	return cell.y >= ROWS - SAFE_ZONE_ROWS


static func is_enemy_safe_zone(cell: Vector2i) -> bool:
	return cell.y < SAFE_ZONE_ROWS


## The player's own HALF of the board -- their safe zone plus their own
## half of the contested zone up to (and including, on their side of) the
## water. Deploying a troop/building is allowed anywhere in here, wider
## than just the safe zone -- see is_valid_deploy_cell().
static func is_player_half(cell: Vector2i) -> bool:
	return cell.y >= ROWS / 2


static func is_enemy_half(cell: Vector2i) -> bool:
	return cell.y < ROWS / 2


## Whether `is_player` may deploy a troop/building of `domain` to `cell`
## right now -- in bounds, inside its OWN HALF of the board (not just its
## safe zone -- "todo tu lado"; the safe zone alone is reserved for
## relocating the TOWER itself, see is_valid_tower_cell()), on terrain
## `domain` can actually stand on (a &"land" unit refuses water, a
## &"water" one refuses anything BUT water -- placing a water-exclusive
## unit like Barcaza on dry land left it permanently stuck, unable to path
## anywhere at all; &"amphibious"/&"flying" don't care), and not already
## sitting on another building/tower (see _occupant_at()).
func is_valid_deploy_cell(cell: Vector2i, is_player: bool, domain: StringName = &"land") -> bool:
	if cell.x < 0 or cell.x >= COLS or cell.y < 0 or cell.y >= ROWS:
		return false
	if is_player and not is_player_half(cell):
		return false
	if not is_player and not is_enemy_half(cell):
		return false
	var water := is_water(cell)
	if domain == &"land" and water:
		return false
	if domain == &"water" and not water:
		return false
	return _occupant_at(cell) == null


## Whether `is_player`'s TOWER may relocate to `cell` -- unlike a troop/
## building's own deploy rule above, this stays scoped to just that side's
## SAFE_ZONE_ROWS-deep safe zone, never the wider rest of its half.
func is_valid_tower_cell(cell: Vector2i, is_player: bool) -> bool:
	if cell.x < 0 or cell.x >= COLS or cell.y < 0 or cell.y >= ROWS:
		return false
	if is_player and not is_player_safe_zone(cell):
		return false
	if not is_player and not is_enemy_safe_zone(cell):
		return false
	return _occupant_at(cell) == null


## The stationary unit (a building or a tower -- troops keep moving, so
## they never "occupy" a cell for blocking purposes) sitting exactly at
## `cell`, or null.
func _occupant_at(cell: Vector2i) -> ArcadeClashUnit:
	for unit: ArcadeClashUnit in _units:
		if unit.kind != &"troop" and unit.cell == cell:
			return unit
	return null


## `guard` (troops only) deploys it in the "Guardia" stance -- see
## ArcadeClashUnit.guarding.
func spawn_player_unit(cell: Vector2i, troop: Troop, guard: bool = false) -> ArcadeClashUnit:
	return _spawn_unit(Vector2(cell), troop, true, guard)


func spawn_enemy_unit(cell: Vector2i, troop: Troop, guard: bool = false) -> ArcadeClashUnit:
	return _spawn_unit(Vector2(cell), troop, false, guard)


func _spawn_unit(pos: Vector2, troop: Troop, is_player: bool, guard: bool = false) -> ArcadeClashUnit:
	var unit := ArcadeClashUnit.new()
	var battler := Battler.new()
	battler.setup(troop.hp, troop.attack, troop.defense)
	unit.battler = battler
	unit.troop_id = troop.id
	unit.is_player = is_player
	unit.kind = troop.kind
	unit.domain = troop.domain
	unit.guarding = guard and troop.kind == &"troop"
	unit.lifespan_left = troop.lifespan
	unit.cell_pos = pos
	unit.cell = Vector2i(roundi(pos.x), roundi(pos.y))
	unit.setup(isometric, troop.color)
	unit.position = origin + GridSkin.cell_center(pos.x, pos.y, cell_size, isometric)
	_units_layer.add_child(unit)
	_units.append(unit)
	return unit


## Relocates `is_player`'s own tower to `cell` -- the "Mover Torre" action's
## whole effect (ArcadeClash owns charging its own energy cost; this only
## ever applies the move, never rejects on cost, same split as everywhere
## else here). Returns whether it actually moved.
func move_tower(is_player: bool, cell: Vector2i) -> bool:
	if not is_valid_tower_cell(cell, is_player):
		return false
	var tower := player_tower if is_player else enemy_tower
	tower.cell_pos = Vector2(cell)
	tower.cell = cell
	tower.path.clear()
	tower.position = origin + GridSkin.cell_center(cell.x, cell.y, cell_size, isometric)
	return true


## How many of `is_player` own defenders (a guarding troop or a building)
## sit within `radius` cells of `center` -- what the AI checks before
## deciding whether it still needs to post a guard near its own tower.
func count_guards_near(is_player: bool, center: Vector2, radius: float) -> int:
	var n := 0
	for unit: ArcadeClashUnit in _units:
		if unit.is_player != is_player or unit.battler.is_dead():
			continue
		if (unit.guarding or unit.kind == &"building") and unit.cell_pos.distance_to(center) <= radius:
			n += 1
	return n


func count(is_player: bool, kind: StringName = &"") -> int:
	var n := 0
	for unit: ArcadeClashUnit in _units:
		if unit.is_player == is_player and (kind == &"" or unit.kind == kind):
			n += 1
	return n


## An artillery card's whole effect (Troop.kind &"artillery", never placed
## on the board as a unit itself): instant `damage` to every troop/building
## -- EITHER side, never a tower -- within `radius` cells of `cell`. Cast
## anywhere on the board; unlike spawning a unit there's no deploy-cell
## restriction at all (ArcadeClash owns charging its own energy cost, same
## split as everywhere else here).
func cast_artillery(cell: Vector2i, damage: int, radius: float) -> void:
	var center := Vector2(cell)
	for unit: ArcadeClashUnit in _units.duplicate():
		if unit.kind == &"tower" or unit.battler.is_dead():
			continue
		if unit.cell_pos.distance_to(center) > radius:
			continue
		unit.battler.take_damage(damage)
		if unit.battler.is_dead():
			_remove_unit(unit)
		else:
			unit.queue_redraw()
	queue_redraw()


## Advances the whole simulation by `delta` seconds: buildings' own
## lifespan countdown, then every unit either fights whatever's in range or
## (a troop only) keeps heading for the opposing tower. Called every real
## frame during actual play (ArcadeClash._process()); tests call it
## directly with a chosen delta.
func tick(delta: float) -> void:
	_tick_buildings(delta)
	for unit: ArcadeClashUnit in _units.duplicate():
		if not is_instance_valid(unit) or unit.battler.is_dead():
			continue
		if unit.kind == &"troop" and not unit.guarding:
			_tick_troop(unit, delta)
		else:
			_tick_stationary(unit, delta)
	queue_redraw()


func _tick_buildings(delta: float) -> void:
	for unit: ArcadeClashUnit in _units.duplicate():
		if unit.kind != &"building":
			continue
		unit.lifespan_left -= delta
		if unit.lifespan_left <= 0.0:
			_remove_unit(unit)


func _tick_troop(unit: ArcadeClashUnit, delta: float) -> void:
	var troop := TroopDb.get_troop(unit.troop_id)
	var target := _nearest_enemy_in_range(unit, troop.attack_range)
	if target != null:
		_fight(unit, target, troop, delta)
		return

	var goal: ArcadeClashUnit = enemy_tower if unit.is_player else player_tower
	if unit.domain == &"flying":
		_move_flying(unit, goal.cell, troop.speed, delta)
		return

	if not unit.path.is_empty() and _occupant_at(unit.path[0]) != null:
		unit.path.clear()  # something (a building) got in the way -- replan below
	if unit.path.is_empty():
		unit.path = _find_path(unit.cell, goal.cell, unit.domain)
		if unit.path.is_empty():
			unit.play_idle()  # genuinely stuck -- shouldn't happen on this map, but don't crash if it does
			return
	_move_along_path(unit, troop.speed, delta)


## A building/tower (or a guarding troop) never moves -- the only thing it can do each tick is
## fight whatever's in range (a turret building/tower with a real
## `attack`), or just sit there as a target (a 0-attack shield/tower).
func _tick_stationary(unit: ArcadeClashUnit, delta: float) -> void:
	if unit.battler.attack <= 0:
		return
	var troop := TroopDb.get_troop(unit.troop_id)
	var target := _nearest_enemy_in_range(unit, troop.attack_range)
	if target == null:
		unit.play_idle()
		return
	_fight(unit, target, troop, delta)


func _nearest_enemy_in_range(unit: ArcadeClashUnit, attack_range: float) -> ArcadeClashUnit:
	var best: ArcadeClashUnit = null
	var best_dist := INF
	for other: ArcadeClashUnit in _units:
		if other == unit or other.is_player == unit.is_player or other.battler.is_dead():
			continue
		var dist: float = unit.cell_pos.distance_to(other.cell_pos)
		if dist <= attack_range and dist < best_dist:
			best_dist = dist
			best = other
	return best


## `unit` trades a hit with `target` on ITS OWN attack_cooldown -- called
## once per unit per tick, so every unit's cooldown runs independently at
## its own pace, same idea as every other cooldown-driven fight here.
func _fight(unit: ArcadeClashUnit, target: ArcadeClashUnit, troop: Troop, delta: float) -> void:
	unit.attack_cooldown_left = maxf(0.0, unit.attack_cooldown_left - delta)
	if unit.attack_cooldown_left > 0.0:
		unit.play_idle()
		return
	unit.play_attack(GridSkin.facing_from_delta(target.position - unit.position, isometric))
	target.battler.take_damage(unit.battler.attack)
	target.queue_redraw()
	unit.attack_cooldown_left = troop.attack_cooldown
	if target.battler.is_dead():
		_remove_unit(target)


func _remove_unit(unit: ArcadeClashUnit) -> void:
	_units.erase(unit)
	if unit == player_tower:
		tower_destroyed.emit(true)
	elif unit == enemy_tower:
		tower_destroyed.emit(false)
	unit.die()


func _move_along_path(unit: ArcadeClashUnit, speed: float, delta: float) -> void:
	var target_pos := Vector2(unit.path[0])
	var to_target := target_pos - unit.cell_pos
	var dist := to_target.length()
	var step := speed * delta
	if step >= dist or dist <= 0.0001:
		unit.cell_pos = target_pos
		unit.cell = unit.path[0]
		unit.path.pop_front()
	else:
		unit.cell_pos += to_target.normalized() * step
	_sync_unit_position(unit)


## Flying ignores the grid entirely -- a straight line to wherever its
## target actually is right now, terrain/buildings be damned.
func _move_flying(unit: ArcadeClashUnit, goal_cell: Vector2i, speed: float, delta: float) -> void:
	var goal_pos := Vector2(goal_cell)
	var to_goal := goal_pos - unit.cell_pos
	var dist := to_goal.length()
	var step := speed * delta
	if step >= dist or dist <= 0.0001:
		unit.cell_pos = goal_pos
	else:
		unit.cell_pos += to_goal.normalized() * step
	unit.cell = Vector2i(roundi(unit.cell_pos.x), roundi(unit.cell_pos.y))
	_sync_unit_position(unit)


func _sync_unit_position(unit: ArcadeClashUnit) -> void:
	var from_pos := unit.position
	var to_pos := origin + GridSkin.cell_center(unit.cell_pos.x, unit.cell_pos.y, cell_size, isometric)
	unit.position = to_pos
	if to_pos != from_pos:
		unit.face_moving(GridSkin.facing_from_delta(to_pos - from_pos, isometric))


## Whether `cell` is open ground for `domain` -- water blocks &"land",
## anything but water blocks &"water", &"amphibious" only ever cares about
## occupancy, and this is never even called for &"flying" (see _tick_troop()).
func _is_passable(cell: Vector2i, domain: StringName) -> bool:
	var water := is_water(cell)
	if domain == &"land" and water:
		return false
	if domain == &"water" and not water:
		return false
	return _occupant_at(cell) == null


## Plain 4-directional BFS (shortest path on this small, uniform-cost grid
## -- COLS*ROWS is 96 cells, trivially cheap even recomputed often) from
## `from` to `to`, scoped to `domain`'s own passability. `to` itself is
## always treated as reachable even if it's actually occupied (the goal is
## always a tower's own cell) -- a walking unit never needs to actually
## complete that last step, since _tick_troop() stops it via attack_range
## well before it would. Returns the ordered cells to visit (nearest
## first), or an empty array if truly no route exists.
func _find_path(from: Vector2i, to: Vector2i, domain: StringName) -> Array[Vector2i]:
	if from == to:
		return []
	var came_from := {from: from}
	var frontier: Array[Vector2i] = [from]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if current == to:
			break
		for d in dirs:
			var next: Vector2i = current + d
			if came_from.has(next):
				continue
			if next.x < 0 or next.x >= COLS or next.y < 0 or next.y >= ROWS:
				continue
			if next != to and not _is_passable(next, domain):
				continue
			came_from[next] = current
			frontier.append(next)
	if not came_from.has(to):
		return []
	var path: Array[Vector2i] = []
	var step := to
	while step != from:
		path.push_front(step)
		step = came_from[step]
	return path


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event.position - origin
	for row in ROWS:
		for col in COLS:
			if Geometry2D.is_point_in_polygon(point, GridSkin.cell_polygon(col, row, cell_size, isometric)):
				accept_event()
				cell_clicked.emit(Vector2i(col, row))
				return


func _draw() -> void:
	draw_set_transform(origin)
	for row in ROWS:
		for col in COLS:
			var cell := Vector2i(col, row)
			var color: Color
			if is_water(cell):
				color = Color(0.15, 0.35, 0.55)
			elif is_player_safe_zone(cell):
				color = Color(0.22, 0.26, 0.36)
			elif is_enemy_safe_zone(cell):
				color = Color(0.36, 0.24, 0.24)
			else:
				color = Color(0.24, 0.24, 0.27)
			GridSkin.draw_cell(self, col, row, cell_size, isometric, color)
	draw_set_transform(Vector2.ZERO)
