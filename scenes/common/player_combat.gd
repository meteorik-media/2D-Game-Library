class_name PlayerCombat
extends Node
## Everything combat-related the two player controllers (Player,
## IsoPlayerMover) share: hit points + HUD bar, taking damage, the defeat
## flow, and the Attack hitbox.
##
## The Attack hitbox is a directional ARC in front of the player, not "whichever
## NPC you're standing next to": a target is hit if it is within ATTACK_RANGE
## AND inside ATTACK_HALF_ANGLE_DEG either side of the facing direction.

const MAX_HP := 100
const ATTACK_DAMAGE := 25
const ATTACK_RANGE := 72.0
const ATTACK_HALF_ANGLE_DEG := 60.0

var health: Health

var _body: CharacterBody2D
var _sprite: CharacterSprite
var _facing_vector: Callable  # () -> Vector2, screen-space vector the player faces
var _hud: HealthHud


func setup(body: CharacterBody2D, sprite: CharacterSprite, facing_vector_fn: Callable) -> void:
	_body = body
	_sprite = sprite
	_facing_vector = facing_vector_fn

	health = Health.new()
	add_child(health)
	health.setup(MAX_HP)
	health.died.connect(_on_died)

	_hud = HealthHud.new()
	add_child(_hud)
	_hud.bind(health)


func is_dead() -> bool:
	return health.is_dead()


func take_damage(amount: int) -> void:
	if is_dead():
		return
	# Worn clothes soak up damage (but a hit always does at least 1).
	health.take_damage(maxi(1, amount - Inventory.equipped_defense()) if amount > 0 else amount)
	if not is_dead():
		_sprite.flash_hit()


## Heals unless dead or already at full health. Returns whether it applied.
func heal(amount: int) -> bool:
	if is_dead() or health.hp >= health.max_hp:
		return false
	health.heal(amount)
	return true


## Damages every NPC inside the attack arc. Timing/cooldown is the caller's
## job (the movers gate it on the Attack animation length).
func attack() -> void:
	var facing: Vector2 = _facing_vector.call()
	DevTools.report_arc(_body.global_position, facing, ATTACK_RANGE, deg_to_rad(ATTACK_HALF_ANGLE_DEG))

	# The selected hotbar item, if it's a TOOL, changes what the swing does.
	var tool := Inventory.active_item()
	if tool != null and tool.category != Item.Category.TOOL:
		tool = null
	var damage := ATTACK_DAMAGE + (tool.damage_bonus if tool != null else 0)

	for node in get_tree().get_nodes_in_group("npcs"):
		var target := node as NPC
		if target != null and not target.is_dead() and is_in_arc(target.global_position, facing):
			target.take_damage(damage)
	if tool != null and tool.can_break:
		for node in get_tree().get_nodes_in_group("placed"):
			var placed := node as PlacedObject
			if placed != null and not placed.item.unbreakable and not placed.is_queued_for_deletion() and is_in_arc(placed.global_position, facing):
				placed.break_object()


## Is `point` within range and inside the arc around `facing`?
func is_in_arc(point: Vector2, facing: Vector2) -> bool:
	var to_point := point - _body.global_position
	var distance := to_point.length()
	if distance > ATTACK_RANGE:
		return false
	if distance < 8.0:
		return true  # standing on top of it
	return facing.normalized().dot(to_point / distance) >= cos(deg_to_rad(ATTACK_HALF_ANGLE_DEG))


func _on_died() -> void:
	_body.set_movement_locked(true)
	_sprite.play_idle()
	_hud.show_defeat()
