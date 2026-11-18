class_name NPC
extends GridActor
## Generic placeholder NPC that walks back and forth between two anchor
## points on a grid, pathfinding around obstacles with Godot's built-in
## AStarGrid2D (works in both the isometric and top-down rooms — see
## configure_at_cells()). Grid-only movement, always — unlike the player,
## NPCs never free-roam/vector-sum. No schedule/time-of-day routing yet,
## just the two fixed anchors, unless given an NpcSchedule (see set_schedule):
## then it follows a time-of-day plan instead -- walking to room spots by the
## game clock, or following the player, re-planning its path every step.
## AnchorA/AnchorB are repositioned to match at configure time, purely so
## they're accurate if you inspect the scene.
##
## Pathfinding runs on a shared AStarGrid2D whose solid cells are walls AND
## placed objects (the world flips them through set_cell_blocked()), so every
## NPC walks around whatever the player builds.
##
## Three types: VENDOR stands still and opens the shop when talked to --
## selling `vendor_stock` if it's set (see below), or every ItemDb item with
## a price otherwise, so an old VENDOR with no stock configured keeps
## working exactly as before (proves the shop is per-vendor rather than one
## shared list: a second VENDOR NPC can carry its own
## separate, smaller stock, see WorldNpcs). The other two use an
## interact()/_talking pattern: INTERACTABLE opens Dialogic on
## timeline_path the first time (a one-shot intro), then chat_timeline_path
## (a repeatable small-talk timeline) every time after, if one's set (see
## interact()); HOSTILE never opens dialogue and has hit points (see Health),
## takes damage from the player's Attack arc, and hits the player back by
## contact while they're inside its ProximityArea.

enum NPCType { INTERACTABLE, HOSTILE, VENDOR }

## Emitted whenever the player enters/leaves ProximityArea -- this is the
## NPC's "hitbox" for Attack/Interact clicks. The world script wires it to
## the player's set_nearby_npc() so _unhandled_input's click handling knows
## which NPC (if any) a click should land on.
signal player_range_changed(npc: NPC, in_range: bool)

@export var pause_seconds := 1.2
## Never moves (the shop vendor).
@export var stationary := false
@export var npc_type: NPCType = NPCType.INTERACTABLE
## Only used by INTERACTABLE -- ignored by HOSTILE. Played on the FIRST
## Interact only if chat_timeline_path is also set (see interact()) --
## otherwise played every time.
@export var timeline_path := "res://dialogic/timelines/npc_intro_placeholder.dtl"
## Only used by INTERACTABLE. A short, repeatable, non-branching small-talk
## timeline played on every Interact AFTER the first (which still gets
## timeline_path's own one-shot intro) -- "" (the default) means there's no
## separate chat, timeline_path just plays every time instead.
@export var chat_timeline_path := ""
## Favor.add_favor()'s character_id for this NPC -- "" (the default) means
## this NPC can't receive gifts at all (see can_receive_gifts()/GiftScreen).
## Deliberately its own field rather than reusing `name`/timeline_path: an
## NPC's node name is a scene-instance detail (see SaveStore's own use of it
## for defeated-tracking), and a Dialogic character's identity lives in the
## timeline text, not in an exported property here.
@export var favor_id := ""
## Only used by VENDOR. Empty (the default) means ShopScreen falls back to
## every ItemDb item with a price, same as before this field existed -- set
## it to give this vendor its OWN separate stock instead (see WorldNpcs'
## blacksmith_stock() for an example curated list).
@export var vendor_stock: Array[Item] = []
## Only used by VENDOR -- ShopScreen's header, so two vendors visibly read
## as different shops even though it's the same screen/UI underneath.
@export var shop_name := "Tienda"
## Only used by HOSTILE.
@export var max_hp := 100
@export var attack_damage := 10
@export var attack_interval := 1.2
## HOSTILE only, set via set_chase(): while the player is within sight_range,
## chase them (re-planning every step, see _chase_step()) instead of the
## fixed two-anchor patrol. 0 = never chase (every HOSTILE's default --
## only the Coliseo's spawner opts its mobs into this).
var sight_range := 0.0
## What a defeated HOSTILE drops: [item id, min count, max count, chance 0..1]
## per entry (rolled independently). Empty = drops nothing.
var drop_table: Array = []

@onready var anchor_a: Marker2D = $AnchorA
@onready var anchor_b: Marker2D = $AnchorB
@onready var proximity_area: Area2D = $ProximityArea
@onready var sprite: CharacterSprite = $Sprite

