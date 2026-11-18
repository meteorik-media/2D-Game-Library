extends Control
## Builds the rebind row list at runtime from Keybinds.REBINDABLE_BINDINGS —
## add a new rebindable (action, kind) pair there and it shows up here
## automatically. Buttons turn red when two bindings of the same kind share
## the same key/mouse button.

## Spanish source strings (the project default -- see scenes/screens/loc.gd),
## routed through Loc.t() at display time.
const BINDING_LABELS := {
	"toggle_pause:key": "Abrir Pausa",
	"toggle_stats:key": "Abrir Inventario",
	"move_left:key": "Mover Izquierda",
	"move_right:key": "Mover Derecha",
	"move_up:key": "Mover Arriba",
	"move_down:key": "Mover Abajo",
	"sprint:key": "Correr",
	"hotbar_1:key": "Barra rápida 1",
	"hotbar_2:key": "Barra rápida 2",
	"hotbar_3:key": "Barra rápida 3",
	"hotbar_4:key": "Barra rápida 4",
	"hotbar_5:key": "Barra rápida 5",
	"hotbar_6:key": "Barra rápida 6",
	"hotbar_7:key": "Barra rápida 7",
	"hotbar_8:key": "Barra rápida 8",
	"hotbar_9:key": "Barra rápida 9",
	"hotbar_10:key": "Barra rápida 10",
	"hotbar_11:key": "Barra rápida 11",
	"hotbar_12:key": "Barra rápida 12",
	"attack:mouse": "Atacar",
	"interact:mouse": "Interactuar",
	"gift:key": "Regalar",
	"drop_item:key": "Soltar item",
	"dialogic_default_action:key": "Avanzar Diálogo",
	"toggle_devtools:key": "Abrir Devtools",
}

const CONFLICT_COLOR := Color(1, 0.35, 0.35)

## Where Keybinds.REBINDABLE_BINDINGS splits into the left/right columns --
## keep in sync with the grouping intent documented on that list (menus +
## movement on the left, actions + devtools on the right).
const COLUMN_SPLIT := 13

## Shared width for every binding button, sized to fit "L-Click"/"R-Click"
## (the longest binding labels) without much slack -- every other binding
## ("A", "Escape", "Enter", ...) just centers inside the same box, so the
## column of buttons reads as one uniform strip instead of each button
## shrink-wrapping its own text.
const BUTTON_WIDTH := 108

@onready var column_left: GridContainer = $Layout/ScrollContainer/Columns/ColumnLeft
@onready var column_right: GridContainer = $Layout/ScrollContainer/Columns/ColumnRight
@onready var footer: HBoxContainer = $Layout/Footer

var _buttons := {}
var _binding_labels := {}  # key ("action:kind") -> Label, for refresh_labels()
var _save_button: Button
var _reset_button: Button
var _status_label: Label
var _last_status := ""  # source string of whatever _status_label is showing, "" if empty


func _ready() -> void:
	# This PanelContainer has no stylebox of its own (every sibling tab in
	# PauseMenu -- Pausa/Inventario/Social/Opciones -- is a plain Control/
	# VBoxContainer with no background either, letting Panel's own themed
	# cream/dark bg show through uniformly) -- left at the engine's own
	# default PanelContainer stylebox, it drew as a flat gray box that never
	# matched any theme, most jarring against Cozy's cream.
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	# The devtools key only exists in the Dev edition (see PauseMenu).
	var bindings := Keybinds.REBINDABLE_BINDINGS.filter(
			func(b: Array) -> bool: return b[0] != &"toggle_devtools" or Build.is_dev())
	for i in bindings.size():
		var binding: Array = bindings[i]
		_add_row(binding[0], binding[1], column_left if i < COLUMN_SPLIT else column_right)
	_add_footer()

	Keybinds.rebound.connect(_on_rebound)
	Keybinds.saved.connect(_on_saved)
	Keybinds.reset_done.connect(_on_reset_done)
	OptionsStore.language_changed.connect(_on_language_changed)

	_refresh_conflicts()


