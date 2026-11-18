extends CanvasLayer
## Always-visible day/time readout, top-left corner. The hour/day/speed
## controls only show up while the Devtools tab's "Mostrar controles del reloj" flag is on.

const WEEKDAYS: Array[String] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

## GameClock only tracks an ever-increasing day counter, no calendar -- a
## 28-day "month" (cycling through these 12 placeholder names forever) is
## just enough date-like structure to stop "Day 37" from reading as a raw
## counter, without adding real calendar logic anywhere else.
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const DAYS_PER_MONTH := 28

## Which of the 4 placeholder period colors PERIOD_DOT_COLORS below to show.
## GameClock itself only models day/night (is_night, night_start_hour) --
## dawn/day/afternoon are purely cosmetic sub-splits of its "day" half, not a
## real gameplay concept yet, so the thresholds live here rather than on
## GameClock.
enum { PERIOD_DAWN, PERIOD_DAY, PERIOD_AFTERNOON, PERIOD_NIGHT }
const DAWN_END_HOUR := 9.0
const AFTERNOON_START_HOUR := 17.0
const PERIOD_DOT_COLORS := [
	Color(1.0, 0.72, 0.45),  # dawn -- soft orange
	Color(1.0, 0.92, 0.4),  # day -- bright yellow
	Color(1.0, 0.55, 0.25),  # afternoon -- deep orange
	Color(0.32, 0.36, 0.7),  # night -- indigo
]

@onready var panel: PanelContainer = $Layout/Panel
@onready var hour_controls: HBoxContainer = $Layout/HourControls
@onready var hour_minus_button: Button = $Layout/HourControls/HourMinusButton
@onready var hour_plus_button: Button = $Layout/HourControls/HourPlusButton
@onready var day_controls: HBoxContainer = $Layout/DayControls
@onready var day_minus_button: Button = $Layout/DayControls/DayMinusButton
@onready var day_plus_button: Button = $Layout/DayControls/DayPlusButton
@onready var speed_button: Button = $Layout/SpeedButton

var _devtools_controls: Array
var _date_label: Label
var _time_label: Label
var _period_dot: Control


func _ready() -> void:
	# SHRINK, not the VBoxContainer default of stretching to Layout's full
	# fixed width (204px, sized for the old two-line "Day 1 (Mon)" text) --
	# without this, Panel kept that width regardless of how much shorter
	# "Mon 1 Jan"/"11:00 am" actually are, leaving dead space to its right.
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var text_box := VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 2)
	row.add_child(text_box)

	_date_label = _build_readout_label()
	text_box.add_child(_date_label)

	_time_label = _build_readout_label()
	text_box.add_child(_time_label)

	# A fixed slot on the right of the whole 2-line block (not inline right
	# after the time text, which used to shift the dot sideways every time
	# "11:00 am" vs "9:00 pm" changed the text's own width) -- sized to
	# whatever the date+time block actually measures, so it visually spans
	# both rows instead of a guessed constant that drifts if TEXT_SIZE ever
	# changes again (see health_hud.gd/gold_hud.gd's own such drift).
	_period_dot = Control.new()
	_period_dot.draw.connect(_draw_period_dot.bind(_period_dot))
	row.add_child(_period_dot)

	GameClock.hour_changed.connect(_refresh)
	GameClock.day_started.connect(_refresh)
	_refresh()
	var dot_size := text_box.get_combined_minimum_size().y
	_period_dot.custom_minimum_size = Vector2(dot_size, dot_size)

	_apply_theme_chrome()
	OptionsStore.theme_changed.connect(_on_theme_changed)

	# These 5 buttons were plain, un-themed Button.new()-equivalents (authored
	# directly in world_chrome.tscn) until now -- they only ever picked up a
	# theme's look BY ACCIDENT, the moment OptionsStore.set_theme() first ran
	# UiKit.retheme_tree() over the whole live tree (any Button anywhere gets
	# swept in, tagged or not -- see UiKit.restyle_any()'s untagged-defaults-
	# to-"button" fallback), which is also why toggling "Mostrar controles del
	# reloj" showed them un-styled and small right up until the first real
	# theme switch, then suddenly full-size and overlapping their old
	# fixed-pixel row spacing (fixed by wrapping them in a flowing
	# VBoxContainer -- see world_chrome.tscn's ClockUI/Layout -- instead of
	# guessing new fixed offsets that would just as easily drift again).
	# Styling them explicitly here makes that look present from the very
	# first frame instead of only after a live theme switch.
	for b in [hour_minus_button, hour_plus_button, day_minus_button, day_plus_button, speed_button]:
		UiKit.style_button(b)

	_devtools_controls = [hour_controls, day_controls, speed_button]
	for c in _devtools_controls:
		c.visible = DevTools.get_flag(&"show_clock_controls")
	DevTools.changed.connect(_on_devtools_changed)

	hour_minus_button.pressed.connect(func(): GameClock.add_hours(-1.0))
	hour_plus_button.pressed.connect(func(): GameClock.add_hours(1.0))
	day_minus_button.pressed.connect(func(): GameClock.add_days(-1))
	day_plus_button.pressed.connect(func(): GameClock.add_days(1))

	speed_button.pressed.connect(func(): GameClock.cycle_speed())
	GameClock.speed_changed.connect(_on_speed_changed)
	_on_speed_changed(GameClock.speed_multiplier)


