class_name OptionsScreen
extends ScreenBase
## Audio/video options. Reads/writes through the OptionsStore autoload,
## which applies changes live and persists them to user://options.cfg.

func _ready() -> void:
	super._ready()
	# Only the width matters here: build_panel() grows the panel to the
	# content's real height and keeps it centered (Tema's buttons wrap to
	# several rows at this width, see build_controls()'s HFlowContainer).
	build_panel(Vector2(560, 0), "OPCIONES")
	build_controls(body)
	add_back_button()


## Builds just the volume/fullscreen controls, with no ScreenBase backdrop/
## panel chrome, so PauseMenu's Opciones tab can reuse them directly without
## instancing a whole OptionsScreen node.
static func build_controls(parent: Control) -> void:
	parent.add_child(UiKit.label("Volumen"))
	var volume_slider := HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	volume_slider.value = OptionsStore.master_volume
	volume_slider.value_changed.connect(OptionsStore.set_master_volume)
	parent.add_child(volume_slider)

	parent.add_child(UiKit.label("Música"))
	var music_slider := HSlider.new()
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.01
	music_slider.value = OptionsStore.music_volume
	music_slider.value_changed.connect(OptionsStore.set_music_volume)
	parent.add_child(music_slider)

	parent.add_child(UiKit.label("Efectos"))
	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.01
	sfx_slider.value = OptionsStore.sfx_volume
	sfx_slider.value_changed.connect(OptionsStore.set_sfx_volume)
	parent.add_child(sfx_slider)

	parent.add_child(UiKit.spacer(8))

	var fullscreen_toggle := UiKit.check_button("Pantalla completa")
	fullscreen_toggle.button_pressed = OptionsStore.fullscreen
	fullscreen_toggle.toggled.connect(OptionsStore.set_fullscreen)
	parent.add_child(fullscreen_toggle)

	parent.add_child(UiKit.spacer(8))
	parent.add_child(UiKit.label("Escala de interfaz"))
	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 10)
	parent.add_child(scale_row)
	# Same radio-pair idea as the language row below. "100%" etc. are numbers,
	# not translatable copy (same reasoning as LANGUAGE_LABELS).
	var scale_group := ButtonGroup.new()
	for step: float in OptionsStore.UI_SCALES:
		var scale_button := Button.new()
		scale_button.text = "%d%%" % roundi(step * 100.0)
		scale_button.custom_minimum_size = Vector2(70, 0)
		scale_button.toggle_mode = true
		scale_button.button_group = scale_group
		scale_button.button_pressed = is_equal_approx(step, OptionsStore.ui_scale)
		scale_button.pressed.connect(OptionsStore.set_ui_scale.bind(step))
		UiKit.style_button(scale_button)
		scale_row.add_child(scale_button)

	parent.add_child(UiKit.spacer(8))
	# The world's own scale, separate from the GUI's: the same value the
	# bottom-right "-"/"+" buttons move. Shown as a percent of the default.
	var zoom_header := HBoxContainer.new()
	var zoom_value := UiKit.label("")
	zoom_value.size_flags_horizontal = Control.SIZE_SHRINK_END
	var zoom_title := UiKit.label("Zoom del mundo")
	zoom_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_header.add_child(zoom_title)
	zoom_header.add_child(zoom_value)
	parent.add_child(zoom_header)
	var zoom_slider := HSlider.new()
	zoom_slider.min_value = OptionsStore.WORLD_ZOOM_MIN
	zoom_slider.max_value = OptionsStore.WORLD_ZOOM_MAX
	zoom_slider.step = 0.2
	zoom_slider.value = OptionsStore.world_zoom
	zoom_value.text = _zoom_percent(zoom_slider.value)
	zoom_slider.value_changed.connect(func(v: float) -> void:
		zoom_value.text = _zoom_percent(v)
		OptionsStore.set_world_zoom(v))
	parent.add_child(zoom_slider)

	parent.add_child(UiKit.spacer(8))
	parent.add_child(UiKit.label("Idioma"))
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	parent.add_child(lang_row)
	# ButtonGroup makes the two act as a radio pair (picking EN visually
	# un-presses ES and vice versa) -- LANGUAGE_LABELS ("ES"/"EN") are
	# deliberately NOT run through Loc.t(): they're language codes, not
	# translatable copy.
	var lang_group := ButtonGroup.new()
	for lang in OptionsStore.LANGUAGES:
		var lang_button := Button.new()
		lang_button.text = String(OptionsStore.LANGUAGE_LABELS[lang])
		lang_button.custom_minimum_size = Vector2(60, 0)
		lang_button.toggle_mode = true
		lang_button.button_group = lang_group
		lang_button.button_pressed = (lang == OptionsStore.language)
		lang_button.pressed.connect(OptionsStore.set_language.bind(lang))
		UiKit.style_button(lang_button)
		lang_row.add_child(lang_button)

	parent.add_child(UiKit.spacer(8))
	parent.add_child(UiKit.label("Tema"))
	# HFlowContainer, not HBoxContainer: this same row is shared by the
	# standalone Options screen (a narrow fixed-width panel, see _ready()'s
	# build_panel(Vector2(480, ...))) AND PauseMenu's wider Opciones tab (its
	# Panel is grown to fit Inventario's own content, comfortably wider than
	# 6 theme buttons need). A flow container wraps only as many buttons as
	# don't fit the width it's actually given, so the standalone screen gets
	# a second row (extending a little vertically) while PauseMenu's version
	# stays one row -- with zero branching on which context this is.
	var theme_row := HFlowContainer.new()
	theme_row.add_theme_constant_override("h_separation", 10)
	theme_row.add_theme_constant_override("v_separation", 10)
	parent.add_child(theme_row)
	# Same radio-pair idea as the language row above -- THEME_LABELS
	# ("Cozy"/"Arcade"/"Pixel"/...) are style names, not translatable copy,
	# same reasoning as LANGUAGE_LABELS' "ES"/"EN".
	var theme_group := ButtonGroup.new()
	for theme_id in OptionsStore.THEMES:
		var theme_button := Button.new()
		theme_button.text = String(OptionsStore.THEME_LABELS[theme_id])
		theme_button.custom_minimum_size = Vector2(90, 0)
		theme_button.toggle_mode = true
		theme_button.button_group = theme_group
		theme_button.button_pressed = (theme_id == OptionsStore.theme)
		theme_button.pressed.connect(OptionsStore.set_theme.bind(theme_id))
		UiKit.style_button(theme_button)
		theme_row.add_child(theme_button)

	var textures_toggle := UiKit.check_button("Texturas")
	textures_toggle.button_pressed = OptionsStore.textures
	textures_toggle.toggled.connect(OptionsStore.set_textures)
	parent.add_child(textures_toggle)


## The world zoom as a percent of its default (1.6 -> "100%").
static func _zoom_percent(zoom: float) -> String:
	return "%d%%" % roundi(zoom / OptionsStore.DEFAULT_WORLD_ZOOM * 100.0)
