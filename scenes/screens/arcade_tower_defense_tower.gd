class_name ArcadeTowerDefenseTower
extends Node2D
## One placed tower: a stationary CharacterSprite (the same generic
## Template every NPC in the game uses, just tinted per type -- see
## ArcadeTowerDefenseBoard._tower_color()) that idles between shots and
## plays a real animation when it fires, instead of the flat colored block
## this minigame started with:
##   - MELEE/RANGED fire a real Attack swing aimed at whatever they're
##     about to hit (see CharacterSprite/CHARACTER_SPRITES.md -- the same
##     animation type HOSTILE NPCs already use for their own attacks).
##   - AOE has no single target to aim at, so it plays Jump instead (one of
##     the sheet set every Template character already has).

var type: int  # ArcadeTowerDefenseBoard.TowerType
var cooldown_left := 0.0
## Upgrade levels (see ArcadeTowerDefenseBoard.UPGRADE_TRACK/upgrade_tower())
## -- 0 = base stats, each level applied multiplicatively on top of
## TOWER_STATS' own base cooldown/attack (see effective_cooldown()/
## effective_attack()).
var attack_speed_level := 0
var attack_power_level := 0
var sprite: CharacterSprite


func setup(p_type: int, is_isometric: bool, tint: Color) -> void:
	type = p_type
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = is_isometric
	sprite.tint = tint
	add_child(sprite)


func play_idle() -> void:
	sprite.play_idle()


func play_attack(facing: String) -> void:
	sprite.play_animation("Attack", facing)


func play_jump() -> void:
	sprite.play_animation("Jump", sprite.get_current_direction())
