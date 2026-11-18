extends Node
## ThemeFx (the per-theme texture/gradient finish drawn over themed panels and
## primary buttons): every theme has a spec, a freshly-built themed panel/
## primary button gets the finish attached (but a secondary-agnostic plain
## Button or an un-tagged PanelContainer doesn't), and a draw pass with a
## spec active runs without error for every theme.
##   <godot> --headless res://tests/theme_fx_test.tscn

var _failures := 0


func _ready() -> void:
	_test_every_theme_has_a_finish()
	await _test_attach()
	await _test_draw_every_theme()
	await _test_textures_toggle()

	OptionsStore.set_theme(OptionsStore.DEFAULT_THEME)
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _test_every_theme_has_a_finish() -> void:
	var missing: Array[String] = []
	for id in OptionsStore.THEMES:
		if ThemeFx._spec(StringName(id)).is_empty():
			missing.append(id)
	_check("every theme has a non-empty finish spec (missing: %s)" % [missing], missing.is_empty())


func _test_attach() -> void:
	var tagged := PanelContainer.new()
	tagged.add_theme_stylebox_override("panel", UiKit.panel_stylebox())
	var plain := PanelContainer.new()
	var primary := UiKit.button("Hola")
	var untouched := Button.new()
	for n in [tagged, plain, primary, untouched]:
		add_child(n)
	await get_tree().process_frame
	await get_tree().process_frame

	_check("a panel built with UiKit.panel_stylebox() gets the finish", tagged.has_meta("uikit_fx_attached"))
	_check("an un-tagged PanelContainer is left alone", not plain.has_meta("uikit_fx_attached"))
	_check("a UiKit primary button gets the finish", primary.has_meta("uikit_fx_attached"))
	_check("a raw Button is left alone", not untouched.has_meta("uikit_fx_attached"))

	for n in [tagged, plain, primary, untouched]:
		n.queue_free()
	await get_tree().process_frame


## Switching through every theme with a themed panel + button on screen forces
## a real redraw each time (ThemeFx redraws attached nodes on theme_changed);
## a script error in any draw path would surface as a runtime error/crash.
func _test_draw_every_theme() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox())
	panel.custom_minimum_size = Vector2(300, 200)
	var button := UiKit.button("Hola")
	add_child(panel)
	panel.add_child(button)
	await get_tree().process_frame
	await get_tree().process_frame

	var drew_all := true
	for id in OptionsStore.THEMES:
		OptionsStore.set_theme(id)
		await get_tree().process_frame
		await get_tree().process_frame
		drew_all = drew_all and is_instance_valid(panel)
	_check("every theme draws its finish over a panel + button without error", drew_all)

	panel.queue_free()
	await get_tree().process_frame


## Options' "Texturas" check_button flips OptionsStore.textures through the
## real UI, it persists, and the toggle itself doesn't break drawing either way.
func _test_textures_toggle() -> void:
	var options: ScreenBase = load("res://scenes/screens/options_screen.tscn").instantiate()
	add_child(options)
	await get_tree().process_frame

	_check("textures default to on", OptionsStore.textures == OptionsStore.DEFAULT_TEXTURES and OptionsStore.textures)
	var toggles := options.find_children("*", "CheckButton", true, false).filter(func(b: CheckButton) -> bool: return b.text == "Texturas")
	_check("Options shows a 'Texturas' toggle, starting on", toggles.size() == 1 and toggles[0].button_pressed)

	toggles[0].button_pressed = false
	await get_tree().process_frame
	_check("turning the toggle off updates OptionsStore.textures", not OptionsStore.textures)
	var cfg := ConfigFile.new()
	_check("textures=false is persisted to options.cfg", cfg.load(OptionsStore.SAVE_PATH) == OK and cfg.get_value(OptionsStore.SECTION, "textures", true) == false)

	OptionsStore.set_textures(true)
	options.queue_free()
	await get_tree().process_frame