## Grid distance at which a follower/chaser stops next to its target.
const FOLLOW_STOP_DISTANCE := 1
## ProximityArea's own radius (px) -- see npc.tscn. Named here too so
## Player/IsoPlayerMover's fresh-distance Interact-priority scan (see their
## own _current_target_npc()) doesn't have to hardcode it a second time.
const PROXIMITY_RADIUS := 48.0
## HOSTILE only: plays the Attack animation and deals damage once the player
## is this close (px) -- a little past the two collision boxes actually
## touching (NPC 20x20 + player 32x32), so the swing gets a beat to read
## before the hit lands, instead of a silent tick the instant you're near.
const ATTACK_RANGE := 40.0

var _nav_grid: AStarGrid2D
var _schedule: NpcSchedule
var _room_cell: Callable  # (area, across, up) -> grid cell
var _follow_target: Node2D
var _chase_target: Node2D  # HOSTILE only, see set_chase()
var _pos_to_cell: Callable  # world position -> grid cell (schedule-follow and chase both need this)
var _last_action: Dictionary = {}
var _retry_msec := 0
var _grid_dir_to_facing: Dictionary
var _cell_a: Vector2i
var _cell_b: Vector2i
var _path: Array[Vector2i] = []
var _target_is_b := true
var _waiting := false
var _react_tween: Tween
var _talking := false
## Whether this NPC's timeline_path intro has already played once -- once
## true, a further Interact plays chat_timeline_path instead (see
## interact()), if one's set.
var _has_met := false
var health: Health
var _dead := false
var _player_body: Node2D  # the player, while inside ProximityArea
var _next_attack_msec := 0


## Called by the world after instancing with the two grid cells to patrol
## between, the same cell_to_world the room uses for its own actors
## (TileMapLayer.map_to_local for isometric, cell * CELL_SIZE for
## top-down — see GridActor), a shared AStarGrid2D already configured with
## the room's bounds/solid cells for pathfinding, and a Vector2i grid delta
## -> "north"/"south"/"east"/"west" map (raw grid deltas mean different
## screen directions in each room — see isometric_world.gd) so the sprite
## faces the right way while stepping.
func configure_at_cells(cell_to_world_fn: Callable, cell_a: Vector2i, cell_b: Vector2i, nav_grid: AStarGrid2D, grid_dir_to_facing: Dictionary) -> void:
	_nav_grid = nav_grid
	_grid_dir_to_facing = grid_dir_to_facing
	_cell_a = cell_a
	_cell_b = cell_b
	var pos_a: Vector2 = cell_to_world_fn.call(cell_a)
	var pos_b: Vector2 = cell_to_world_fn.call(cell_b)
	anchor_a.position = Vector2.ZERO
	anchor_b.position = pos_b - pos_a
	setup(cell_a, cell_to_world_fn, func(c: Vector2i) -> bool: return nav_grid.is_in_boundsv(c) and not nav_grid.is_point_solid(c))


## Puts this NPC on a time-of-day plan (see NpcSchedule) instead of the two-anchor
## patrol. `room_cell` is a Callable (area, across, up) -> grid cell; `follow_target`
## and `pos_to_cell` (world position -> grid cell) are only needed by plans that follow.
func set_schedule(schedule: NpcSchedule, room_cell: Callable, follow_target: Node2D, pos_to_cell: Callable) -> void:
	_schedule = schedule
	_room_cell = room_cell
	_follow_target = follow_target
	_pos_to_cell = pos_to_cell


## HOSTILE only: chase `target` (re-planning toward it every step, same idea
## as NpcSchedule's follow() action) whenever it's within `range_px` of this
## NPC, instead of the fixed two-anchor patrol -- used by the Coliseo's
## spawner so its mobs go after the player on sight instead of just standing
## there waiting to be hit. `pos_to_cell` is the world's own
## grid_cell_at() (world position -> grid cell).
func set_chase(target: Node2D, range_px: float, pos_to_cell: Callable) -> void:
	_chase_target = target
	sight_range = range_px
	_pos_to_cell = pos_to_cell


func _ready() -> void:
	add_to_group("npcs")
	health = Health.new()
	add_child(health)
	health.setup(max_hp)
	health.died.connect(_die)
	if npc_type == NPCType.HOSTILE:
		var bar := WorldHealthBar.new()
		bar.position = Vector2(0, -44)
		add_child(bar)
		bar.bind(health)

	proximity_area.body_entered.connect(_on_proximity_entered)
	proximity_area.body_exited.connect(_on_proximity_exited)


