class_name TeleportDoor
extends Area2D
## A walk-through doorway: entering its Area2D calls `on_enter` once per
## crossing (re-arms once the player leaves), same walk-over-to-trigger idea
## as ItemPickup. Generic -- used for the arcade <-> Coliseo round trip, but
## not tied to it; any world can spawn one wherever its own grid puts a door.
## Drawn as a placeholder ring until real art exists.

## Kept well under a cell (32px in Top-Down): the arrival spot on the other
## side must clear RADIUS + the player's own collision half-size (16px) or
## the player lands back inside the trigger and immediately bounces again.
const RADIUS := 14.0
const RING_COLOR := Color(0.9, 0.85, 0.3, 0.6)

var on_enter: Callable

var _fired := false


## Places a door at `world_pos` in `parent`, calling `callback` (a Callable
## taking no arguments) the first time the player walks into it.
static func spawn(parent: Node, world_pos: Vector2, callback: Callable) -> TeleportDoor:
	var door := TeleportDoor.new()
	door.position = world_pos
	door.on_enter = callback
	parent.add_child(door)
	return door


func _init() -> void:
	collision_layer = 0
	collision_mask = 2  # the player's layer (same as ItemPickup/NPC ProximityArea)


func _ready() -> void:
	add_to_group("teleport_doors")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if _fired or not body.is_in_group("player"):
		return
	_fired = true
	if on_enter.is_valid():
		# Deferred: on_enter changes scene (see Teleport.go()/return_from()),
		# and freeing nodes mid physics-callback (this is one) isn't allowed.
		on_enter.call_deferred()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_fired = false


func _draw() -> void:
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 24, RING_COLOR, 3.0)
