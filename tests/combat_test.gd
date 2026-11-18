extends Node
## Health component, the directional Attack arc, hostile NPC contact damage
## and the defeat flow, in the Top-Down room.
##   <godot> --headless res://tests/combat_test.tscn

var _failures := 0


func _ready() -> void:
	_test_health()
	await _test_world()
	await _test_jump()
	await _test_jump_climbs_a_placed_block_but_not_a_wall()
	await _test_iso_jump_climbs_a_placed_block()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_health() -> void:
	var h := Health.new()
	add_child(h)
	h.setup(100)
	var died := [false]
	h.died.connect(func() -> void: died[0] = true)
	h.take_damage(30)
	_check("damage lowers hp", h.hp == 70)
	h.heal(500)
	_check("heal clamps to max", h.hp == 100)
	h.take_damage(999)
	_check("hp never goes below 0, died emitted once dead", h.hp == 0 and died[0] and h.is_dead())
	h.heal(10)
	_check("dead stays dead", h.hp == 0)


func _test_world() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	var player: Player = world.get_node("Player")
	var hostile: NPC = world.get_node("HostileNPC")
	var friendly: NPC = world.get_node("NPC")
	var combat: PlayerCombat = player._combat
	# Park both NPCs so patrolling doesn't move them during the checks.
	hostile.pause_seconds = 999.0

	# --- Attack arc ---
	player.global_position = hostile.global_position + Vector2(-50, 0)
	player.sprite.play_animation("Idle", "east")
	combat.attack()
	_check("facing the hostile in range hits it (100 -> %d)" % hostile.health.hp, hostile.health.hp == 75)

	player.sprite.play_animation("Idle", "west")
	combat.attack()
	_check("facing AWAY from it does not hit", hostile.health.hp == 75)

	player.sprite.play_animation("Idle", "east")
	player.global_position = hostile.global_position + Vector2(-200, 0)
	combat.attack()
	_check("out of range does not hit", hostile.health.hp == 75)

	friendly.take_damage(999)
	_check("INTERACTABLE NPC ignores damage", not friendly.is_dead() and friendly.health.hp == friendly.max_hp)

	# --- Contact damage (physics has to notice the player in ProximityArea) ---
	player.global_position = hostile.global_position + Vector2(-30, 0)
	await get_tree().create_timer(0.4).timeout
	_check("hostile hits the player by contact (hp %d)" % combat.health.hp, combat.health.hp < combat.health.max_hp)

	# --- Killing the hostile ---
	player.global_position = hostile.global_position + Vector2(-50, 0)
	player.sprite.play_animation("Idle", "east")
	for i in 3:
		combat.attack()
	_check("hostile dies after enough hits", hostile.is_dead())
	_check("dead hostile is no longer an attack target", not hostile.is_in_group("npcs"))

	# --- Defeat ---
	player.take_damage(999)
	_check("player defeated at 0 hp", combat.is_dead())
	await get_tree().process_frame
	_check("defeat overlay shown", _find(world, "DefeatOverlay") != null)
	var hp_before := combat.health.hp
	player.take_damage(10)
	_check("dead player takes no more damage", combat.health.hp == hp_before)


## The overworld's own jump (Space only -- see player.gd's
## _unhandled_input()) plays a one-shot animation gated the same way Attack/
## Interact already are (_action_end_msec); see _test_jump_climbs_a_placed_
## block_but_not_a_wall() below for its REAL effect (climbing onto a placed
## block). Calling _unhandled_input() directly (an InputEventAction's own
## is_action_pressed() only checks the event itself, not the InputMap
## dispatch path) skips needing to route a real event through
## Input.parse_input_event() and wait out extra frames.
func _test_jump() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	var player: Player = world.get_node("Player")

	var e := InputEventAction.new()
	e.action = &"jump"
	e.pressed = true
	player._unhandled_input(e)
	_check("pressing jump plays a Jump animation", player.sprite.animation.begins_with("Jump"))

	var end_before: int = player._action_end_msec
	player._unhandled_input(e)  # re-pressed immediately, still inside the gate
	_check("re-pressing jump mid-animation doesn't restart the gate (no spamming through it)",
			player._action_end_msec == end_before)

	world.queue_free()
	await get_tree().process_frame


