class_name PaletteRamp
extends RefCounted
## Recolors gray sprites with a ramp of the reduced palette (see
## assets/shaders/palette_ramp.gdshader). `material(ramp)` returns a shared
## ShaderMaterial per ramp; ramp -1 (NONE) means "leave the art as it is".
##
## Palette layout: assets/palettes/library_palette.png, 16x8, read in
## reading order = 12 ramps x 10 tones (light -> dark) + 8 padding swatches.

const NONE := -1
const PINK := 0
const RED := 1
const ORANGE := 2
const YELLOW := 3
const OLIVE := 4
const GREEN := 5
const TEAL := 6
const BLUE := 7
const INDIGO := 8
const PURPLE := 9
const WINE := 10       # muted rose/maroon ramp
const GRAY := 11        # the key ramp; mapping gray -> gray is a no-op
const COUNT := 12

const PALETTE := preload("res://assets/palettes/library_palette.png")
const SHADER := preload("res://assets/shaders/palette_ramp.gdshader")

static var _cache := {}   # ramp -> ShaderMaterial

# Color names ("green", "wine", ...) -> ramp index.
const NAMES := {
	"pink": PINK, "red": RED, "orange": ORANGE, "yellow": YELLOW, "olive": OLIVE,
	"green": GREEN, "teal": TEAL, "blue": BLUE, "indigo": INDIGO, "purple": PURPLE,
	"wine": WINE, "gray": GRAY, "grey": GRAY,
	"gold": YELLOW, "lime": OLIVE, "cyan": TEAL,
}


## Ramp for a color name, NONE if the name isn't in the palette.
static func ramp_for(color_name: String) -> int:
	return NAMES.get(color_name.to_lower(), NONE)


static func material(ramp: int) -> ShaderMaterial:
	if ramp < 0 or ramp >= COUNT:
		return null
	if not _cache.has(ramp):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("palette", PALETTE)
		m.set_shader_parameter("ramp", ramp)
		_cache[ramp] = m
	return _cache[ramp]


static var _palette_image: Image

## One swatch of a ramp as a plain Color, for UI chips and HP bars that should match a tinted
## sprite. `slot` 0 = lightest .. 9 = darkest; 3 is a good mid tone. Gray for an unknown ramp.
static func swatch(ramp: int, slot: int = 3) -> Color:
	if ramp < 0 or ramp >= COUNT:
		ramp = GRAY
	if _palette_image == null:
		_palette_image = PALETTE.get_image()
	var n := ramp * 10 + clampi(slot, 0, 9)
	var w := _palette_image.get_width()
	return _palette_image.get_pixel(n % w, n / w)