## Plain Label, not UiKit.label(): that helper routes text through Loc.bind(),
## which stashes whatever source string it's built with (here, "") and
## reapplies THAT on every language switch (see Loc.retranslate_tree()) --
## clobbering _refresh()'s own live date/time text back to blank. Same fix as
## GoldUI's gold counter label. Tagged the same way UiKit.label() tags a
## TEXT-colored label so retheme_tree()'s generic sweep still recolors it.
func _build_readout_label() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", UiKit.TEXT_SIZE)
	l.add_theme_color_override("font_color", UiKit.TEXT)
	l.set_meta("uikit_role_color", "text")
	return l


func _apply_theme_chrome() -> void:
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(10.0))


func _on_theme_changed(_theme: String) -> void:
	_apply_theme_chrome()


func _on_devtools_changed(flag: StringName, value: bool) -> void:
	if flag != &"show_clock_controls":
		return
	for c in _devtools_controls:
		c.visible = value


func _refresh(_a = null) -> void:
	var weekday := WEEKDAYS[(GameClock.current_day - 1) % 7]
	var day0 := GameClock.current_day - 1
	var month := MONTHS[(day0 / DAYS_PER_MONTH) % MONTHS.size()]
	var day_of_month := (day0 % DAYS_PER_MONTH) + 1
	_date_label.text = "%s %d %s" % [weekday, day_of_month, month]

	var hour := GameClock.get_clock_hour()
	var h24 := int(hour)
	var m := int(fmod(hour, 1.0) * 60.0)
	var h12 := h24 % 12
	if h12 == 0:
		h12 = 12
	_time_label.text = "%d:%02d %s" % [h12, m, "pm" if h24 >= 12 else "am"]

	_period_dot.queue_redraw()


## Purely cosmetic dawn/day/afternoon/night split of GameClock's "day" half
## (is_night already covers night on its own) -- see the const block up top.
func _period_index(hour: float) -> int:
	if GameClock.is_night:
		return PERIOD_NIGHT
	elif hour < DAWN_END_HOUR:
		return PERIOD_DAWN
	elif hour < AFTERNOON_START_HOUR:
		return PERIOD_DAY
	else:
		return PERIOD_AFTERNOON


func _draw_period_dot(dot: Control) -> void:
	var color: Color = PERIOD_DOT_COLORS[_period_index(GameClock.get_clock_hour())]
	dot.draw_circle(dot.size / 2.0, dot.size.x / 2.0, color)


func _on_speed_changed(multiplier: float) -> void:
	if multiplier == int(multiplier):
		speed_button.text = "%dx" % int(multiplier)
	else:
		speed_button.text = "%sx" % str(multiplier)
