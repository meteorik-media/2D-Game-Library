extends CanvasLayer
## Always-visible gold counter, top-right under the health bar (the clock is top-left). Built in code:
## a panel with a flat placeholder coin and the amount -- swap the coin for real
## art when there is some.

const COIN_SIZE := 24.0
const COIN_COLOR := Color(1.0, 0.82, 0.25)
const COIN_RIM_COLOR := Color(0.72, 0.5, 0.1)
const GAP_UNDER_HEALTH := 8.0

var _panel: PanelContainer
var label: Label


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -136.0
	_panel.offset_right = -16.0
	# Under the health bar -- reads HealthHud's own layout constants instead
	# of a separately-guessed number, so a future change to that panel's
	# height can't silently reopen the overlap this once caused.
	_panel.offset_top = HealthHud.TOP_MARGIN + HealthHud.PANEL_HEIGHT + GAP_UNDER_HEALTH
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)

	var coin := Control.new()
	coin.custom_minimum_size = Vector2(COIN_SIZE, COIN_SIZE)
	# SHRINK_CENTER: the row's height is set by the label (taller than the
	# 24px coin at UiKit.TEXT_SIZE) -- without this the HBoxContainer default
	# stretches coin's rect to match, but _draw_coin() draws a fixed 24x24
	# circle at that box's OLD top-left-relative center, so the stretched
	# coin ends up pinned near the top instead of level with the label.
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.draw.connect(_draw_coin.bind(coin))
	row.add_child(coin)

	# Plain Label, not UiKit.label(): that helper routes text through
	# Loc.bind() for retranslation, which would fight _refresh()'s own
	# constant text updates (a language switch would snap the count back to
	# whatever string was first bound). Tagged the same way UiKit.label()
	# tags a TEXT-colored label so retheme_tree()'s generic Label sweep still
	# recolors it live -- only the panel bg/border below needs its own
	# explicit theme_changed hookup (Panel chrome isn't part of that sweep).
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", UiKit.TEXT_SIZE)
	label.add_theme_color_override("font_color", UiKit.TEXT)
	label.set_meta("uikit_role_color", "text")
	row.add_child(label)

	Gold.changed.connect(_refresh)
	_refresh(Gold.value)

	_apply_theme_chrome()
	OptionsStore.theme_changed.connect(_on_theme_changed)


func _apply_theme_chrome() -> void:
	_panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(10.0))


func _on_theme_changed(_theme: String) -> void:
	_apply_theme_chrome()


func _refresh(new_value: int) -> void:
	label.text = "%05d" % new_value


func _draw_coin(coin: Control) -> void:
	var center := Vector2(COIN_SIZE, COIN_SIZE) / 2.0
	coin.draw_circle(center, COIN_SIZE / 2.0, COIN_RIM_COLOR)
	coin.draw_circle(center, COIN_SIZE / 2.0 - 3.0, COIN_COLOR)
