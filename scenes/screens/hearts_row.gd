class_name HeartsRow
extends Control
## A row of `max_hearts` hearts (Favor levels, see Favor.MAX_LEVEL): the first
## `filled` ones in the theme's main color (UiKit.ACCENT), the rest dark
## (UiKit.LOCKED darkened). Drawn as polygons rather than a heart glyph so it
## doesn't depend on the font covering one. `progress` (0..1, optional) shades
## the NEXT heart partway in, e.g. the points toward the next Favor level -- the
## Social list leaves it at 0 so a heart is strictly on or off there.

var max_hearts := Favor.MAX_LEVEL
var filled := 0:
	set(value):
		filled = value
		queue_redraw()
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var heart_size := 22.0:
	set(value):
		heart_size = value
		_update_min_size()
		queue_redraw()
var gap := 6.0:
	set(value):
		gap = value
		_update_min_size()
		queue_redraw()

## Unit heart outline (about 32 wide) from the classic parametric curve, built once.
static var _outline := PackedVector2Array()


func _init(size := 22.0, hearts_filled := 0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart_size = size
	filled = hearts_filled


func _ready() -> void:
	OptionsStore.theme_changed.connect(_on_theme_changed)
	_update_min_size()


func _on_theme_changed(_theme: String) -> void:
	queue_redraw()


func _update_min_size() -> void:
	custom_minimum_size = Vector2(max_hearts * heart_size + (max_hearts - 1) * gap, heart_size)


static func _unit_outline() -> PackedVector2Array:
	if _outline.is_empty():
		for i in 40:
			var t := TAU * float(i) / 40.0
			_outline.append(Vector2(
				16.0 * pow(sin(t), 3.0),
				-(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) + 2.5))
	return _outline


func empty_color() -> Color:
	return UiKit.LOCKED.darkened(0.45)


func _draw() -> void:
	var scale_factor := heart_size / 32.0
	for i in max_hearts:
		var center := Vector2(i * (heart_size + gap) + heart_size / 2.0, size.y / 2.0)
		var poly := PackedVector2Array()
		for p in _unit_outline():
			poly.append(center + p * scale_factor)
		draw_colored_polygon(poly, UiKit.ACCENT if i < filled else empty_color())
		if i == filled and progress > 0.0:
			var cut := Rect2(center.x - heart_size / 2.0, center.y - heart_size, heart_size * progress, heart_size * 2.0)
			var rect_poly := PackedVector2Array([cut.position, Vector2(cut.end.x, cut.position.y), cut.end, Vector2(cut.position.x, cut.end.y)])
			for part in Geometry2D.intersect_polygons(poly, rect_poly):
				draw_colored_polygon(part, UiKit.ACCENT.darkened(0.25))
