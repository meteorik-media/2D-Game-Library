extends Node
## The selectable UI themes (OptionsStore.THEMES: cozy/arcade/pixel/retro/
## cute/velvet, "cozy" the default): apply_theme() actually changes UiKit's palette, set_theme()
## persists + restyles menus already open live (same real-time bar as
## language_test.gd's own toggle-with-menus-open check), and Options' Tema
## row round-trips through the real UI.
##   <godot> --headless res://tests/theme_test.tscn

var _failures := 0


func _ready() -> void:
	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)

	_test_apply_theme_distinct()
	_test_persistence()
	await _test_live_restyle_open_menus()
	await _test_options_ui_roundtrip()

	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_apply_theme_distinct() -> void:
	var panel_bgs := {}
	for id in OptionsStore.THEMES:
		UiKit.apply_theme(id)
		panel_bgs[id] = UiKit.PANEL_BG
	UiKit.apply_theme(OptionsStore.DEFAULT_THEME)
	var unique_panel_bgs := {}
	for c in panel_bgs.values():
		unique_panel_bgs[c] = true
	_check("every theme has a different panel color", unique_panel_bgs.size() == OptionsStore.THEMES.size())
	_check("cozy is the default (light parchment panel)", UiKit.PANEL_BG == UiKit.THEMES[&"cozy"]["panel_bg"])


func _test_persistence() -> void:
	OptionsStore.set_theme("pixel")
	_check("set_theme updates the live var + UiKit palette", OptionsStore.theme == "pixel" and UiKit.PANEL_BG == UiKit.THEMES[&"pixel"]["panel_bg"])

	var cfg := ConfigFile.new()
	_check("theme is persisted to options.cfg", cfg.load(OptionsStore.SAVE_PATH) == OK and cfg.get_value(OptionsStore.SECTION, "theme", "") == "pixel")

	OptionsStore.set_theme("nope-not-a-real-theme")
	_check("an unknown theme id is rejected, no crash, no change", OptionsStore.theme == "pixel")

	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)


## Mirrors language_test.gd's own shape: build chrome/options/main-menu once,
## then switch the setting with them already on screen and confirm they
## restyled in place instead of needing to be rebuilt.
func _test_live_restyle_open_menus() -> void:
	var chrome: Node = load("res://scenes/world_chrome/world_chrome.tscn").instantiate()
	add_child(chrome)
	var options: ScreenBase = load("res://scenes/screens/options_screen.tscn").instantiate()
	add_child(options)
	await get_tree().process_frame

	var menu: PauseMenu = chrome.get_node("PauseMenu")
	menu.open(&"opciones")
	await get_tree().process_frame

	var menu_button: Button = menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Reanudar").front()
	var before_fill: Color = (menu_button.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var options_panel_before: Color = (options.find_children("*", "PanelContainer", true, false).front().get_theme_stylebox("panel") as StyleBoxFlat).bg_color

	OptionsStore.set_theme("pixel")
	await get_tree().process_frame

	var after_fill: Color = (menu_button.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	_check("an already-open PauseMenu's own button restyles live on a theme change", after_fill != before_fill and after_fill == UiKit.THEMES[&"pixel"]["btn_fill"])
	var menu_panel_bg: Color = ((menu.get_node("Panel") as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	_check("PauseMenu's own Panel background restyles live too", menu_panel_bg == UiKit.THEMES[&"pixel"]["panel_bg"])

	var options_panel_after: Color = (options.find_children("*", "PanelContainer", true, false).front().get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	_check("a freshly-open (non-resident) OptionsScreen restyles live too", options_panel_after != options_panel_before and options_panel_after == UiKit.THEMES[&"pixel"]["panel_bg"])

	menu.close()
	options.close()
	chrome.queue_free()
	options.queue_free()
	await get_tree().process_frame
	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)


## Clicking a real "Pixel" button in Options' own Tema row calls
## OptionsStore.set_theme through the actual UI, not just directly.
func _test_options_ui_roundtrip() -> void:
	var options: ScreenBase = load("res://scenes/screens/options_screen.tscn").instantiate()
	add_child(options)
	await get_tree().process_frame

	var buttons := options.find_children("*", "Button", true, false)
	var theme_buttons := buttons.filter(func(b: Button) -> bool: return OptionsStore.THEME_LABELS.values().has(b.text))
	_check("Options shows one button per theme", theme_buttons.size() == OptionsStore.THEMES.size())
	var currently_pressed := theme_buttons.filter(func(b: Button) -> bool: return b.button_pressed)
	_check("the current theme's button starts pressed", currently_pressed.size() == 1 and currently_pressed[0].text == OptionsStore.THEME_LABELS[OptionsStore.DEFAULT_THEME])

	var arcade_button: Button = theme_buttons.filter(func(b: Button) -> bool: return b.text == "Arcade").front()
	arcade_button.pressed.emit()
	await get_tree().process_frame
	_check("pressing the Arcade button actually switches the theme", OptionsStore.theme == "arcade")

	options.close()
	await get_tree().process_frame
	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)
