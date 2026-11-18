class_name ArcadeRunnerPlayer
extends Node2D
## The runner's own avatar: a real "walking NPC" (a tinted CharacterSprite,
## same Template sheet set every Player/NPC/tower-defense unit already uses)
## instead of a flat drawn shape -- ArcadeRunnerBoard drives its position
## every tick() from the board's lane math, same as ArcadeTowerDefenseEnemy/
## -Tower are driven by their own board.
##
## Always faces `forward_direction` (computed once at setup() from the
## board's own row-decreasing axis -- see GridSkin.facing_from_delta(),
## "running into the oncoming lanes") EXCEPT while actively sliding between
## lanes, when face() briefly points it the way it's actually moving on
## screen -- the same "recompute facing from real movement" idea
## ArcadeTowerDefenseBoard already uses for its enemies -- or mid-jump, when
## it plays a real Jump animation instead (see jump()).
##
## SCALE_BOOST makes this specific sprite noticeably bigger than
## CharacterSprite's own default DISPLAY_SCALE -- ArcadeRunnerBoard's cells
## are on the small side (same ballpark as every other minigame board), and
## at that size the default scale read as "mini" next to a draw_block()
## obstacle taking up a whole cell once actually seen on screen.
## setup()'s `cell_size` further scales this UP proportionally
## (relative to BASELINE_CELL_SIZE, the size this boost was actually tuned
## against) -- ArcadeRunner deliberately passes a bigger cell_size for
## Isometric specifically (see its own ISO_CELL_SIZE, and
## ArcadeRunnerBoard's own class doc for why), and without this the sprite's
## own pixel size would've stayed fixed while the cells around it grew,
## reintroducing the exact "mini" problem SCALE_BOOST was added to fix.
const BASELINE_CELL_SIZE := 56.0
const SCALE_BOOST := 1.45

## How long a jump lasts (seconds) -- while active, is_jumping() is true and
## ArcadeRunnerBoard lets a LOW hazard in the player's lane pass harmlessly
## instead of resolving as a hit (see its _resolve()). Fixed, not tied to
## the board's current scroll speed -- keeps the jump window predictable to
## time regardless of how fast a run has ramped up.
const JUMP_DURATION := 0.45
## How far (px, at BASELINE_CELL_SIZE -- see setup()'s own scaling) the
## sprite visually lifts off the ground at the peak of a jump -- purely
## cosmetic (see _apply_jump_offset()), doesn't change is_jumping()'s timing
## at all. Without this the Jump animation played but the character never
## actually left its ground plane on screen -- easy to miss that a "jump"
## did anything.
const JUMP_HEIGHT_PX := 26.0
## Ground shadow radii (x, y; at BASELINE_CELL_SIZE) -- see _draw(). A
## sprite offset alone read as too subtle to tell "the character actually
## left the ground" from a static glance -- a shadow that
## shrinks as the jump gets higher is the standard, much clearer cue.
const SHADOW_RADIUS := Vector2(14.0, 6.0)

var sprite: CharacterSprite
var forward_direction := "north"
var _jump_timer := 0.0
## _apply_jump_offset()'s own JUMP_HEIGHT_PX/SHADOW_RADIUS, scaled by
## setup()'s cell_size the same way the sprite's own display scale is --
## otherwise a bigger board (Isometric) would keep the same absolute jump
## height/shadow size, and it'd read as smaller relative to the now-bigger
## cells/obstacles.
var _jump_height_px := JUMP_HEIGHT_PX
var _shadow_radius := SHADOW_RADIUS
## 0 on the ground, 1 at the peak of a jump -- read by both
## _apply_jump_offset() (sprite lift) and _draw() (shadow shrink), so the
## two stay in lockstep without _draw() re-deriving the same arc math.
var _jump_arc := 0.0


func setup(is_isometric: bool, tint: Color, p_forward_direction: String, cell_size: float = BASELINE_CELL_SIZE) -> void:
	forward_direction = p_forward_direction
	var size_ratio := cell_size / BASELINE_CELL_SIZE
	_jump_height_px = JUMP_HEIGHT_PX * size_ratio
	_shadow_radius = SHADOW_RADIUS * size_ratio
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = is_isometric
	sprite.tint = tint
	sprite.display_scale_multiplier = SCALE_BOOST * size_ratio
	add_child(sprite)
	face_forward()
	queue_redraw()


func face_forward() -> void:
	sprite.play_moving(forward_direction, true)


func face(direction: String) -> void:
	sprite.play_moving(direction, true)


## Starts a jump if not already mid-air -- a real Jump animation (the same
## sheet ArcadeTowerDefenseTower's own AOE tower already uses), not a fake
## hop. Repeated presses while already jumping are ignored rather than
## restarting/extending it.
func jump() -> void:
	if is_jumping():
		return
	_jump_timer = JUMP_DURATION
	sprite.play_animation("Jump", sprite.get_current_direction())


func is_jumping() -> bool:
	return _jump_timer > 0.0


## Counts the jump timer down and updates the sprite's visual lift;
## ArcadeRunnerBoard.tick() calls this before it decides whether to
## override facing for the frame (see its _slide_player()) -- landing
## (timer hitting exactly 0 this call) goes straight back to face_forward()
## so the animation doesn't just freeze on Jump's last frame.
func tick(delta: float) -> void:
	if _jump_timer > 0.0:
		_jump_timer = maxf(0.0, _jump_timer - delta)
		if _jump_timer == 0.0:
			face_forward()
	_apply_jump_offset()


## A simple parabolic arc (0 at takeoff/landing, peaking at 1 halfway
## through) driving both the sprite's lift (this method) and the ground
## shadow's shrink (_draw()) -- see CharacterSprite.ground_offset_y. Runs
## every tick (not just while jumping) so it also snaps the sprite exactly
## back to ground level the instant a jump ends, rather than trusting float
## math to land on precisely 0 by itself.
func _apply_jump_offset() -> void:
	if _jump_timer <= 0.0:
		_jump_arc = 0.0
		sprite.position.y = sprite.ground_offset_y
	else:
		var progress := 1.0 - _jump_timer / JUMP_DURATION
		_jump_arc = 4.0 * progress * (1.0 - progress)
		sprite.position.y = sprite.ground_offset_y - _jump_height_px * _jump_arc
	queue_redraw()


## The ground shadow -- drawn at this Node2D's own local origin (the
## GROUND position ArcadeRunnerBoard actually drives, unlike `sprite`'s own
## position, which _apply_jump_offset() lifts away from it) so it stays
## planted on the tile regardless of how high the sprite currently floats
## above it. Shrinks as the jump gets higher -- the standard "you're in the
## air" cue a lone sprite offset alone didn't sell on its own.
func _draw() -> void:
	var shrink := 1.0 - 0.5 * _jump_arc
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(shrink, shrink * 0.45))
	draw_circle(Vector2.ZERO, _shadow_radius.x, Color(0.0, 0.0, 0.0, 0.35))
	draw_set_transform(Vector2.ZERO)


## Brief red flash on hitting a hazard -- reuses CharacterSprite's own hit
## feedback (see NPC/Player's own use of it), no new effect needed.
func hit_feedback() -> void:
	sprite.flash_hit()
