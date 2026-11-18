class_name ScreenBase
extends Control
## Shared chrome for overlay screens (Choose World Type, Options, a future
## pause menu, etc.): a dimmed backdrop behind a centered panel.
##
## Opened via `ScreenBase.open(instance)`: added to the tree root so it
## always renders on top and blocks input to whatever's behind. `close()`
## (or emitting `closed` yourself) frees it and lets the caller react.

signal closed

## Breathing room kept between a panel and the viewport's edges (on top of the
## panel's own padding) before its content starts scrolling -- see _fit_scroll().
const PANEL_SCREEN_MARGIN := 40.0

var body: VBoxContainer
var _dim: ColorRect
var _panel: PanelContainer
var _scroll: ScrollContainer


static func open(screen: Control) -> Control:
	Engine.get_main_loop().root.add_child(screen)
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Named method, not a lambda: OptionsStore is an autoload that outlives
	# this screen (see the autoload signal + lambda leak note in memory) --
	# harmless here either way since a freed screen's connection is dropped
	# automatically, but kept consistent with every other autoload-signal
	# listener in the project.
	OptionsStore.theme_changed.connect(_on_theme_changed)


## A screen built via ScreenBase.open() is normally short-lived enough to
## just pick up whatever theme is current the NEXT time it's opened -- but
## one left open while the player themes-switch FROM ITS OWN Opciones tab
## (Options, reached from the Main Menu) would otherwise show its Buttons/
## Labels restyle live (via UiKit.retheme_tree(), called by
## OptionsStore.set_theme()) while its own outer dim/panel background stayed
## on the old theme, same class of gap PauseMenu's _apply_theme_chrome()
## fixes for itself. Fixed here once, at the shared base, instead of every
## ScreenBase subclass needing its own copy.
func _on_theme_changed(_theme: String) -> void:
	if _dim != null:
		_dim.color = UiKit.BG
	if _panel != null:
		_panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(30.0))


## Builds a dimmed backdrop + a centered fixed-size panel with an optional
## title, and returns the body vbox so the caller can keep adding content.
func build_panel(panel_size: Vector2, title: String = "") -> VBoxContainer:
	_dim = ColorRect.new()
	_dim.color = UiKit.BG
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	_panel = PanelContainer.new()
	var panel := _panel
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_size.x / 2.0
	panel.offset_top = -panel_size.y / 2.0
	panel.offset_right = panel_size.x / 2.0
	panel.offset_bottom = panel_size.y / 2.0
	# A PanelContainer grows to its child's real minimum size, so `panel_size`
	# is only a floor: growing in BOTH directions keeps it centered on screen
	# whatever the content ends up measuring, instead of overflowing downward.
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(30.0))
	add_child(panel)

	# The body lives in a ScrollContainer so a tall panel (Opciones, mostly)
	# never overflows a small viewport -- which is what a bigger GUI scale
	# (a smaller logical viewport) makes of a 1080p window. _fit_scroll() caps
	# the scroll area's height to the viewport, so a panel that already fits
	# looks exactly as before.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	# Right padding keeps the scrollbar (drawn over the content's right edge)
	# off the sliders/buttons.
	var scroll_pad := MarginContainer.new()
	scroll_pad.add_theme_constant_override("margin_right", 18)
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(scroll_pad)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	scroll_pad.add_child(body)
	body.minimum_size_changed.connect(_fit_scroll)
	get_viewport().size_changed.connect(_fit_scroll)

	if not title.is_empty():
		body.add_child(UiKit.label(title, UiKit.TEXT_SIZE, UiKit.ACCENT))

	return body


## Sizes the scroll area to the body's full height, but never taller than
## what fits on screen (minus the panel's own padding and PANEL_SCREEN_MARGIN).
func _fit_scroll() -> void:
	if _scroll == null or body == null or not is_inside_tree():
		return
	var padding := 2.0 * (30.0 + PANEL_SCREEN_MARGIN)
	var room := get_viewport_rect().size.y - padding
	_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, maxf(room, 120.0))


func add_back_button(action: Callable = Callable()) -> Button:
	var b := UiKit.button("Volver", UiKit.TEXT_SIZE, true)
	b.pressed.connect(action if action.is_valid() else close)
	body.add_child(b)
	return b


func close() -> void:
	closed.emit()
	queue_free()