## The real gameplay effect behind jump: a placed block sits on its own
## dedicated collision bit (PlacedObject.COLLISION_LAYER / Player.BLOCK_MASK)
## that a wall never carries (Player.WALL_MASK) -- dropping BLOCK_MASK from
## the player's own collision_mask (mid-jump, OR for as long as it's
## already standing on top of one, via _is_over_block()'s own point query)
## lets it pass through/stand on a block specifically, while WALL_MASK
## staying in the mask at all times means a wall is never climbable that
## way. Calls _physics_process() directly (same trick tests elsewhere in
## this project use for other per-frame simulation logic, e.g.
## ArcadeRunner._process()) for a fully deterministic step, instead of
## waiting out real engine frames with whatever the real Input state
## happens to be.
func _test_jump_climbs_a_placed_block_but_not_a_wall() -> void:
	var world: Node = load("res://scenes/worlds/topdown_world/topdown_world.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	var player: Player = world.get_node("Player")

	var block := PlacedObject.spawn(world, ItemDb.get_item(&"wood_block"), world.room_cell("main", 3, 3))
	await get_tree().physics_frame  # let the physics server register its new collision shape
	_check("a placed block's collision sits on BLOCK_MASK, never on WALL_MASK",
			block.collision_layer == PlacedObject.COLLISION_LAYER and PlacedObject.COLLISION_LAYER & Player.WALL_MASK == 0)

	player.global_position = block.global_position + Vector2(500, 500)  # nowhere near it
	player._physics_process(0.016)
	_check("far from any block, the normal mask (walls + blocks) applies",
			player.collision_mask == Player.BASE_MASK and not player._is_over_block())

	player._jump_end_msec = Time.get_ticks_msec() + 1000  # simulate a jump still "in the air"
	player._physics_process(0.016)
	_check("mid-jump, BLOCK_MASK is dropped but WALL_MASK never is",
			player.collision_mask == Player.WALL_MASK)

	player._jump_end_msec = 0  # jump window over...
	player.global_position = block.global_position  # ...but now actually standing on the block
	player._physics_process(0.016)
	_check("standing on a block keeps BLOCK_MASK dropped even once the jump window itself has ended",
			player._is_over_block() and player.collision_mask == Player.WALL_MASK)
	_check("...and the sprite visibly rises to reflect it",
			is_equal_approx(player.sprite.position.y, player.sprite.ground_offset_y - Player.STEP_UP_PX))

	player.global_position = block.global_position + Vector2(500, 500)  # step back off it
	player._physics_process(0.016)
	_check("stepping off the block restores the normal mask and ground height",
			player.collision_mask == Player.BASE_MASK
			and is_equal_approx(player.sprite.position.y, player.sprite.ground_offset_y))

	world.queue_free()
	await get_tree().process_frame


## Same idea as _test_jump_climbs_a_placed_block_but_not_a_wall(), just
## confirming IsoPlayerMover's own copy works too and that its STEP_UP_PX
## (PlacedObject.CUBE_HEIGHT, how tall a block's cube actually stands in
## THIS world shape) resolves correctly cross-script.
func _test_iso_jump_climbs_a_placed_block() -> void:
	var world: Node = load("res://scenes/worlds/isometric_world/isometric_world.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	var player: IsoPlayerMover = world.get_node("Player")

	var block := PlacedObject.spawn(world, ItemDb.get_item(&"wood_block"), world.room_cell("main", 3, 3))
	await get_tree().physics_frame

	player.global_position = block.global_position
	player._physics_process(0.016)
	_check("Isometric: standing on a block drops BLOCK_MASK (WALL_MASK stays) and lifts the sprite by CUBE_HEIGHT",
			player.collision_mask == IsoPlayerMover.WALL_MASK
			and is_equal_approx(player.sprite.position.y, player.sprite.ground_offset_y - PlacedObject.CUBE_HEIGHT))

	world.queue_free()
	await get_tree().process_frame


func _find(root: Node, node_name: String) -> Node:
	return root.find_child(node_name, true, false)
