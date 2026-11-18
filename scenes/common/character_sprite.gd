class_name CharacterSprite
extends AnimatedSprite2D
## Directional character sprite driven by the Template-<AnimationType>-Sheet.png
## naming convention — see assets/characters/CHARACTER_SPRITES.md for the
## full spec. Slices whichever sheets exist for `identifier` into per-row
## looping animations at _ready(), and exposes play_moving()/play_idle() so
## a mover script only needs to know a semantic direction name
## ("north"/"south"/"east"/"west"), not which row/flip that maps to for the
## current world type.

const FRAME_SIZE := 32
const DISPLAY_SCALE := 2.0
## Top-Down's own grid cell size -- kept in sync by hand with
## topdown_world.gd's CELL_SIZE / topdown_floor.gd's CELL (there's no single
## shared source for it), used below for the same feet-anchor fix as the
## isometric one.
const TOPDOWN_CELL_SIZE := 32.0
const ANIMATION_TYPES := ["Attack", "Idle", "Interact", "Jump", "Rotate", "Run", "Walk"]
const ROW_NAMES := ["front", "diagonal_front", "side", "diagonal_back", "back"]
const SHEET_PATH_FORMAT := "res://assets/characters/%s-%s-Sheet.png"

## direction -> {row, flip}. Rows per CHARACTER_SPRITES.md: 0 front,
## 1 diagonal_front, 2 side, 3 diagonal_back, 4 back.
const TOPDOWN_ROW_MAP := {
	"south": {"row": 0, "flip": false},
	"east": {"row": 2, "flip": false},
	"west": {"row": 2, "flip": true},
	"north": {"row": 4, "flip": false},
}
const ISO_ROW_MAP := {
	"south": {"row": 1, "flip": false},
	"west": {"row": 1, "flip": true},
	"east": {"row": 3, "flip": false},
	"north": {"row": 3, "flip": true},
}

@export var identifier := "Template"
@export var is_isometric := false
@export var tint := Color.WHITE
## Multiplies DISPLAY_SCALE for this one instance -- every world Player/NPC
## leaves this at the default (1.0, so DISPLAY_SCALE alone decides their
## size, unchanged), but a minigame board with unusually small cells can
## bump a specific unit up (see ArcadeRunnerPlayer.SCALE_BOOST) without
## touching the shared constant everything else still relies on. Read here
## in _ready(), not applied after the fact, so the feet-anchor offset below
## scales together with it correctly regardless of when a caller sets it
## (any time before this node enters the tree).
@export var display_scale_multiplier := 1.0

var _row_map: Dictionary
var _current_direction := "south"
var _flash_tween: Tween
## The feet-anchor Y offset _ready() lands on below, kept around so a
## caller that wants to visually lift this sprite for a moment (e.g. a
## jump arc -- see ArcadeRunnerPlayer) has a known "ground level" to offset
## FROM and return TO, instead of re-deriving the same offset math itself.
var ground_offset_y := 0.0


func _ready() -> void:
	_row_map = ISO_ROW_MAP if is_isometric else TOPDOWN_ROW_MAP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var display_scale := DISPLAY_SCALE * display_scale_multiplier
	scale = Vector2(display_scale, display_scale)
	if is_isometric:
		# The iso floor/wall tiles anchor their local origin at the diamond's
		# CENTER (see iso_tileset.tres / gen_iso_placeholder_tiles.gd's
		# texture_origin trick -- the same convention every grid position in
		# this world already follows). An AnimatedSprite2D is centered on its
		# own position by default though, so without this the character's
		# visual FEET sit a half-frame below the node's true grid position --
		# which reads as "there's still a whole tile of floor in front of me"
		# right up against a wall the collision (unaffected by this, still
		# centered on the node's origin) has already stopped the player at.
		ground_offset_y = -FRAME_SIZE * display_scale / 2.0
		position.y = ground_offset_y
	else:
		# Top-Down's own tile is only TOPDOWN_CELL_SIZE tall -- half the
		# displayed sprite's height. Centered (the default), the visual feet
		# overhang TOPDOWN_CELL_SIZE/2 px past the tile's own bottom edge,
		# into whatever's directly in front (a wall, a placed block...),
		# well past where the actual (tile-sized) collision shape stops
		# movement -- this is what reads as "a placed block's hitbox sits
		# half a tile below its sprite" (the block's own draw and collision
		# already match exactly; it's the PLAYER's sprite overhanging into
		# it). Same fix as isometric above: shift the sprite up so its feet
		# land on the tile's bottom edge instead of its centre.
		ground_offset_y = -(FRAME_SIZE * display_scale / 2.0 - TOPDOWN_CELL_SIZE / 2.0)
		position.y = ground_offset_y
	modulate = tint
	sprite_frames = _build_sprite_frames()
	play_idle()


