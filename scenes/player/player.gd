class_name Player
extends CharacterBody2D
## Shared movement controller for The Library's placeholder worlds — free
## continuous movement with corner assist, facing/animating via CharacterSprite
## based on whichever movement key currently "wins" (see DirectionalFacing).
## Also plays Attack (left click) / Interact (right click) one-shot — see
## _play_action(). Attack damages whatever is in PlayerCombat's directional
## arc (one swing per Attack animation); Interact goes to the NPC whose
## ProximityArea currently contains the player (NPC.player_range_changed /
## set_nearby_npc below). Hit points, HUD and defeat live in PlayerCombat.
##
## Jump (Space) also lets the player climb onto (and stand on top of) a
## placed block specifically -- never a wall -- see _unhandled_input()'s
## jump branch and _physics_process()'s collision_mask juggling below.
## PlacedObject's own StaticBody2D sits on BOTH WALL_MASK (so anything
## else, e.g. NPCs, still treats it as solid exactly like before) and
## BLOCK_MASK (a bit only this player-side toggle ever looks at); a wall's
## own collision only ever carries WALL_MASK. Dropping BLOCK_MASK from this
## body's own collision_mask -- while a jump is still "in the air" (see
## _jump_end_msec) OR the player's current position already overlaps a
## block (_is_over_block(), a raw point query independent of this body's
## own mask, so it still finds blocks even while they're excluded from it)
## -- lets movement pass through block edges without ever touching WALL_MASK,
## so a wall never gives that same free pass.

const SPEED := 165.0  # 25% slower than the original 220
## Sprint (hold Shift, or double-tap a direction) multiplies SPEED by this.
const SPRINT_MULTIPLIER := 1.6
## While the Attack animation plays, movement drops to this fraction of SPEED
## (no flying around with a fist in the air).
const ATTACK_MOVE_MULTIPLIER := 0.1
const CORNER_ASSIST_MAX := 3.0
const CORNER_ASSIST_STEP := 1.0

## Collision bits -- see the class doc above. WALL_MASK alone is every
## wall/room-boundary collider in either world (unchanged, always solid);
## BLOCK_MASK is PlacedObject's own EXTRA bit (on top of WALL_MASK, which it
## also still carries for everyone else's sake) that only this toggle ever
## drops. BASE_MASK (both) is this body's normal, everyday collision_mask --
## exactly what it was before jump existed (see player.tscn/iso_player.tscn,
## which now set collision_mask to this instead of a bare 1).
const WALL_MASK := 1
const BLOCK_MASK := 4
const BASE_MASK := WALL_MASK | BLOCK_MASK
## How long (ms) after pressing jump a block's edge collision stays
## bypassed -- long enough to actually step up onto an adjacent block
## (SPEED-dependent travel distance), not just the Jump animation's own
## (much shorter) swing.
const JUMP_CLIMB_MSEC := 500
## How far (px) the sprite visually rises while standing on a block --
## PlacedObject.CUBE_HEIGHT is Isometric-specific (how tall its own cube
## actually stands there); Top-Down draws blocks flat, so this uses a
## smaller, world-agnostic pop instead of a height that has no real
## on-screen meaning there.
const STEP_UP_PX := 16.0
## Ground shadow radius (px) drawn while standing on a block (see _draw()) --
## the sprite's flat pixel lift alone didn't read as "elevated" once
## actually played: with nothing else on screen to compare
## against, a sprite that's just shifted up looks identical to one that's
## simply drawn a few pixels higher, not one standing on top of something.
## A shadow anchored at this body's own TRUE ground position (unlike the
## sprite's lifted one) gives the eye that fixed reference point -- same fix
## ArcadeRunnerPlayer's own mid-air jump already uses, just for a held state
## instead of an animated arc.
const SHADOW_RADIUS_PX := 12.0

@onready var sprite: CharacterSprite = $Sprite

var _facing := DirectionalFacing.new()
var _sprint := SprintDetector.new()
var _action_end_msec := 0
var _attack_end_msec := 0
## Set past Time.get_ticks_msec() by a jump press -- see JUMP_CLIMB_MSEC.
var _jump_end_msec := 0
## Cached once per _physics_process (see there) so _draw() doesn't need its
## own extra physics point query just to know whether to show the shadow.
var _on_block := false
var _movement_locked := false
## Any Interact-able thing whose range currently contains the player -- NPCs
## and arcade machines (PlacedObject) alike, see set_nearby_npc() below.
var _nearby_npcs: Array[Node] = []
var _combat: PlayerCombat


func _ready() -> void:
	_combat = PlayerCombat.new()
	add_child(_combat)
	_combat.setup(self, sprite, _facing_vector)


