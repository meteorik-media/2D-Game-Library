extends Node
## Every UiKit theme keeps its text readable on the surface it is drawn over: WCAG contrast
## ratio of each text/background pair the theme defines (a translucent fill is composited
## over the panel first). Body text needs 4.5:1; the accent (titles, highlights) and locked
## (deliberately dim) text need 3:1. Prints the whole table so a near-miss is visible.
##   <godot> --headless res://tests/contrast_test.tscn

const BODY_MIN := 4.5
const SOFT_MIN := 3.0

var _failures := 0


func _ready() -> void:
	for id: StringName in UiKit.THEMES:
		var t: Dictionary = UiKit.THEMES[id]
		var panel: Color = t["panel_bg"]
		_pair(id, "text / panel", t["text"], panel, BODY_MIN)
		_pair(id, "accent / panel", t["accent"], panel, SOFT_MIN)
		_pair(id, "locked / panel", t["locked"], panel, SOFT_MIN)
		for state in ["btn_fill", "btn_fill_hover", "btn_fill_pressed"]:
			_pair(id, "btn_text / " + state, t["btn_text"], _over(t[state], panel), BODY_MIN)
		for state in ["btn2_fill", "btn2_fill_hover", "btn2_fill_pressed"]:
			_pair(id, "btn2_text / " + state, t["btn2_text"], _over(t[state], panel), BODY_MIN)
		_pair(id, "tab_active", t["tab_active_text"], _over(t["tab_active_bg"], panel), SOFT_MIN)
		_pair(id, "tab_inactive", t["tab_inactive_text"], _over(t["tab_inactive_bg"], panel), SOFT_MIN)
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## The shop's price tag (once plain-engine-colored: light on the light cozy panel) follows the
## theme's text color, so it stays readable in every theme.
func _test_shop_row() -> void:
	var item := ItemDb.get_item(&"baby_chicken")
	for id: StringName in UiKit.THEMES:
		UiKit.apply_theme(id)
		var row := ShopStockRow.new(item, 25, "Comprar", -1, true)
		add_child(row)
		var price: Label = null
		for label in row.find_children("*", "Label", true, false):
			if (label as Label).text == "25":
				price = label
		var ok := price != null and price.has_theme_color_override("font_color") and contrast(price.get_theme_color("font_color"), UiKit.PANEL_BG) >= BODY_MIN
		print("%s  %-10s shop price tag readable" % ["PASS" if ok else "FAIL", id])
		if not ok:
			_failures += 1
		row.queue_free()
	UiKit.apply_theme(OptionsStore.DEFAULT_THEME)


func _pair(id: StringName, label: String, fg: Color, bg: Color, minimum: float) -> void:
	var ratio := contrast(fg, bg)
	var ok := ratio >= minimum
	print("%s  %-10s %-26s %.2f (min %.1f)" % ["PASS" if ok else "FAIL", id, label, ratio, minimum])
	if not ok:
		_failures += 1


static func _over(top: Color, base: Color) -> Color:
	return base.lerp(Color(top, 1.0), top.a)


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


static func contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
