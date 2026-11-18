class_name ArcadeTowerDefenseBoard
extends Control
## The board for ArcadeTowerDefense (minigame_id "tower_defense") -- grid
## cells drawn the GridSkin way (a diamond in Isometric, a square in
## Top-Down), same convention as every other minigame board, but towers and
## enemies are real nodes (ArcadeTowerDefenseTower/-Enemy, both a tinted
## CharacterSprite -- the same "Template" sheet set every NPC in the game
## already uses) rather than flat drawn shapes. Runs continuously in real
## time (tick()) rather than turn by turn like Match-3/Shooter: enemies walk
## a fixed U-shaped path (`path`, see _build_u_path() -- down the left side,
## across the bottom, up the right side, leaving the middle open to build
## in), towers placed on any OTHER cell auto-attack whatever's in their
## range on their own cooldown -- classic tower defense. spawn_enemy()'s
## `tough` param builds a darker-red, tankier variant (more HP, some
## defense) instead of the plain one.
##
## `path` is an ordered Array[Vector2i] of board cells; an enemy's
## `progress` (see ArcadeTowerDefenseEnemy) is a float INDEX into it --
## _grid_pos_at() interpolates between consecutive path cells (and a step
## past either end, so a spawned/leaking enemy visibly walks on/off instead
## of popping in place) to get its actual (col, row) position each tick.
## Distance/range checks (targeting) work in this same (col, row) space,
## independent of Isometric/Top-Down's different on-screen skew -- see
## GridSkin, whose affine cell_center() is the only place shape matters.
##
## See TOWER_STATS and _fire_tower() for the 3 attack styles:
##   MELEE  -- instant hit on the single most-advanced enemy in range, a
##             real Attack swing aimed at it.
##   RANGED -- same targeting, but the damage doesn't land until a
##             projectile (`projectiles`, still a simple drawn dot -- the
##             player's request was for towers/enemies to be real NPCs, not
##             for the fireball itself to be one) finishes flying there.
##   AOE    -- hits EVERY enemy within its (larger) range at once, paired
##             with a Jump animation and an expanding ring (`_rings`).
##
## `enemy_killed`/`enemy_leaked` let the owning ArcadeTowerDefense (lives,
## energy, wave bookkeeping) react without this board knowing anything about
## waves or currency.
##
## A placed tower can also be leveled up on 2 independent tracks
## (UpgradeTrack) -- SPEED shrinks its cooldown, POWER grows its attack,
## both multiplicatively per level (see effective_cooldown()/
## effective_attack(), which every firing/cooldown-reset path reads instead
## of TOWER_STATS' bare numbers) -- same currency-agnostic split as
## everywhere else here: this board only tracks/applies levels
## (upgrade_tower()), the owning ArcadeTowerDefense decides what an upgrade
## costs and whether the player can afford it.

signal enemy_killed
signal enemy_leaked
signal cell_clicked(cell: Vector2i)

enum TowerType { MELEE, RANGED, AOE }

## Which stat a tower upgrade improves -- see upgrade_tower()/
## effective_cooldown()/effective_attack(). A placed tower can be leveled up
## MAX_UPGRADE_LEVEL times on EACH track independently (so a fully upgraded
## tower is both faster AND stronger, not one-or-the-other).
enum UpgradeTrack { SPEED, POWER }

## range/aoe_radius are in CELLS (straight column/row distance in the
## board's own path-space -- see the class doc). cooldown is seconds.
const TOWER_STATS := {
	TowerType.MELEE: {"cost": 2, "range": 1.1, "attack": 9, "cooldown": 0.6},
	TowerType.RANGED: {"cost": 3, "range": 3.2, "attack": 6, "cooldown": 1.0, "projectile_speed": 6.0},
	TowerType.AOE: {"cost": 4, "range": 1.6, "attack": 6, "cooldown": 1.7},
}