func _physics_process(_delta: float) -> void:
	if _movement_locked:
		velocity = Vector2.ZERO
		move_and_slide()
		sprite.play_idle()
		return

	# Drop BLOCK_MASK (not WALL_MASK -- see the class doc) while a jump is
	# still "in the air" OR the player is already standing on a block, so
	# move_and_slide() below doesn't get stopped by that block's own edge.
	collision_mask = WALL_MASK if (Time.get_ticks_msec() < _jump_end_msec or _is_over_block()) else BASE_MASK

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting := _sprint.is_sprinting()
	var speed := SPEED * (SPRINT_MULTIPLIER if sprinting else 1.0)
	if Time.get_ticks_msec() < _attack_end_msec:
		speed = SPEED * ATTACK_MOVE_MULTIPLIER
	velocity = input_dir * speed
	_apply_corner_assist(input_dir, speed)
	move_and_slide()

	# Re-checked AFTER move_and_slide -- this frame may have just carried the
	# player on or off a block, and the sprite's visual lift (and ground
	# shadow, see _draw()) should reflect where it actually ended up, not
	# where it started the frame.
	_on_block = _is_over_block()
	sprite.position.y = sprite.ground_offset_y - (STEP_UP_PX if _on_block else 0.0)
	# y_sort_enabled sorts this body and the block itself by Y alone, and
	# while standing on one they SHARE the same Y (same cell) -- an outright
	# tie, which the block was winning (drawn in front, hiding the sprite's
	# own feet and the shadow below). A block is never tall enough to have
	# anything legitimately in front of a player standing on it, so simply
	# always winning that specific tie is correct, not just a workaround.
	z_index = 1 if _on_block else 0
	queue_redraw()

	_facing.update()
	if Time.get_ticks_msec() < _action_end_msec:
		return  # let the Attack/Interact animation play out undisturbed

	var direction := _facing.current_direction()
	if direction != "":
		sprite.play_moving(direction, sprinting)
	else:
		sprite.play_idle()


## Drawn at THIS body's own local origin -- the block's true center, same
## depth the block's own square sits at -- unlike `sprite`, which
## _physics_process() lifts away from it while _on_block (and unlike this
## body itself, which the z_index bump above now draws in FRONT of the
## block instead of tying/losing to it). The gap between the shadow staying
## here and the sprite floating up above it is what actually reads as
## "standing on top of something" -- same fix ArcadeRunnerPlayer's own
## mid-air jump already uses, just for a held state instead of an animated
## arc. Only shown while elevated; a grounded player needs no extra shadow
## beyond the flat floor already under them.
func _draw() -> void:
	if not _on_block:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, SHADOW_RADIUS_PX, Color(0.0, 0.0, 0.0, 0.35))
	draw_set_transform(Vector2.ZERO)


## A raw physics point query against BLOCK_MASK alone -- independent of this
## body's own (possibly BLOCK_MASK-less right now) collision_mask, so it
## still finds a block the player is currently standing on top of even
## while that block's collision is being bypassed for them specifically.
func _is_over_block() -> bool:
	var params := PhysicsPointQueryParameters2D.new()
	params.position = global_position
	params.collision_mask = BLOCK_MASK
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return not get_world_2d().direct_space_state.intersect_point(params, 1).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	_sprint.handle_event(event)
	if _combat.is_dead():
		return
	if event.is_action_pressed("attack"):
		# One swing per Attack animation -- no spamming through it.
		if Time.get_ticks_msec() < _action_end_msec:
			return
		_play_action("Attack")
		_attack_end_msec = _action_end_msec
		_combat.attack()
	elif event.is_action_pressed("interact"):
		_play_action("Interact")
		var target := _current_target_npc()
		if target:
			target.call("interact", self)  # an NPC/machine in range takes the click...
		else:
			ItemUse.interact_with_active(self)  # ...otherwise it's the selected item's action
	elif event.is_action_pressed("gift"):
		var candidates := _nearby_giftable_npcs()
		if not candidates.is_empty():
			_play_action("Interact")
			GiftScreen.open(candidates, self)
	elif event.is_action_pressed("jump"):
		# Space only, deliberately not also bound to move_up/W like
		# Runner's jump is, so it can't fire by accident while just walking
		# north. No movement slowdown either (unlike Attack's
		# _attack_end_msec) -- jumping shouldn't feel like it costs
		# anything. Real effect (not just cosmetic): briefly lets movement
		# pass through a placed block's edge -- see the class doc and
		# _physics_process()'s collision_mask juggling.
		if Time.get_ticks_msec() < _action_end_msec:
			return
		_play_action("Jump")
		_jump_end_msec = Time.get_ticks_msec() + JUMP_CLIMB_MSEC


## Called by hostile NPCs (see NPC._try_attack_player()).
func take_damage(amount: int) -> void:
	_combat.take_damage(amount)


## Used by consumable items (see Inventory.use_slot()). Returns whether it healed.
func heal(amount: int) -> bool:
	return _combat.heal(amount)


func get_health() -> Health:
	return _combat.health


## Which way the player faces, as a screen-space vector (used to aim drops).
func get_facing_vector() -> Vector2:
	return _facing_vector()


