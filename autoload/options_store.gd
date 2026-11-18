extends Node

## Central store for persisted audio/video/language options. Applies changes
## live (AudioServer/DisplayServer/TranslationServer) immediately, and
## persists them to disk on every change. Applies the saved (or default)
## settings once at boot in _ready(), so they take effect even if the
## Options screen is never opened this session.

## Emitted after `language` changes and is persisted -- static-chrome screens
## that are built once and stay resident (PauseMenu, KeybindsPanel) listen to
## this to re-translate their already-built labels; screens that are freshly
## instantiated on every open (ScreenBase.open()) don't need to, since they
## just read the current language next time they're built.
signal language_changed(language: String)
## Emitted after `theme` changes and is persisted -- same "static-chrome
## screens react live, fresh ones just pick it up next build" split as
## language_changed above. See UiKit.apply_theme()/THEMES for what a theme
## actually is, and PauseMenu._on_theme_changed() for the one resident
## screen that has to react.
signal theme_changed(theme: String)
signal saved

const SAVE_PATH := "user://options.cfg"
const SECTION := "options"
const MASTER_BUS := "Master"

const DEFAULT_VOLUME := 1.0
const DEFAULT_FULLSCREEN := false
## ThemeFx's per-theme texture/gradient finish -- on by default, toggleable.
const DEFAULT_TEXTURES := true

## "es" is the project's source/default language -- see scenes/screens/loc.gd.
const DEFAULT_LANGUAGE := "es"
const LANGUAGES := ["es", "en"]
const LANGUAGE_LABELS := {"es": "ES", "en": "EN"}

## "cozy" is the project default, chosen after seeing style mockups --
## the rest stay selectable in Options as named looks, not a ranked
## "better/worse" list. Labels are proper style names, not run through
## Loc.t(), same convention as LANGUAGE_LABELS' "ES"/"EN".
const DEFAULT_THEME := "cozy"
const THEMES := ["cozy", "arcade", "pixel", "retro", "cute", "velvet", "parchment", "web_light", "web_dark"]
const THEME_LABELS := {"cozy": "Cozy", "arcade": "Arcade", "pixel": "Pixel", "retro": "Retro", "cute": "Cute", "velvet": "Velvet", "parchment": "Parchment", "web_light": "Web Light", "web_dark": "Web Dark"}

## GUI scale: Window.content_scale_factor, picked from these fixed steps (shown
## as 75%/100%/...). It scales every Control/CanvasLayer, and ALSO the world
## through the viewport, so the cameras get compensated below -- the world's
## own size is the separate world_zoom option.
const DEFAULT_UI_SCALE := 1.0
const UI_SCALES := [0.75, 1.0, 1.25, 1.5]
## World camera zoom, the same value the "-"/"+" buttons (zoom_controls.gd)
## move. 1.6 is what both player scenes' Camera2D used to hardcode, so the
## default looks exactly like before.
const DEFAULT_WORLD_ZOOM := 1.6
const WORLD_ZOOM_MIN := 0.4
const WORLD_ZOOM_MAX := 2.0

var master_volume := DEFAULT_VOLUME
var music_volume := DEFAULT_VOLUME
var sfx_volume := DEFAULT_VOLUME
var fullscreen := DEFAULT_FULLSCREEN
var textures := DEFAULT_TEXTURES
var language := DEFAULT_LANGUAGE
var theme := DEFAULT_THEME
var ui_scale := DEFAULT_UI_SCALE
var world_zoom := DEFAULT_WORLD_ZOOM


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_apply()
	ThemeFx.install(self)
	# A camera that enters the tree later (the player spawning with a world)
	# starts at its scene's hardcoded zoom, so it gets the saved one here.
	get_tree().node_added.connect(_on_node_added)


func set_master_volume(value: float) -> void:
	master_volume = value
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MASTER_BUS), linear_to_db(value))
	_save()


## Audio.apply_volumes() re-reads both of these off `self` and pushes them onto
## the Music/SFX buses -- see that autoload's own doc comment for why it isn't
## done inline here (boot-time ordering: Audio's own _ready() already applies
## whatever _load() found below before either setter could ever run).
func set_music_volume(value: float) -> void:
	music_volume = value
	Audio.apply_volumes()
	_save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = value
	Audio.apply_volumes()
	_save()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)
	_save()


## Turns ThemeFx's texture/gradient finish on/off and repaints every panel/
## button already showing it, live.
func set_textures(enabled: bool) -> void:
	textures = enabled
	_save()
	ThemeFx.redraw_all()


