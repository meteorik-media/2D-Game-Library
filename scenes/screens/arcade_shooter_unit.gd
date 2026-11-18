class_name ArcadeShooterUnit
extends Node2D
## One deployed shooter, travelling ArcadeShooter's shared loop route: a
## tinted CharacterSprite (the same generic Template every NPC/tower in the
## game uses -- see ArcadeTowerDefenseTower, the same pattern) instead of
## the flat ColorRect marker this minigame started with. In the dispenser
## columns a shooter is still just a colored block (see ArcadeShooter's
## token buttons); this is only what it looks like once launched onto the
## board's edge.

var sprite: CharacterSprite
var ammo_label: Label


func setup(is_isometric: bool, tint: Color) -> void:
	sprite = CharacterSprite.new()
	sprite.identifier = "Template"
	sprite.is_isometric = is_isometric
	sprite.tint = tint
	add_child(sprite)

	ammo_label = Label.new()
	ammo_label.add_theme_font_size_override("font_size", 14)
	ammo_label.add_theme_color_override("font_color", Color.WHITE)
	ammo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	ammo_label.add_theme_constant_override("outline_size", 4)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.custom_minimum_size = Vector2(40, 16)
	ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ammo_label)


## sprite.ground_offset_y is only known once the sprite's own _ready() has
## run -- since setup() adds it as a child BEFORE this whole unit is itself
## added to the board, that happens (bottom-up) just before this _ready(),
## so it's safe to read here.
func _ready() -> void:
	var top_edge: float = sprite.ground_offset_y - CharacterSprite.FRAME_SIZE * CharacterSprite.DISPLAY_SCALE / 2.0
	ammo_label.position = Vector2(-ammo_label.custom_minimum_size.x / 2.0, top_edge - 16.0)


func set_ammo(ammo: int) -> void:
	ammo_label.text = str(ammo)


func play_idle() -> void:
	sprite.play_idle()


## "Sliding" along the board's edge is just a Walk cycle always facing
## whichever way keeps it looking at the board's center -- see ArcadeShooter's
## per-step facing_from_delta() call.
func play_slide(direction: String) -> void:
	sprite.play_moving(direction, false)


func play_attack(facing: String) -> void:
	sprite.play_animation("Attack", facing)