func _add_row(action: StringName, kind: String, column: GridContainer) -> void:
	var key := "%s:%s" % [action, kind]

	var label := UiKit.label(BINDING_LABELS.get(key, key))
	column.add_child(label)
	_binding_labels[key] = label

	# Built by hand rather than UiKit.button() -- that helper hardcodes a
	# 220px custom_minimum_size, which would blow out BUTTON_WIDTH's tight
	# 108px chip layout (see its own doc comment); UiKit.style_button() is
	# just the theming half of that helper, applied on top of this row's own
	# sizing.
	var button := Button.new()
	button.text = Keybinds.get_binding_label(action, kind)
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, 0)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_rebind_pressed.bind(action, kind, button))
	UiKit.style_button(button)
	column.add_child(button)

	_buttons[key] = button


## Save/Reset (+ the status message they produce) live in their own footer
## row pinned to the bottom-right of the tab, outside the scrolling column
## list, rather than trailing the rows themselves.
func _add_footer() -> void:
	_save_button = UiKit.button("Guardar")
	_save_button.focus_mode = Control.FOCUS_NONE
	_save_button.pressed.connect(_on_save_pressed)
	footer.add_child(_save_button)

	_reset_button = UiKit.button("Restablecer predeterminados", UiKit.TEXT_SIZE, true)
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_button)

	# The literal light green (not a theme static) matches SaveSlotsScreen's
	# own status label -- a deliberate "success" one-off, same as that
	# screen's "Partida guardada." message.
	_status_label = UiKit.label("", UiKit.TEXT_SIZE, UiKit.good_color())
	footer.add_child(_status_label)


## Re-applies Loc.t() to every label built once at _ready() -- this panel
## lives resident inside PauseMenu (never re-instantiated), so a language
## switch needs to explicitly refresh already-built text instead of relying
## on a fresh build picking up the new language.
func _on_language_changed(_language: String) -> void:
	for key in _binding_labels:
		_binding_labels[key].text = Loc.t(BINDING_LABELS.get(key, key))
	_save_button.text = Loc.t("Guardar")
	_reset_button.text = Loc.t("Restablecer predeterminados")
	if _last_status != "":
		_status_label.text = Loc.t(_last_status)


func _on_rebind_pressed(action: StringName, kind: String, button: Button) -> void:
	button.text = "..."
	Keybinds.begin_capture(action, kind)


func _on_rebound(action: StringName, kind: String) -> void:
	var key := "%s:%s" % [action, kind]
	if _buttons.has(key):
		_buttons[key].text = Keybinds.get_binding_label(action, kind)
	_last_status = ""
	_status_label.text = ""
	_refresh_conflicts()


func _on_save_pressed() -> void:
	Keybinds.save()


func _on_saved() -> void:
	_last_status = "Guardado."
	_status_label.text = Loc.t(_last_status)


func _on_reset_pressed() -> void:
	Keybinds.reset_to_defaults()


func _on_reset_done() -> void:
	_last_status = "Restablecidos los valores predeterminados."
	_status_label.text = Loc.t(_last_status)


## Same key/mouse-button shared by more than one binding of the same kind
## gets flagged red on every button involved.
func _refresh_conflicts() -> void:
	var owners_by_kind := {"key": {}, "mouse": {}}

	for binding in Keybinds.REBINDABLE_BINDINGS:
		var action: StringName = binding[0]
		var kind: String = binding[1]
		if not _buttons.has("%s:%s" % [action, kind]):
			continue
		var code := Keybinds.get_binding_code(action, kind)
		if code < 0:
			continue
		var owners: Dictionary = owners_by_kind[kind]
		if not owners.has(code):
			owners[code] = []
		owners[code].append("%s:%s" % [action, kind])

	var conflicted := {}
	for kind in owners_by_kind:
		for code in owners_by_kind[kind]:
			var keys: Array = owners_by_kind[kind][code]
			if keys.size() > 1:
				for k in keys:
					conflicted[k] = true

	for key in _buttons:
		var button: Button = _buttons[key]
		if conflicted.has(key):
			button.add_theme_color_override("font_color", CONFLICT_COLOR)
		else:
			# NOT remove_theme_color_override(): that would strip the
			# UiKit.style_button() font_color override applied in _add_row()
			# right along with the conflict-red one, reverting to the
			# engine's own default (unreadable in Cozy again). Re-apply the
			# real themed style instead.
			UiKit.restyle_button(button)