func _physics_process(_delta: float) -> void:
	if _dead:
		return
	_try_attack_player()
	if _talking:
		return

	if stationary or _nav_grid == null or is_moving() or _waiting:
		return
	if _schedule != null:
		_scheduled_step()
		return

	if sight_range > 0.0 and _chase_target != null and is_instance_valid(_chase_target):
		if global_position.distance_to(_chase_target.global_position) <= sight_range:
			_chase_step()
			return
		_path.clear()  # lost sight mid-path -- drop it, fall back to the normal patrol below

	var target_cell := _cell_b if _target_is_b else _cell_a
	if grid_cell == target_cell:
		_waiting = true
		_path.clear()
		sprite.play_idle()
		get_tree().create_timer(pause_seconds).timeout.connect(_on_pause_finished, CONNECT_ONE_SHOT)
		return

	if _path.is_empty():
		_path = _nav_grid.get_id_path(grid_cell, target_cell, true)
		if not _path.is_empty():
			_path.pop_front()  # first point is grid_cell itself
		if _path.is_empty():  # nowhere to go (target walled in / blocked): treat it as reached
			_waiting = true
			sprite.play_idle()
			get_tree().create_timer(pause_seconds).timeout.connect(_on_pause_finished, CONNECT_ONE_SHOT)
			return

	_walk_path()


## Takes the next step of `_path`; if the way turned out blocked (an object was
## placed on it), drops the path so it is re-planned.
func _walk_path() -> void:
	var step := _path[0] - grid_cell
	try_step(step)
	if not is_moving():
		_path.clear()
		return
	_path.pop_front()
	sprite.play_moving(_grid_dir_to_facing.get(step, "south"))


## One decision of a scheduled NPC: work out where the plan for the current hour
## wants it, and walk there (or stand still if it is there / next to the player).
func _scheduled_step() -> void:
	var action := _schedule.action_at(GameClock.get_clock_hour())
	if action != _last_action:
		_last_action = action
		_path.clear()
	var following := action.has("follow")
	var target: Vector2i
	if following:
		if _follow_target == null or not is_instance_valid(_follow_target):
			return
		target = _pos_to_cell.call(_follow_target.global_position)
	else:
		var spot: Array = action["spot"]
		target = _room_cell.call(spot[0], spot[1], spot[2])
	if not _nav_grid.is_in_boundsv(target) or _nav_grid.is_point_solid(target):
		return

	# Following re-plans every step (the player keeps moving); a fixed spot only when needed.
	if following or _path.is_empty():
		if Time.get_ticks_msec() < _retry_msec:
			return
		_path = _nav_grid.get_id_path(grid_cell, target, true)
		if not _path.is_empty():
			_path.pop_front()
	var arrived := grid_cell == target
	if following:
		arrived = _grid_distance(grid_cell, target) <= FOLLOW_STOP_DISTANCE
	if arrived or _path.is_empty():
		_path.clear()
		_retry_msec = Time.get_ticks_msec() + 200  # don't re-plan every frame while idle
		sprite.play_idle()
		return
	_walk_path()


## One chase decision (see set_chase()): re-plan toward the target's current
## cell every step, same as NpcSchedule's follow() action, and stop
## FOLLOW_STOP_DISTANCE short of it instead of walking into it.
func _chase_step() -> void:
	var target: Vector2i = _pos_to_cell.call(_chase_target.global_position)
	if not _nav_grid.is_in_boundsv(target) or _nav_grid.is_point_solid(target):
		return
	if Time.get_ticks_msec() < _retry_msec:
		return
	_path = _nav_grid.get_id_path(grid_cell, target, true)
	if not _path.is_empty():
		_path.pop_front()
	if _grid_distance(grid_cell, target) <= FOLLOW_STOP_DISTANCE or _path.is_empty():
		_path.clear()
		_retry_msec = Time.get_ticks_msec() + 200  # don't re-plan every frame while idle
		sprite.play_idle()
		return
	_walk_path()


func _grid_distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _on_pause_finished() -> void:
	_target_is_b = not _target_is_b
	_waiting = false