## Brief red flash on taking a hit, settling back to `tint` (not a bare white).
func flash_hit(color := Color(1, 0.35, 0.35)) -> void:
	if _flash_tween:
		_flash_tween.kill()
	modulate = color
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", tint, 0.2)


## Falls back to Walk if the character has no Run sheet. Safe to call before
## _ready() has built sprite_frames (e.g. a caller that plays an animation
## right after add_child(), same frame a freshly-added child's own _ready()
## may not have run yet -- see ArcadeRunnerPlayer.setup()) -- _play() itself
## already no-ops on a null sprite_frames, this just avoids crashing before
## reaching it.
func play_moving(direction: String, sprinting: bool = false) -> void:
	var animation_type := "Run" if sprinting and sprite_frames != null and sprite_frames.has_animation("Run_front") else "Walk"
	play_animation(animation_type, direction)


## direction defaults to whatever we were last facing, so stopping doesn't
## reset the character to face south.
func play_idle(direction: String = "") -> void:
	play_animation("Idle", direction if direction != "" else _current_direction)


## Public entry point for any AnimationType — Attack/Interact/Jump/Run/etc,
## not just the Idle/Walk states play_idle()/play_moving() cover. `Rotate`
## has no directions; pass any direction string for it, it's ignored.
func play_animation(animation_type: String, direction: String) -> void:
	_play(direction, animation_type)


## Whichever direction was last actually faced (walking or otherwise) — for
## callers (e.g. Attack/Interact input) that want "face whatever way the
## character is currently facing" without tracking it themselves.
func get_current_direction() -> String:
	return _current_direction


## Seconds for one playthrough of `animation_type` facing `direction`, from
## its frame count / playback speed -- every CharacterSprite animation loops
## (see CHARACTER_SPRITES.md), so this is how a caller times a one-shot
## action (Attack/Interact) instead of it looping forever. Returns 0.0 if
## that sheet/direction combo doesn't exist.
func get_animation_duration(animation_type: String, direction: String) -> float:
	if sprite_frames == null:
		return 0.0

	var anim_name: String
	if animation_type == "Rotate":
		anim_name = "Rotate"
	elif _row_map.has(direction):
		anim_name = "%s_%s" % [animation_type, ROW_NAMES[_row_map[direction]["row"]]]
	else:
		return 0.0

	if not sprite_frames.has_animation(anim_name):
		return 0.0
	var speed := sprite_frames.get_animation_speed(anim_name)
	if speed <= 0.0:
		return 0.0
	return sprite_frames.get_frame_count(anim_name) / speed


func _play(direction: String, animation_type: String) -> void:
	if sprite_frames == null:
		return

	# No directional rows for Rotate -- one flat frame strip, ignore direction.
	if animation_type == "Rotate":
		if sprite_frames.has_animation("Rotate") and (animation != "Rotate" or not is_playing()):
			play("Rotate")
		return

	if not _row_map.has(direction):
		return
	_current_direction = direction

	var row_info: Dictionary = _row_map[direction]
	flip_h = row_info["flip"]

	var anim_name := "%s_%s" % [animation_type, ROW_NAMES[row_info["row"]]]
	if not sprite_frames.has_animation(anim_name):
		return
	if animation != anim_name or not is_playing():
		play(anim_name)


func _build_sprite_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	for animation_type in ANIMATION_TYPES:
		var path := SHEET_PATH_FORMAT % [identifier, animation_type]
		if not ResourceLoader.exists(path):
			continue
		var texture: Texture2D = load(path)
		var cols := int(texture.get_width() / FRAME_SIZE)
		var rows := int(texture.get_height() / FRAME_SIZE)

		if animation_type == "Rotate":
			# No directional rows -- a flat frame strip for character-select
			# / inventory previews, not tied to any movement key.
			_add_row_animation(frames, "Rotate", texture, 0, cols)
			continue

		for row in mini(rows, ROW_NAMES.size()):
			var anim_name := "%s_%s" % [animation_type, ROW_NAMES[row]]
			_add_row_animation(frames, anim_name, texture, row, cols)

	return frames


func _add_row_animation(frames: SpriteFrames, anim_name: String, texture: Texture2D, row: int, cols: int) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, true)
	frames.set_animation_speed(anim_name, 8.0)
	for col in cols:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(col * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(anim_name, atlas)
