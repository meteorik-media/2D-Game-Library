shader_type canvas_item;
// Palette-ramp recolor: only pixels painted in one of the palette's own 10 grays are
// remapped, to the same slot of another color's 10-tone ramp. Every other pixel (eyes,
// tongue, pure black / white, any colored art) is kept as drawn, so one layer can mix
// tintable gray with fixed colors.
//
// The palette image is read in reading order (row by row), 10 swatches per ramp, light ->
// dark. The LAST ramp is the gray one and is the lookup key. A pixel counts as one of those
// grays when its saturation and its value (HSV) are each within HSV_TOLERANCE (1%) of the
// swatch's; the grays are pure, so hue is meaningless and is not compared. The test uses the
// nearest texel (scaling blends neighbors). Alpha is kept.

const int RAMP_SIZE = 10;
const int GRAY_RAMP = 11;   // index of the gray ramp inside the palette
const float HSV_TOLERANCE = 0.01;

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform int ramp : hint_range(0, 11) = 0;

vec4 swatch(int n) {
	ivec2 s = textureSize(palette, 0);
	return texelFetch(palette, ivec2(n % s.x, n / s.x), 0);
}

// x = saturation, y = value
vec2 sat_val(vec3 c) {
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	return vec2(hi > 0.0 ? (hi - lo) / hi : 0.0, hi);
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	// The gray test reads the nearest texel, not the filtered color: scaling the sprite blends
	// two neighbor grays into a tone that matches no swatch, which would leave seams untinted.
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec4 near = texture(TEXTURE, (floor(UV / texel) + 0.5) * texel);
	vec2 sv = sat_val(near.rgb);
	COLOR = src;
	for (int i = 0; i < RAMP_SIZE; i++) {
		vec2 key = sat_val(swatch(GRAY_RAMP * RAMP_SIZE + i).rgb);
		if (abs(sv.x - key.x) <= HSV_TOLERANCE && abs(sv.y - key.y) <= HSV_TOLERANCE) {
			COLOR = vec4(swatch(ramp * RAMP_SIZE + i).rgb, src.a);
			break;
		}
	}
}