func _on_proximity_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_body = body
	player_range_changed.emit(self, true)
	if _react_tween:
		_react_tween.kill()
	# Squash relative to CharacterSprite's own display scale, not a bare
	# 1.0 -- otherwise this settles back to 1x and undoes DISPLAY_SCALE.
	var rest_scale := Vector2.ONE * CharacterSprite.DISPLAY_SCALE
	_react_tween = create_tween()
	_react_tween.tween_property(sprite, "scale", rest_scale * Vector2(1.15, 0.9), 0.12)
	_react_tween.tween_property(sprite, "scale", rest_scale, 0.18)


func _on_proximity_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_body = null
	player_range_changed.emit(self, false)


## Called by the player's Interact click when this NPC is its current
## target (see player_range_changed above). No-op for HOSTILE, and while
## already mid-conversation, the usual is_interactable() gate.
func interact(player: Node) -> void:
	if npc_type == NPCType.VENDOR:
		ShopScreen.open(self, player)
		return
	if npc_type != NPCType.INTERACTABLE or _talking:
		return
	_talking = true
	_path.clear()
	sprite.play_idle()
	if player and player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	Dialogic.timeline_ended.connect(_on_dialogue_ended.bind(player), CONNECT_ONE_SHOT)
	var path := timeline_path
	if has_met() and chat_timeline_path != "":
		path = chat_timeline_path
	_has_met = true
	if favor_id != "":
		Favor.mark_met(favor_id)
	Favor.talking_to = favor_id  # shared timelines reward THIS npc (see Favor.add_favor_to_talker)
	Dialogic.start(path)


## Whether the intro already played: per instance, or -- for an NPC with a
## favor_id -- remembered in Favor (saved), so re-entering a scene keeps it.
func has_met() -> bool:
	return _has_met or (favor_id != "" and Favor.has_met(favor_id))


## Whether this NPC can be given an item via GiftScreen -- needs a favor_id
## (see its own doc comment) and isn't a HOSTILE (gifting a mob mid-fight
## makes no sense).
func can_receive_gifts() -> bool:
	return favor_id != "" and npc_type != NPCType.HOSTILE


func _on_dialogue_ended(player: Node) -> void:
	_talking = false
	if Favor.talking_to == favor_id:
		Favor.talking_to = ""
	if player and player.has_method("set_movement_locked"):
		player.set_movement_locked(false)


func is_dead() -> bool:
	return _dead


## Called by the player's Attack arc (see PlayerCombat.attack()). INTERACTABLE
## NPCs ignore it entirely (no combat).
func take_damage(amount: int) -> void:
	if npc_type != NPCType.HOSTILE or _dead:
		return
	health.take_damage(amount)
	if not health.is_dead():
		sprite.flash_hit()


## Rolls drop_table and scatters the results around where this NPC fell.
func _drop_loot() -> void:
	for entry: Array in drop_table:
		if randf() > float(entry[3]):
			continue
		var item := ItemDb.get_item(entry[0])
		if item == null or not is_inside_tree():
			continue
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(14.0, 30.0)
		ItemPickup.spawn_dropped(get_parent(), item, randi_range(entry[1], entry[2]), global_position + offset, false, Inventory.TAG_MOB_DROP)


## HOSTILE attack: once the player is within ATTACK_RANGE (checked against
## _player_body, which ProximityArea already keeps tracked -- its own radius
## is bigger, so it's always populated before ATTACK_RANGE is reached), plays
## the Attack animation and hits every attack_interval seconds.
func _try_attack_player() -> void:
	if npc_type != NPCType.HOSTILE or _player_body == null:
		return
	if global_position.distance_to(_player_body.global_position) > ATTACK_RANGE:
		return
	var now := Time.get_ticks_msec()
	if now < _next_attack_msec or not _player_body.has_method("take_damage"):
		return
	_next_attack_msec = now + int(attack_interval * 1000.0)
	sprite.play_animation("Attack", sprite.get_current_direction())
	DevTools.report_circle(global_position, ATTACK_RANGE)
	_player_body.take_damage(attack_damage)


func _die() -> void:
	_dead = true
	Achievements.report(&"first_kill")
	SaveStore.defeated[String(name)] = true
	_path.clear()
	_player_body = null
	player_range_changed.emit(self, false)  # so the player drops it as a target
	remove_from_group("npcs")
	_drop_loot.call_deferred()  # not from inside the physics/input callback that killed us
	$CollisionShape2D.set_deferred("disabled", true)
	proximity_area.set_deferred("monitoring", false)
	sprite.play_idle()
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.5)
	fade.tween_callback(queue_free)