const MAX_UPGRADE_LEVEL := 3
## Each SPEED level multiplies the base cooldown by this (< 1, so it fires
## more often); each POWER level multiplies the base attack by the other
## (> 1) -- both compound level over level rather than adding a flat amount,
## so later levels matter just as much as the first.
const ATTACK_SPEED_MULT_PER_LEVEL := 0.82
const ATTACK_POWER_MULT_PER_LEVEL := 1.4
## An upgrade's cost scales with the level being bought (1st, 2nd, 3rd), not
## a flat price every time -- see upgrade_cost().
const UPGRADE_BASE_COST := 3

## Plain enemy vs. the tougher variant spawn_enemy() can build instead (see
## its `tough` param) -- darker red, more HP, and some defense so it
## genuinely takes more hits (not just a bigger number), rather than a
## whole new enemy type/system for what's still just "basic" tower defense.
const ENEMY_COLOR := Color(0.85, 0.25, 0.25)
const TOUGH_ENEMY_COLOR := Color(0.45, 0.05, 0.05)
const TOUGH_HP_MULT := 2.0
const TOUGH_DEFENSE := 3

const RING_DURATION := 0.4
## Selected-tower highlight (see selected_cell) -- no real gameplay effect,
## just which cell's upgrade panel the owning ArcadeTowerDefense is showing.
const SELECTION_COLOR := Color(1.0, 1.0, 1.0, 0.9)
## How far in from the board's own edge the U path's 2 vertical strokes and
## its bottom stroke sit -- keeps a solid ring of buildable cells all the
## way around it too, not just inside it.
const PATH_MARGIN := 1

var cols: int
var rows: int
var cell_size: float
var isometric: bool
var origin: Vector2

## Ordered board cells an enemy walks, see the class doc.
var path: Array[Vector2i] = []
var _path_set: Dictionary = {}

## cell (Vector2i) -> ArcadeTowerDefenseTower
var towers: Dictionary = {}
## Whichever placed tower's cell the owning ArcadeTowerDefense currently has
## selected for its upgrade panel, or (-1, -1) for none -- purely a UI
## concern (see _draw()'s highlight); doesn't affect targeting/firing at all.
var selected_cell := Vector2i(-1, -1)
var enemies: Array[ArcadeTowerDefenseEnemy] = []
## Array of {"from": Vector2, "target": ArcadeTowerDefenseEnemy, "t": float, "duration": float, "damage": int}
var projectiles: Array[Dictionary] = []
## Array of {"cell": Vector2i, "radius": float, "t": float} -- fading AOE rings
var _rings: Array[Dictionary] = []


func setup(p_cols: int, p_rows: int, p_cell_size: float, p_isometric: bool) -> void:
	for tower: ArcadeTowerDefenseTower in towers.values():
		tower.queue_free()
	towers.clear()
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	projectiles.clear()
	_rings.clear()
	selected_cell = Vector2i(-1, -1)

	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	isometric = p_isometric
	_build_u_path()
	origin = GridSkin.origin_offset(rows, cell_size, isometric)
	custom_minimum_size = GridSkin.board_size(cols, rows, cell_size, isometric)
	queue_redraw()


## Down the left side, across the bottom, up the right side -- a literal U,
## open at the top, leaving both the cells inside it and the margin outside
## it free to build towers on.
func _build_u_path() -> void:
	var left_col := PATH_MARGIN
	var right_col := cols - 1 - PATH_MARGIN
	var bottom_row := rows - 1 - PATH_MARGIN

	path.clear()
	for row in range(0, bottom_row + 1):
		path.append(Vector2i(left_col, row))
	for col in range(left_col + 1, right_col + 1):
		path.append(Vector2i(col, bottom_row))
	for row in range(bottom_row - 1, -1, -1):
		path.append(Vector2i(right_col, row))

	_path_set.clear()
	for cell in path:
		_path_set[cell] = true


func is_path_cell(cell: Vector2i) -> bool:
	return _path_set.has(cell)