## Screen-space vector for whichever way the sprite currently faces -- what
## PlayerCombat aims the Attack arc along.
func _facing_vector() -> Vector2:
	match sprite.get_current_direction():
		"north":
			return Vector2.UP
		"south":
			return Vector2.DOWN
		"east":
			return Vector2.RIGHT
		_:
			return Vector2.LEFT


## Locks/unlocks movement input entirely (freezing on Idle) -- used while a
## Dialogic conversation an NPC's interact() started is open, so the player
## can't wander off or spam actions mid-conversation.
func set_movement_locked(locked: bool) -> void:
	_movement_locked = locked


## Called by the world script, wired to each NPC's and arcade machine's
## (PlacedObject) player_range_changed signal -- tracks every interactable
## whose range currently contains the player (there can be more than one if
## their ranges overlap), so Attack/Interact clicks know which one to land on.
func set_nearby_npc(obj: Node, in_range: bool) -> void:
	if in_range:
		if not _nearby_npcs.has(obj):
			_nearby_npcs.append(obj)
	else:
		_nearby_npcs.erase(obj)


## Whichever nearby NPC/machine sits closest to the player right now, or null
## if none -- overlapping ranges (e.g. adjacent arcade machines, see
## PlacedObject.INTERACT_RADIUS) used to fall back to "most recently entered",
## which could land Interact on a neighbour instead of the one the player is
## actually standing next to.
##
## Also scans fresh by distance (second/third loops below), not just the
## enter/exit-tracked _nearby_npcs list: a fixture/NPC that's existed since
## world._ready() can take several physics frames to actually register
## overlap with a body that just walked up in a busy scene (see
## crafting_test.gd's own note on this exact flakiness). Interact pressed
## right as you arrive could lose that race against ProximityArea's signal
## and fall through to using/placing the held item instead of the fixture/
## NPC actually in reach -- a real bug: Interact/talking must always
## win over placing a block when something is in range for it. The fresh
## scan is a redundant safety net on top of the tracked list, not a
## replacement for it (existing set_nearby_npc()-based tests still pass
## unchanged).
func _current_target_npc() -> Node:
	var closest: Node = null
	var closest_dist := INF
	for obj in _nearby_npcs:
		if not is_instance_valid(obj):
			continue
		var dist: float = (obj as Node2D).global_position.distance_squared_to(global_position)
		if dist < closest_dist:
			closest_dist = dist
			closest = obj
	for obj in get_tree().get_nodes_in_group("npcs"):
		var dist := global_position.distance_squared_to((obj as Node2D).global_position)
		if dist <= NPC.PROXIMITY_RADIUS * NPC.PROXIMITY_RADIUS and dist < closest_dist:
			closest_dist = dist
			closest = obj
	for obj in get_tree().get_nodes_in_group("placed"):
		var placed := obj as PlacedObject
		if placed.item == null or (placed.item.minigame_id == &"" and not placed.item.opens_crafting and not placed.item.sleeps):
			continue
		var dist := global_position.distance_squared_to(placed.global_position)
		if dist <= PlacedObject.INTERACT_RADIUS * PlacedObject.INTERACT_RADIUS and dist < closest_dist:
			closest_dist = dist
			closest = placed
	return closest


## Every nearby NPC that can currently receive a gift (see
## NPC.can_receive_gifts()), closest first -- unlike _current_target_npc(),
## the `gift` action doesn't collapse this to just one: if more than one
## giftable NPC is in range, GiftScreen lets the player pick which (see its
## own NPC selector row).
func _nearby_giftable_npcs() -> Array[NPC]:
	var result: Array[NPC] = []
	for obj in _nearby_npcs:
		var npc := obj as NPC
		if npc != null and npc.can_receive_gifts():
			result.append(npc)
	result.sort_custom(func(a: NPC, b: NPC) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	return result


## Plays a one-shot Attack/Interact facing whatever direction the sprite is
## currently facing, then lets normal movement-driven animation resume.
func _play_action(animation_type: String) -> void:
	var direction := sprite.get_current_direction()
	sprite.play_animation(animation_type, direction)
	var duration := sprite.get_animation_duration(animation_type, direction)
	_action_end_msec = Time.get_ticks_msec() + int(duration * 1000.0)


## If the input direction is blocked but a small perpendicular nudge would
## clear it, shift the player there first. Softens tight corridor turns so
## they don't require pixel-precise alignment against the corner.
func _apply_corner_assist(input_dir: Vector2, speed: float) -> void:
	if input_dir == Vector2.ZERO:
		return

	var motion := input_dir * speed * get_physics_process_delta_time()
	if not test_move(global_transform, motion):
		return

	var perpendicular := Vector2(-input_dir.y, input_dir.x).normalized()
	var offset := CORNER_ASSIST_STEP
	while offset <= CORNER_ASSIST_MAX:
		for dir_sign: float in [1.0, -1.0]:
			var nudge: Vector2 = perpendicular * offset * dir_sign
			var nudged_transform := global_transform.translated(nudge)
			if not test_move(nudged_transform, motion):
				global_position += nudge
				return
		offset += CORNER_ASSIST_STEP
