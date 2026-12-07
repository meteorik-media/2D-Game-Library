class_name PortraitView
extends Control
## A layered pixel-art portrait: hair back, skin, accessory, face (eyes half and mouth half,
## animated apart) and hair. Blinks on its own, moves the mouth while `talking`, and passes
## through a half-closed frame when the mood changes.

const SIZE := Vector2(256, 256)  # 320 px art with 10 px blocks: 0.8 keeps pixels square
const MOODS := ["neutral", "happy", "sad", "angry", "content", "bored", "laugh", "shy", "sleepy", "smug", "surprised", "thinking"]
const FACE_CUT := 210  # art row under the nose: eyes above, mouth below
const ART_SIZE := 320
const STEP := 0.125
const MOUTH_STEP := 0.2
const BLINK_GAP := Vector2(2.5, 6.0)

var talking := false
var mood := "neutral"

var _layers := {}
var _blink_in := 3.0
var _sequence: Array = []  # eye frames still to play (blink or mood change)
var _step_left := 0.0
var _mouth_left := 0.0
var _mouth := 1
var _accessory_frame := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ["hair_back", "skin", "accessory", "eyes", "mouth", "hair"]:
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.size = SIZE
		add_child(rect)
		_layers[id] = rect
	var cut := SIZE.y * FACE_CUT / ART_SIZE
	_layers["eyes"].size.y = cut
	_layers["mouth"].position.y = cut
	_layers["mouth"].size.y = SIZE.y - cut


func set_look(look: Dictionary) -> void:
	var hair: String = look["hair"]
	var accessory: String = look["accessory"]
	_layers["skin"].texture = load(PortraitLooks.art("skin", "base", "skin"))
	_layers["hair"].texture = null if hair == "none" else load(PortraitLooks.art("hair", hair, "hair"))
	_layers["hair_back"].texture = null if hair == "none" else load(PortraitLooks.art("hair", hair, "hair_back"))
	_layers["accessory"].set_meta("style", accessory)
	var skin := PaletteRamp.material(PaletteRamp.ramp_for(look["skin_color"]))
	for id: String in ["skin", "eyes", "mouth"]:
		_layers[id].material = skin
	for id: String in ["hair", "hair_back"]:
		_layers[id].material = PaletteRamp.material(PaletteRamp.ramp_for(look["hair_color"]))
	_layers["accessory"].material = PaletteRamp.material(PaletteRamp.ramp_for(look["accessory_color"]))
	_show_accessory()
	_show_face()


## Unknown names fall back to neutral.
func set_mood(value: String) -> void:
	var next := value if value in MOODS else "neutral"
	if next == mood:
		return
	_sequence = ["face_%s_half" % mood, "blink", "face_%s_half" % next]
	_step_left = STEP
	mood = next
	_show_face()


func _process(delta: float) -> void:
	_accessory_frame = fmod(_accessory_frame + delta * 8.0, 4.0)
	_show_accessory()
	if _sequence.is_empty():
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_in = randf_range(BLINK_GAP.x, BLINK_GAP.y)
			_sequence = ["face_%s_half" % mood, "blink", "face_%s_half" % mood]
			_step_left = STEP
	else:
		_step_left -= delta
		if _step_left <= 0.0:
			_sequence.pop_front()
			_step_left = STEP
	if talking:
		_mouth_left -= delta
		if _mouth_left <= 0.0:
			_mouth_left = MOUTH_STEP
			_mouth = 2 + (_mouth - 1 + randi() % 2) % 3  # an open shape (2..4), never the same twice
	_show_face()


func eye_frame() -> String:
	return "face_%s" % mood if _sequence.is_empty() else String(_sequence[0])


func mouth_frame() -> String:
	return "mouth_%d" % _mouth if talking else "face_%s" % mood


func _show_face() -> void:
	_layers["eyes"].texture = _region(eye_frame(), 0, FACE_CUT)
	_layers["mouth"].texture = _region(mouth_frame(), FACE_CUT, ART_SIZE - FACE_CUT)


func _show_accessory() -> void:
	var style: String = _layers["accessory"].get_meta("style", "none")
	_layers["accessory"].texture = null if style == "none" else load(
			PortraitLooks.art("accessory", style, "accessory_%d" % (int(_accessory_frame) + 1)))


static var _regions := {}

static func _region(file: String, top: int, height: int) -> AtlasTexture:
	var key := "%s_%d" % [file, top]
	if not _regions.has(key):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(PortraitLooks.art("face", "base", file))
		atlas.region = Rect2(0, top, ART_SIZE, height)
		_regions[key] = atlas
	return _regions[key]