func can_place_tower(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < cols and cell.y >= 0 and cell.y < rows and not is_path_cell(cell) and not towers.has(cell)


func place_tower(cell: Vector2i, type: TowerType) -> bool:
	if not can_place_tower(cell):
		return false
	var tower := ArcadeTowerDefenseTower.new()
	tower.setup(type, isometric, _tower_color(type))
	tower.position = origin + GridSkin.cell_center(cell.x, cell.y, cell_size, isometric)
	add_child(tower)
	towers[cell] = tower
	return true


## Spawns one enemy at the path's start (progress -1, one cell off-board so
## it visibly walks ON before it's attackable) with `max_hp` and `speed`
## (path cells/second). `tough` builds the stronger variant instead (see
## TOUGH_ENEMY_COLOR/TOUGH_HP_MULT/TOUGH_DEFENSE) -- same base `max_hp` a
## caller would've passed a plain enemy, just scaled up here so callers
## don't have to duplicate that math themselves.
func spawn_enemy(max_hp: int, speed: float, tough: bool = false) -> void:
	var enemy := ArcadeTowerDefenseEnemy.new()
	var battler := Battler.new()
	if tough:
		battler.setup(int(round(max_hp * TOUGH_HP_MULT)), 0, TOUGH_DEFENSE)
	else:
		battler.setup(max_hp, 0, 0)
	enemy.battler = battler
	enemy.speed = speed
	enemy.tough = tough
	enemy.setup(isometric, TOUGH_ENEMY_COLOR if tough else ENEMY_COLOR)
	var pos := _grid_pos_at(enemy.progress)
	enemy.position = origin + GridSkin.cell_center(pos.x, pos.y, cell_size, isometric)
	add_child(enemy)
	enemies.append(enemy)


func is_wave_clear() -> bool:
	return enemies.is_empty()


## Energy cost of buying `track`'s NEXT level, given the level it's
## currently at (0-based) -- scales with the level being bought (1st, 2nd,
## 3rd upgrade cost progressively more), same shape regardless of track.
static func upgrade_cost(current_level: int) -> int:
	return UPGRADE_BASE_COST * (current_level + 1)


func _upgrade_level(tower: ArcadeTowerDefenseTower, track: UpgradeTrack) -> int:
	return tower.attack_speed_level if track == UpgradeTrack.SPEED else tower.attack_power_level


## Whether `cell`'s tower has room left on `track` (see MAX_UPGRADE_LEVEL) --
## the owning ArcadeTowerDefense checks this (and its own energy) before
## ever calling upgrade_tower().
func can_upgrade(cell: Vector2i, track: UpgradeTrack) -> bool:
	if not towers.has(cell):
		return false
	return _upgrade_level(towers[cell], track) < MAX_UPGRADE_LEVEL


## Levels up `cell`'s tower on `track` by one -- the caller is responsible
## for checking/spending energy first (see can_upgrade()/upgrade_cost());
## this only ever applies the level, never rejects on cost since it has no
## idea what currency even is (same Board-owns-mechanics/Game-owns-currency
## split as everywhere else on this board).
func upgrade_tower(cell: Vector2i, track: UpgradeTrack) -> bool:
	if not can_upgrade(cell, track):
		return false
	var tower: ArcadeTowerDefenseTower = towers[cell]
	if track == UpgradeTrack.SPEED:
		tower.attack_speed_level += 1
	else:
		tower.attack_power_level += 1
	return true


## `tower`'s ACTUAL cooldown/attack once its own upgrade levels are applied
## on top of TOWER_STATS' base numbers -- every place that fires a tower or
## resets its cooldown reads these instead of the bare TOWER_STATS entry.
func effective_cooldown(tower: ArcadeTowerDefenseTower) -> float:
	var base: float = TOWER_STATS[tower.type]["cooldown"]
	return base * pow(ATTACK_SPEED_MULT_PER_LEVEL, tower.attack_speed_level)


func effective_attack(tower: ArcadeTowerDefenseTower) -> int:
	var base: int = TOWER_STATS[tower.type]["attack"]
	return int(round(base * pow(ATTACK_POWER_MULT_PER_LEVEL, tower.attack_power_level)))


## Advances the whole simulation by `delta` seconds: enemy movement (and
## leaking off the far edge), tower cooldowns/targeting/firing, and
## projectile flight/impact. Called every real frame during actual play
## (ArcadeTowerDefense._process()); tests call it directly with a large
## `delta` instead of waiting out real seconds.
func tick(delta: float) -> void:
	_advance_enemies(delta)
	_update_towers(delta)
	_update_projectiles(delta)
	for ring: Dictionary in _rings.duplicate():
		ring["t"] += delta
		if ring["t"] >= RING_DURATION:
			_rings.erase(ring)
	queue_redraw()


## `progress`'s (col, row) position on the board -- path[floor(progress)]
## interpolated toward path[ceil(progress)], extrapolated one virtual cell
## past either end (continuing that end's own direction) so a spawning/
## leaking enemy visibly walks on/off instead of popping into existence
## exactly on path[0]/path[-1].
func _grid_pos_at(progress: float) -> Vector2:
	var n := path.size()
	var p0: Vector2i
	var p1: Vector2i
	var frac: float
	if progress <= 0.0:
		p1 = path[0]
		p0 = 2 * path[0] - path[1]
		frac = progress + 1.0
	elif progress >= n - 1:
		p0 = path[n - 1]
		p1 = 2 * path[n - 1] - path[n - 2]
		frac = progress - float(n - 1)
	else:
		var i := int(floor(progress))
		p0 = path[i]
		p1 = path[i + 1]
		frac = progress - float(i)
	return Vector2(p0).lerp(Vector2(p1), clampf(frac, 0.0, 1.0))


func _advance_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		var from_pos := _grid_pos_at(enemy.progress)
		enemy.progress += enemy.speed * delta
		if enemy.progress >= path.size():
			enemies.remove_at(i)
			enemy.queue_free()
			enemy_leaked.emit()
			continue
		var to_pos := _grid_pos_at(enemy.progress)
		enemy.position = origin + GridSkin.cell_center(to_pos.x, to_pos.y, cell_size, isometric)
		var screen_delta: Vector2 = GridSkin.cell_center(to_pos.x, to_pos.y, cell_size, isometric) \
				- GridSkin.cell_center(from_pos.x, from_pos.y, cell_size, isometric)
		enemy.face(GridSkin.facing_from_delta(screen_delta, isometric))


func _update_towers(delta: float) -> void:
	for cell: Vector2i in towers.keys():
		var tower: ArcadeTowerDefenseTower = towers[cell]
		tower.cooldown_left = maxf(0.0, tower.cooldown_left - delta)
		if tower.cooldown_left > 0.0:
			continue
		if _fire_tower(cell, tower):
			tower.cooldown_left = effective_cooldown(tower)
		else:
			tower.play_idle()


## Fires `tower` (sitting on `cell`) if a target is in range -- returns
## whether it fired (so _update_towers only resets the cooldown on an
## actual shot, letting an idle tower keep waiting at 0 for the next enemy
## instead of wasting a shot clock on nothing). Damage always uses
## effective_attack() (base * this tower's own POWER upgrade level); range/
## projectile_speed aren't upgradeable, so those still read straight off
## TOWER_STATS.
func _fire_tower(cell: Vector2i, tower: ArcadeTowerDefenseTower) -> bool:
	var stats: Dictionary = TOWER_STATS[tower.type]
	var attack := effective_attack(tower)

	if tower.type == TowerType.AOE:
		var targets := _enemies_in_range(cell, stats["range"])
		if targets.is_empty():
			return false
		for enemy in targets:
			_damage_enemy(enemy, attack)
		tower.play_jump()
		_rings.append({"cell": cell, "radius": stats["range"], "t": 0.0})
		return true

	var target := _most_advanced_in_range(cell, stats["range"])
	if target == null:
		return false
	tower.play_attack(GridSkin.facing_from_delta(target.position - tower.position, isometric))
	if tower.type == TowerType.MELEE:
		_damage_enemy(target, attack)
	else:  # RANGED -- damage lands when the projectile arrives, not now
		var distance := (_grid_pos_at(target.progress) - Vector2(cell)).length()
		var duration: float = maxf(0.05, distance / float(stats["projectile_speed"]))
		projectiles.append({"from": tower.position, "target": target, "t": 0.0, "duration": duration, "damage": attack})
	return true


func _enemies_in_range(cell: Vector2i, range_cells: float) -> Array[ArcadeTowerDefenseEnemy]:
	var out: Array[ArcadeTowerDefenseEnemy] = []
	for enemy in enemies:
		if (_grid_pos_at(enemy.progress) - Vector2(cell)).length() <= range_cells:
			out.append(enemy)
	return out


## Whichever enemy in range has walked FURTHEST along the path (closest to
## leaking) -- the standard "most dangerous first" TD targeting rule -- or
## null if none are in range.
func _most_advanced_in_range(cell: Vector2i, range_cells: float) -> ArcadeTowerDefenseEnemy:
	var best: ArcadeTowerDefenseEnemy = null
	var best_progress := -INF
	for enemy in enemies:
		if (_grid_pos_at(enemy.progress) - Vector2(cell)).length() <= range_cells and enemy.progress > best_progress:
			best_progress = enemy.progress
			best = enemy
	return best


func _damage_enemy(enemy: ArcadeTowerDefenseEnemy, amount: int) -> void:
	enemy.battler.take_damage(amount)
	if enemy.battler.is_dead():
		enemies.erase(enemy)
		enemy.die()
		enemy_killed.emit()


func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p["t"] += delta
		if p["t"] < p["duration"]:
			continue
		projectiles.remove_at(i)
		var target: ArcadeTowerDefenseEnemy = p["target"]
		# The target may have already died to another tower, or leaked,
		# while this projectile was still in flight.
		if is_instance_valid(target) and not target.battler.is_dead():
			_damage_enemy(target, p["damage"])


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event.position - origin
	for row in rows:
		for col in cols:
			# Unlike Match-3's board, this one draws FLAT cells (draw_cell,
			# no lift) -- block_top_polygon() would test against a cube's
			# lifted top face that's never actually drawn here, which in
			# Isometric reads as "you have to click above the square you
			# want" (cell_polygon() and block_top_polygon() are identical in
			# Top-Down, so it never showed up there).
			if Geometry2D.is_point_in_polygon(point, GridSkin.cell_polygon(col, row, cell_size, isometric)):
				accept_event()
				cell_clicked.emit(Vector2i(col, row))
				return


func _draw() -> void:
	draw_set_transform(origin)
	for row in rows:
		for col in cols:
			var cell := Vector2i(col, row)
			var shade := Color(0.32, 0.32, 0.36) if is_path_cell(cell) else Color(0.2, 0.22, 0.24)
			GridSkin.draw_cell(self, col, row, cell_size, isometric, shade)
	draw_set_transform(Vector2.ZERO)

	# Towers/enemies render themselves (real CharacterSprite children); only
	# the transient projectile/ring FX still draw here.
	for p: Dictionary in projectiles:
		var target: ArcadeTowerDefenseEnemy = p["target"]
		var to: Vector2 = target.position if is_instance_valid(target) else p["from"]
		var pos: Vector2 = (p["from"] as Vector2).lerp(to, clampf(p["t"] / p["duration"], 0.0, 1.0))
		draw_circle(pos, 5.0, Color(1.0, 0.55, 0.1))

	for ring: Dictionary in _rings:
		var fraction: float = ring["t"] / RING_DURATION
		var center: Vector2 = origin + GridSkin.cell_center(ring["cell"].x, ring["cell"].y, cell_size, isometric)
		draw_arc(center, ring["radius"] * cell_size * fraction, 0.0, TAU, 24, Color(1.0, 0.6, 0.1, 1.0 - fraction), 3.0)

	if towers.has(selected_cell):
		var outline := PackedVector2Array()
		for point in GridSkin.cell_polygon(selected_cell.x, selected_cell.y, cell_size, isometric):
			outline.append(point + origin)
		outline.append(outline[0])
		draw_polyline(outline, SELECTION_COLOR, 3.0)


func _tower_color(type: TowerType) -> Color:
	match type:
		TowerType.MELEE:
			return Color(0.55, 0.75, 0.35)
		TowerType.RANGED:
			return Color(0.9, 0.5, 0.15)
		TowerType.AOE:
			return Color(0.6, 0.35, 0.85)
	return Color.WHITE
