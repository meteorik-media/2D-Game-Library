class_name SaveSlotsScreen
extends ScreenBase
## The save/load slot picker (SaveStore.SLOT_COUNT rows). One screen, two
## modes: SAVE (from Pausa) writes the current world into the chosen slot,
## LOAD (from Pausa or the Main Menu) loads it. Open with
## SaveSlotsScreen.open_screen(mode).
##
## It goes into its own high CanvasLayer set to PROCESS_MODE_ALWAYS -- the
## pause menu is a CanvasLayer too (a plain root Control would render UNDER
## it) and the tree is paused while it's open (a pausable screen would be
## dead).

enum Mode { SAVE, LOAD }

const LAYER := 20

var mode := Mode.SAVE

var _rows: VBoxContainer
var _status: Label
## SAVE mode only: which slot (if any) is mid-"overwrite?" confirmation --
## see _build_row()/_on_slot_pressed(). -1 = no row is confirming.
var _confirm_slot := -1
## Same idea for the "¿Borrar?" confirmation (either mode). -1 = none.
var _delete_slot := -1


static func open_screen(screen_mode: Mode) -> SaveSlotsScreen:
	var screen := SaveSlotsScreen.new()
	screen.mode = screen_mode
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(screen)
	Engine.get_main_loop().root.add_child(layer)
	screen.closed.connect(layer.queue_free)
	return screen


func _ready() -> void:
	super._ready()
	build_panel(Vector2(700, 420), "GUARDAR PARTIDA" if mode == Mode.SAVE else "CARGAR PARTIDA")

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 12)
	body.add_child(_rows)

	_status = UiKit.label("", UiKit.TEXT_SIZE, UiKit.good_color())
	body.add_child(_status)

	add_back_button()
	_refresh()


func _refresh() -> void:
	for child in _rows.get_children():
		child.queue_free()
	for slot in SaveStore.SLOT_COUNT:
		_rows.add_child(_build_row(slot))


func _build_row(slot: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var data := SaveStore.read_slot(slot)
	var label := UiKit.label("%s %d — %s" % [Loc.t("Ranura"), slot + 1, _describe(data)])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)

	if mode == Mode.SAVE and slot == _confirm_slot:
		label.text = "%s %d — %s" % [Loc.t("Ranura"), slot + 1, Loc.t("¿Sobrescribir?")]
		var yes_button := UiKit.button("Sí")
		yes_button.custom_minimum_size = Vector2(90, 0)
		yes_button.pressed.connect(_on_confirm_overwrite.bind(slot))
		row.add_child(yes_button)
		var cancel_button := UiKit.button("Cancelar")
		cancel_button.custom_minimum_size = Vector2(90, 0)
		cancel_button.pressed.connect(_on_cancel_overwrite)
		row.add_child(cancel_button)
		return row

	if slot == _delete_slot:
		label.text = "%s %d — %s" % [Loc.t("Ranura"), slot + 1, Loc.t("¿Borrar?")]
		var yes_delete := UiKit.button("Sí")
		yes_delete.custom_minimum_size = Vector2(90, 0)
		yes_delete.pressed.connect(_on_confirm_delete.bind(slot))
		row.add_child(yes_delete)
		var cancel_delete := UiKit.button("Cancelar")
		cancel_delete.custom_minimum_size = Vector2(90, 0)
		cancel_delete.pressed.connect(_on_cancel_delete)
		row.add_child(cancel_delete)
		return row

	var button := UiKit.button("Guardar" if mode == Mode.SAVE else "Cargar")
	button.custom_minimum_size = Vector2(140, 0)
	button.disabled = mode == Mode.LOAD and data.is_empty()
	button.pressed.connect(_on_slot_pressed.bind(slot))
	row.add_child(button)

	var delete_button := UiKit.button("Borrar")
	delete_button.custom_minimum_size = Vector2(110, 0)
	delete_button.disabled = data.is_empty()
	delete_button.pressed.connect(_on_delete_pressed.bind(slot))
	row.add_child(delete_button)
	return row


func _describe(data: Dictionary) -> String:
	if data.is_empty():
		return Loc.t("Vacío")
	var clock: Dictionary = data.get("clock", {})
	var hour: float = float(clock.get("hour", 5.0))
	var world_name := "Top-Down" if String(data["world"]).contains("topdown") else Loc.t("Isométrico")
	return "%s %d, %02d:%02d · %s · %s" % [
		Loc.t("Día"), int(clock.get("day", 1)), int(hour), int(fmod(hour, 1.0) * 60.0), world_name, data.get("saved_at", "")]


func _on_slot_pressed(slot: int) -> void:
	if mode == Mode.SAVE:
		if not SaveStore.read_slot(slot).is_empty():
			_confirm_slot = slot
			_refresh()
			return
		_status.text = Loc.t("Partida guardada.") if SaveStore.save_to_slot(slot, get_tree().current_scene) else Loc.t("No se pudo guardar.")
		_refresh()
	else:
		if SaveStore.load_slot(slot):
			close()
		else:
			_status.text = Loc.t("No se pudo cargar.")


func _on_confirm_overwrite(slot: int) -> void:
	_confirm_slot = -1
	_status.text = Loc.t("Partida guardada.") if SaveStore.save_to_slot(slot, get_tree().current_scene) else Loc.t("No se pudo guardar.")
	_refresh()


func _on_cancel_overwrite() -> void:
	_confirm_slot = -1
	_refresh()


func _on_delete_pressed(slot: int) -> void:
	_confirm_slot = -1
	_delete_slot = slot
	_refresh()


func _on_confirm_delete(slot: int) -> void:
	_delete_slot = -1
	SaveStore.delete_slot(slot)
	_status.text = Loc.t("Partida borrada.")
	_refresh()


func _on_cancel_delete() -> void:
	_delete_slot = -1
	_refresh()
