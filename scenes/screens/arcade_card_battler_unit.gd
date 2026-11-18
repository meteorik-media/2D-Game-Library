class_name ArcadeCardBattlerUnit
extends Node2D
## One card-battler unit on either side of a lane -- a Battler-backed
## CharacterSprite (the same generic "Template" sheet every Player/NPC/other
## minigame unit already uses), same "real walking NPC, not a flat drawn
## block" treatment as ArcadeTowerDefenseTower/-Enemy. Doesn't walk anywhere
## itself (a card-battler lane is binary: occupied or not, see
## ArcadeCardBattlerBoard) -- only ever idles (CharacterSprite's own
## _ready() already starts that) or plays a one-shot Attack/Jump swing when
## its lane resolves combat, snapping back to Idle on its own once that one
## loop finishes (see _start_action_timer()) instead of looping the action
## forever until the next "Terminar turno" -- it used to stay stuck
## mid-swing the whole round otherwise.
##
## `cell_size` (setup()'s 3rd param) scales this sprite proportionally to
## whichever cell_size it's handed -- Isometric boards here use a noticeably
## bigger cell_size than Top-Down's (see ArcadeCardBattler.ISO_CELL_SIZE),
## and without this the sprite's own pixel size would've stayed fixed while
## the board around it grew. Unlike ArcadeRunnerPlayer's own SCALE_BOOST,
## there's no EXTRA flat multiplier on top of that ratio here -- this board
## packs 3 units per side into the same lane's depth, tight enough that an
## absolute boost read as way too big once actually seen, where
## Runner's single sprite per lane had the opposite problem instead.
const BASELINE_CELL_SIZE := 56.0

## Health bar geometry, in px at BASELINE_CELL_SIZE -- scaled by the same
## `cell_size` ratio as the sprite itself (see setup()) so it stays in
## proportion on a bigger Isometric board instead of reading as a tiny
## sliver next to a scaled-up character.
const HEALTH_BAR_WIDTH := 34.0
const HEALTH_BAR_HEIGHT := 5.0
const HEALTH_BAR_GAP := 4.0

var battler: Battler
var card_id: StringName
var sprite: CharacterSprite
var _action_timer: Timer
var _bar_size_ratio := 1.0


func setup(is_isometric: bool, tint: Color, cell_size: float = BASELINE_CELL_SIZE) -> void:
	_bar_size_ratio = cell_size / BASELINE_CELL_SIZE
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = is_isometric
	sprite.tint = tint
	sprite.display_scale_multiplier = _bar_size_ratio
	add_child(sprite)

	_action_timer = Timer.new()
	_action_timer.one_shot = true
	_action_timer.timeout.connect(_on_action_finished)
	add_child(_action_timer)


func play_attack(facing: String) -> void:
	sprite.play_animation("Attack", facing)
	_start_action_timer("Attack", facing)


## A healer's turn: no single target to aim at (see
## ArcadeCardBattlerBoard._apply_heal()), same idea as
## ArcadeTowerDefenseTower's AOE type playing Jump instead of an Attack swing.
func play_heal() -> void:
	var direction := sprite.get_current_direction()
	sprite.play_animation("Jump", direction)
	_start_action_timer("Jump", direction)


## Times how long this one Attack/Jump loop actually lasts (frame count /
## playback speed, see CharacterSprite.get_animation_duration()) and comes
## back to Idle exactly when it ends, instead of leaving the action looping
## on screen until the round's next attack overwrites it.
func _start_action_timer(animation_type: String, direction: String) -> void:
	var duration := sprite.get_animation_duration(animation_type, direction)
	if duration <= 0.0:
		return
	_action_timer.stop()
	_action_timer.wait_time = duration
	_action_timer.start()


func _on_action_finished() -> void:
	sprite.play_idle()


## A quick death fade instead of just vanishing -- same idea as
## ArcadeTowerDefenseEnemy.die().
func die() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	fade.tween_callback(queue_free)


## A small HP bar floating above the sprite's head -- battler.hp changes
## happen entirely off-screen (Battler is a plain RefCounted, no signals),
## so ArcadeCardBattlerBoard explicitly calls queue_redraw() right after any
## take_damage()/heal() that actually lands (see its _resolve_action()/
## _apply_heal()) instead of this polling every frame for a turn-based board
## that otherwise never needs to redraw on its own.
func _draw() -> void:
	if battler == null or battler.max_hp <= 0:
		return
	var width := HEALTH_BAR_WIDTH * _bar_size_ratio
	var height := HEALTH_BAR_HEIGHT * _bar_size_ratio
	# sprite.position.y is CharacterSprite's own feet-anchor offset (see its
	# _ready()) -- half its own frame height above that is roughly the top
	# of the character's head, on top of which this bar floats.
	var top := sprite.position.y - sprite.scale.y * CharacterSprite.FRAME_SIZE / 2.0 - HEALTH_BAR_GAP * _bar_size_ratio - height
	var rect := Rect2(Vector2(-width / 2.0, top), Vector2(width, height))
	draw_rect(rect, Color(0.08, 0.08, 0.08, 0.85))

	var ratio := clampf(float(battler.hp) / float(battler.max_hp), 0.0, 1.0)
	var fill_color := Color(0.85, 0.25, 0.25)
	if ratio > 0.6:
		fill_color = Color(0.3, 0.8, 0.35)
	elif ratio > 0.3:
		fill_color = Color(0.85, 0.75, 0.2)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), fill_color)
