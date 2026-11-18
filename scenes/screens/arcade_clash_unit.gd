class_name ArcadeClashUnit
extends Node2D
## One deployed ArcadeClash troop/building/tower -- a Battler-backed
## CharacterSprite (the same generic "Template" sheet every minigame unit
## here already uses) that either paths freely across the open board
## toward whatever it's after (a troop/tower, see `domain` and
## ArcadeClashBoard._advance_unit()) or just sits in place forever until it
## dies (a building/tower -- `speed` doesn't apply to either). Plays a real
## Attack swing on every hit instead of a flat drawn shape, and shows a
## small floating HP bar the same way ArcadeCardBattlerUnit does (Battler
## itself has no signals, so the board calls queue_redraw() right after any
## take_damage() that actually lands).

const HEALTH_BAR_WIDTH := 30.0
const HEALTH_BAR_HEIGHT := 5.0
const HEALTH_BAR_GAP := 4.0

var battler: Battler
var troop_id: StringName
var is_player: bool
## Cached straight off the Troop at spawn time (see ArcadeClashBoard._spawn_unit())
## -- read constantly every tick, cheaper than a TroopDb.get_troop() lookup
## each time.
var kind: StringName = &"troop"
var domain: StringName = &"land"
## Troops only -- a deploy-time choice per unit (the "Guardia" stance), not a
## property of the troop type: a guarding troop never paths toward the enemy
## tower, it holds its deploy cell and only fights what comes into its own
## attack_range, like a building does (but with no lifespan countdown).
var guarding := false

## The single source of truth for where this unit actually is, in the
## board's own float (col, row) space -- `position` just mirrors it every
## tick (see ArcadeClashBoard._move_unit_toward()). `cell` is its rounded
## grid position, what pathfinding/deployment/occupancy checks actually key
## off of.
var cell_pos: Vector2
var cell: Vector2i

## Remaining grid cells (nearest first) a troop is currently walking toward
## its target -- see ArcadeClashBoard._path_for(). Always empty for a
## building/tower.
var path: Array[Vector2i] = []

## Counts down to its next hit while something's in range (ArcadeClashBoard.
## _fight()) -- starts at 0 so a freshly arrived unit can swing right away,
## same convention as ArcadeTowerDefenseTower.cooldown_left.
var attack_cooldown_left := 0.0
## Buildings only -- counts down to 0, then it self-destructs regardless of
## HP (see ArcadeClashBoard._tick_buildings()). Left at 0 for anything else.
var lifespan_left := 0.0

var sprite: CharacterSprite


func setup(p_is_isometric: bool, tint: Color) -> void:
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = p_is_isometric
	sprite.tint = tint
	add_child(sprite)


func face_moving(direction: String) -> void:
	sprite.play_moving(direction)


func play_attack(direction: String) -> void:
	sprite.play_animation("Attack", direction)


func play_idle() -> void:
	sprite.play_idle()


## A quick death fade instead of just vanishing -- same idea as every other
## minigame unit's die() here (ArcadeCardBattlerUnit/ArcadeTowerDefenseEnemy).
func die() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	fade.tween_callback(queue_free)


## Same floating HP bar treatment as ArcadeCardBattlerUnit._draw() -- see
## its own doc for why the geometry is anchored off the sprite's feet offset.
## The fill is colored by SIDE (green = player, red = rival), not by HP
## fraction -- a mirrored matchup (the same troop type on both
## sides) otherwise reads as identical at both ends of the board with
## nothing to tell them apart at a glance. Bar LENGTH still shows the
## remaining HP ratio either way, so that information isn't lost.
func _draw() -> void:
	if battler == null or battler.max_hp <= 0:
		return
	var top := sprite.position.y - sprite.scale.y * CharacterSprite.FRAME_SIZE / 2.0 - HEALTH_BAR_GAP - HEALTH_BAR_HEIGHT
	var rect := Rect2(Vector2(-HEALTH_BAR_WIDTH / 2.0, top), Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT))
	draw_rect(rect, Color(0.08, 0.08, 0.08, 0.85))

	var ratio := clampf(float(battler.hp) / float(battler.max_hp), 0.0, 1.0)
	var fill_color := Color(0.3, 0.8, 0.35) if is_player else Color(0.85, 0.25, 0.25)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), fill_color)