## Drives two things at once: Godot's own TranslationServer locale (so
## Dialogic dialogue picks it up for free once timelines have real
## translation catalogs -- see Dialogic's built-in Translation module) and
## Loc.t()'s lookup target for the hand-rolled menu/screen chrome strings,
## which aren't real Godot translation keys.
func set_language(value: String) -> void:
	if value == language or not LANGUAGES.has(value):
		return
	language = value
	TranslationServer.set_locale(value)
	_save()
	language_changed.emit(value)
	# Screens already open (Options over the Main Menu, etc.) re-translate in
	# place instead of waiting to be rebuilt.
	Loc.retranslate_tree(get_tree().root)


## Repoints UiKit's palette (see UiKit.apply_theme()) and persists the
## choice. A freshly-opened screen would pick up the new colors/shapes next
## time it's built anyway, but -- same reasoning as set_language()'s own
## Loc.retranslate_tree() call -- anything already open (PauseMenu chief
## among them, since that's exactly where this setting lives) restyles in
## place instead of waiting to be reopened.
func set_theme(value: String) -> void:
	if value == theme or not THEMES.has(value):
		return
	theme = value
	UiKit.apply_theme(value)
	_save()
	theme_changed.emit(value)
	UiKit.retheme_tree(get_tree().root)


## Picks one of UI_SCALES (anything else is ignored) and applies it live.
func set_ui_scale(value: float) -> void:
	var matched := UI_SCALES.filter(func(s: float) -> bool: return is_equal_approx(s, value))
	if matched.is_empty() or is_equal_approx(value, ui_scale):
		return
	ui_scale = matched[0]
	_apply_view()
	_save()


## The world's own scale, independent of the GUI's: clamped to the camera zoom
## range, applied live, and what the "-"/"+" buttons drive too.
func set_world_zoom(value: float) -> void:
	value = clampf(snappedf(value, 0.01), WORLD_ZOOM_MIN, WORLD_ZOOM_MAX)
	if is_equal_approx(value, world_zoom):
		return
	world_zoom = value
	_apply_view()
	_save()


## What a world camera's zoom must be so the world shows at `world_zoom`
## regardless of the GUI scale: content_scale_factor multiplies everything the
## viewport draws, so the camera divides it back out.
func camera_zoom() -> Vector2:
	return Vector2.ONE * (world_zoom / ui_scale)


func _apply_view() -> void:
	get_tree().root.content_scale_factor = ui_scale
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.zoom = camera_zoom()


func _on_node_added(node: Node) -> void:
	if node is Camera2D:
		(node as Camera2D).zoom = camera_zoom()


func _apply() -> void:
	_apply_view()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MASTER_BUS), linear_to_db(master_volume))
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	TranslationServer.set_locale(language)
	UiKit.apply_theme(theme)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "master_volume", master_volume)
	cfg.set_value(SECTION, "music_volume", music_volume)
	cfg.set_value(SECTION, "sfx_volume", sfx_volume)
	cfg.set_value(SECTION, "fullscreen", fullscreen)
	cfg.set_value(SECTION, "textures", textures)
	cfg.set_value(SECTION, "language", language)
	cfg.set_value(SECTION, "theme", theme)
	cfg.set_value(SECTION, "ui_scale", ui_scale)
	cfg.set_value(SECTION, "world_zoom", world_zoom)
	cfg.save(SAVE_PATH)
	saved.emit()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	master_volume = cfg.get_value(SECTION, "master_volume", DEFAULT_VOLUME)
	music_volume = cfg.get_value(SECTION, "music_volume", DEFAULT_VOLUME)
	sfx_volume = cfg.get_value(SECTION, "sfx_volume", DEFAULT_VOLUME)
	fullscreen = cfg.get_value(SECTION, "fullscreen", DEFAULT_FULLSCREEN)
	textures = cfg.get_value(SECTION, "textures", DEFAULT_TEXTURES)
	language = cfg.get_value(SECTION, "language", DEFAULT_LANGUAGE)
	theme = cfg.get_value(SECTION, "theme", DEFAULT_THEME)
	var saved_scale: float = cfg.get_value(SECTION, "ui_scale", DEFAULT_UI_SCALE)
	ui_scale = saved_scale if UI_SCALES.any(func(s: float) -> bool: return is_equal_approx(s, saved_scale)) else DEFAULT_UI_SCALE
	world_zoom = clampf(cfg.get_value(SECTION, "world_zoom", DEFAULT_WORLD_ZOOM), WORLD_ZOOM_MIN, WORLD_ZOOM_MAX)
