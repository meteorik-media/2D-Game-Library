class_name ArcadeTowerDefenseEnemy
extends Node2D
## One tower-defense enemy: a Battler-backed CharacterSprite that walks
## ArcadeTowerDefenseBoard's fixed U-shaped path -- a real "walking NPC"
## (reuses the exact same Template CharacterSprite the world's own Player/
## NPC use, just tinted differently) rather than the flat drawn circle this
## minigame started with. No GridActor/physics involved: a minigame board
## isn't a physics world, so `progress` (a float index into the board's own
## `path` array) IS the single source of truth, and the board itself moves
## this node (position + facing) from it every tick() -- see
## ArcadeTowerDefenseBoard._advance_enemies().

var battler: Battler
## A float index into the owning board's `path` array -- e.g. 2.5 is
## halfway between path[2] and path[3]. Starts at -1 (one cell before the
## path's own start, so it visibly walks ON before it's attackable) and
## leaks once it reaches `path.size()`.
var progress := -1.0
var speed := 1.0  # path cells/second
## Purely informational (see ArcadeTowerDefenseBoard.spawn_enemy()) -- the
## tint/stats already reflect it; nothing reads this back except tests.
var tough := false

var sprite: CharacterSprite


func setup(is_isometric: bool, tint: Color) -> void:
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = is_isometric
	sprite.tint = tint
	add_child(sprite)


func face(direction: String) -> void:
	sprite.play_moving(direction)


## A quick death fade instead of just vanishing (same idea as NPC._die()'s
## own fade) -- called once its Battler is confirmed dead, see
## ArcadeTowerDefenseBoard._damage_enemy().
func die() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	fade.tween_callback(queue_free)
