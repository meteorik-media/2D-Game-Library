class_name ArcadeTowerDefense
extends HBoxContainer
## Phase 5 minigame, minigame_id "tower_defense": basic tower defense on an
## ArcadeTowerDefenseBoard (diamond cells in Isometric, square in Top-Down,
## same GridSkin convention as every other minigame board).
##
## A fixed U-shaped path (see ArcadeTowerDefenseBoard._build_u_path()) runs
## down the board's left side, across the bottom, and up the right side,
## leaving the middle (and the margins around it) free to build on.
## WAVE_COUNT waves of enemies -- real walking NPCs, ArcadeTowerDefenseEnemy
## -- follow it start to end, at increasing HP. Every TOUGH_EVERY_NTH one
## (counting across the whole game) is the tougher, darker-red variant
## instead of a plain one (see ArcadeTowerDefenseBoard.spawn_enemy()). Click a tower type in the
## sidebar, then click any OTHER cell to place it (costs energy, earned by
## killing enemies and clearing waves) -- placed towers (also real NPCs,
## ArcadeTowerDefenseTower) auto-attack on their own, no aiming. 3 tower
## types (see ArcadeTowerDefenseBoard.TowerType): a melee hitter, a ranged
## "fireball" thrower whose damage travels as a real projectile, and an AOE
## tower that hits everyone in a radius at once.
##
## An enemy reaching the path's far end costs a life (LIVES); running out is
## a real loss (Reintentar deals a fresh board + waves, no gold either way).
## Surviving all WAVE_COUNT waves emits `cleared`, wired to win() by
## MinigameLauncher.
##
## Clicking an already-placed tower selects it instead of buying a new one
## -- the sidebar's upgrade panel then shows its 2 independent upgrade
## tracks (see ArcadeTowerDefenseBoard.UpgradeTrack): SPEED (shrinks its
## cooldown) and POWER (grows its attack), each up to MAX_UPGRADE_LEVEL,
## each costing more energy the higher its own current level.

const TOWER_NAMES := {
	ArcadeTowerDefenseBoard.TowerType.MELEE: "Golpeadora",
	ArcadeTowerDefenseBoard.TowerType.RANGED: "Bola de fuego",
	ArcadeTowerDefenseBoard.TowerType.AOE: "Salto AoE",
}

const COLS := 11
const ROWS := 7
const CELL_SIZE := 52.0

const WAVE_COUNT := 3
const BASE_ENEMIES := 3
const BASE_HP := 20
const HP_PER_WAVE := 10
const ENEMY_SPEED := 1.0  # cells/second
const SPAWN_INTERVAL := 1.1  # seconds between spawns within a wave

const START_LIVES := 10
const START_ENERGY := 6
const ENERGY_PER_KILL := 1
const ENERGY_PER_WAVE := 3
const REWARD := 40

## Every TOUGH_EVERY_NTH spawn (counting across the whole game, not
## per-wave) is the tougher, darker-red enemy instead of a plain one -- see
## ArcadeTowerDefenseBoard.spawn_enemy()'s `tough` param.
const TOUGH_EVERY_NTH := 3

signal cleared(reward: int)

## Tests set this true so _ready() disables automatic per-frame ticking
## (see _process()) and drives the whole simulation itself via direct
## _process(dt) calls with large dt instead of waiting out real seconds.
var fast_forward := false

var _isometric: bool
var _board: ArcadeTowerDefenseBoard
## Which tower type a click on an EMPTY cell buys next.
var _selected_type := ArcadeTowerDefenseBoard.TowerType.MELEE
## Which PLACED tower's cell the upgrade panel is currently showing, or
## (-1, -1) for none -- independent of _selected_type above (see
## _on_cell_clicked()).
var _selected_cell := Vector2i(-1, -1)

var _lives := START_LIVES
var _energy := START_ENERGY
var _wave := 0
var _spawns_left := 0
var _spawn_timer := 0.0
## Counts every enemy spawned this game (across all waves) -- see
## TOUGH_EVERY_NTH.
var _spawn_count := 0
var _game_over := false
var _victory := false

var _lives_label: Label
var _wave_label: Label
var _energy_label: Label
var _tower_buttons: Array[Button] = []
var _status: Label
var _lose_box: VBoxContainer

var _upgrade_box: VBoxContainer
var _upgrade_title: Label
var _speed_upgrade_button: Button
var _power_upgrade_button: Button


func _init(isometric: bool) -> void:
	_isometric = isometric


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(main)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 48)
	_lives_label = UiKit.label("", 18)
	_wave_label = UiKit.label("", 18)
	_energy_label = UiKit.label("", 18)
	stats.add_child(_lives_label)
	stats.add_child(_wave_label)
	stats.add_child(_energy_label)
	main.add_child(stats)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(board_wrap)

	_board = ArcadeTowerDefenseBoard.new()
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.enemy_killed.connect(_on_enemy_killed)
	_board.enemy_leaked.connect(_on_enemy_leaked)
	board_wrap.add_child(_board)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220.0
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 10)
	add_child(sidebar)

	sidebar.add_child(UiKit.label("Torres", 16, UiKit.LOCKED))
	var tower_group := ButtonGroup.new()
	for type: ArcadeTowerDefenseBoard.TowerType in TOWER_NAMES:
		var cost: int = ArcadeTowerDefenseBoard.TOWER_STATS[type]["cost"]
		var b := UiKit.button("%s (%d)" % [TOWER_NAMES[type], cost], 16)
		b.custom_minimum_size = Vector2(0, 36)
		b.toggle_mode = true
		b.button_group = tower_group
		b.button_pressed = type == _selected_type
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select_tower_type.bind(type))
		sidebar.add_child(b)
		_tower_buttons.append(b)

	sidebar.add_child(UiKit.spacer(8))
	sidebar.add_child(UiKit.body_text("Elige una torre y toca una celda fuera del camino para colocarla.", 14, UiKit.LOCKED))

	_status = UiKit.body_text("", 15, UiKit.LOCKED)
	sidebar.add_child(_status)

	sidebar.add_child(UiKit.spacer(8))
	_upgrade_box = VBoxContainer.new()
	_upgrade_box.add_theme_constant_override("separation", 6)
	_upgrade_box.hide()
	_upgrade_title = UiKit.label("", 16, UiKit.ACCENT)
	_upgrade_box.add_child(_upgrade_title)
	_speed_upgrade_button = UiKit.button("", 15)
	_speed_upgrade_button.custom_minimum_size = Vector2(0, 32)
	_speed_upgrade_button.focus_mode = Control.FOCUS_NONE
	_speed_upgrade_button.pressed.connect(_on_upgrade_pressed.bind(ArcadeTowerDefenseBoard.UpgradeTrack.SPEED))
	_upgrade_box.add_child(_speed_upgrade_button)
	_power_upgrade_button = UiKit.button("", 15)
	_power_upgrade_button.custom_minimum_size = Vector2(0, 32)
	_power_upgrade_button.focus_mode = Control.FOCUS_NONE
	_power_upgrade_button.pressed.connect(_on_upgrade_pressed.bind(ArcadeTowerDefenseBoard.UpgradeTrack.POWER))
	_upgrade_box.add_child(_power_upgrade_button)
	var deselect := UiKit.button("Deseleccionar", 14)
	deselect.custom_minimum_size = Vector2(0, 28)
	deselect.focus_mode = Control.FOCUS_NONE
	deselect.pressed.connect(_select_placed_tower.bind(Vector2i(-1, -1)))
	_upgrade_box.add_child(deselect)
	sidebar.add_child(_upgrade_box)

	_lose_box = VBoxContainer.new()
	_lose_box.add_theme_constant_override("separation", 8)
	_lose_box.hide()
	var retry := UiKit.button("Reintentar", 16)
	retry.pressed.connect(_new_game)
	_lose_box.add_child(retry)
	sidebar.add_child(_lose_box)

	_new_game()
	if fast_forward:
		set_process(false)


func _new_game() -> void:
	_board.setup(COLS, ROWS, CELL_SIZE, _isometric)
	_lives = START_LIVES
	_energy = START_ENERGY
	_game_over = false
	_victory = false
	_status.text = ""
	_lose_box.hide()
	_set_controls_enabled(true)
	_selected_cell = Vector2i(-1, -1)
	_spawn_count = 0
	_wave = 0
	_start_wave(0)
	_update_labels()


func _start_wave(index: int) -> void:
	_spawns_left = BASE_ENEMIES + index
	_spawn_timer = 0.0


func _current_wave_hp() -> int:
	return BASE_HP + _wave * HP_PER_WAVE


func _process(delta: float) -> void:
	if _game_over or _victory:
		return

	_spawn_timer -= delta
	if _spawns_left > 0 and _spawn_timer <= 0.0:
		var tough := (_spawn_count + 1) % TOUGH_EVERY_NTH == 0
		_board.spawn_enemy(_current_wave_hp(), ENEMY_SPEED, tough)
		_spawn_count += 1
		_spawns_left -= 1
		_spawn_timer = SPAWN_INTERVAL

	_board.tick(delta)

	if _spawns_left == 0 and _board.is_wave_clear():
		_on_wave_cleared()


func _on_wave_cleared() -> void:
	if _wave + 1 >= WAVE_COUNT:
		_victory = true
		_status.text = Loc.t("¡Todas las oleadas superadas!")
		_set_controls_enabled(false)
		cleared.emit(REWARD)
		return
	_wave += 1
	_energy += ENERGY_PER_WAVE
	_start_wave(_wave)
	_update_labels()


func _on_enemy_killed() -> void:
	_energy += ENERGY_PER_KILL
	_update_labels()


func _on_enemy_leaked() -> void:
	_lives -= 1
	_update_labels()
	if _lives <= 0:
		_lose()


func _lose() -> void:
	_game_over = true
	_status.text = Loc.t("Sin vidas -- se te escaparon demasiados enemigos")
	_set_controls_enabled(false)
	_lose_box.show()


func _select_tower_type(type: ArcadeTowerDefenseBoard.TowerType) -> void:
	_selected_type = type


func _set_controls_enabled(enabled: bool) -> void:
	for b in _tower_buttons:
		b.disabled = not enabled


## Clicking an existing tower selects it (shows the upgrade panel) instead
## of buying a new one there; clicking an empty cell (or "Deseleccionar")
## clears the selection -- see the class doc.
func _on_cell_clicked(cell: Vector2i) -> void:
	if _game_over or _victory:
		return
	if _board.towers.has(cell):
		_select_placed_tower(cell)
		return

	_select_placed_tower(Vector2i(-1, -1))
	if not _board.can_place_tower(cell):
		_status.text = Loc.t("Ahí no se puede construir")
		return
	var cost: int = ArcadeTowerDefenseBoard.TOWER_STATS[_selected_type]["cost"]
	if _energy < cost:
		_status.text = Loc.t("No hay suficiente energía")
		return
	_board.place_tower(cell, _selected_type)
	_energy -= cost
	_status.text = ""
	_update_labels()


func _select_placed_tower(cell: Vector2i) -> void:
	_selected_cell = cell
	_board.selected_cell = cell
	_board.queue_redraw()
	_update_upgrade_panel()


## Refreshes the sidebar's upgrade panel for whichever tower _selected_cell
## points at (hidden entirely if there's no selection) -- called both right
## after selecting/upgrading and from _update_labels() so a button's
## disabled state (maxed out, or newly unaffordable/affordable) stays in
## sync with energy changes from kills/waves too, not just upgrades.
func _update_upgrade_panel() -> void:
	if not _board.towers.has(_selected_cell):
		_upgrade_box.hide()
		return
	_upgrade_box.show()
	var tower: ArcadeTowerDefenseTower = _board.towers[_selected_cell]
	_upgrade_title.text = Loc.t("Torre: %s") % TOWER_NAMES[tower.type]
	_configure_upgrade_button(_speed_upgrade_button, Loc.t("Velocidad"), tower.attack_speed_level)
	_configure_upgrade_button(_power_upgrade_button, Loc.t("Potencia"), tower.attack_power_level)


func _configure_upgrade_button(button: Button, label: String, level: int) -> void:
	var maxed := level >= ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL
	if maxed:
		button.text = "%s Lv %d/%d (max)" % [label, level, ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL]
		button.disabled = true
		return
	var cost := ArcadeTowerDefenseBoard.upgrade_cost(level)
	button.text = "%s Lv %d/%d (%d)" % [label, level, ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL, cost]
	button.disabled = _energy < cost


func _on_upgrade_pressed(track: ArcadeTowerDefenseBoard.UpgradeTrack) -> void:
	if not _board.towers.has(_selected_cell):
		return
	var tower: ArcadeTowerDefenseTower = _board.towers[_selected_cell]
	var level: int = tower.attack_speed_level if track == ArcadeTowerDefenseBoard.UpgradeTrack.SPEED else tower.attack_power_level
	if level >= ArcadeTowerDefenseBoard.MAX_UPGRADE_LEVEL:
		return
	var cost := ArcadeTowerDefenseBoard.upgrade_cost(level)
	if _energy < cost:
		_status.text = Loc.t("No hay suficiente energía")
		return
	if not _board.upgrade_tower(_selected_cell, track):
		return
	_energy -= cost
	_status.text = ""
	_update_labels()


func _update_labels() -> void:
	_lives_label.text = Loc.t("Vidas: %d") % _lives
	_wave_label.text = Loc.t("Oleada: %d / %d") % [_wave + 1, WAVE_COUNT]
	_energy_label.text = Loc.t("Energía: %d") % _energy
	_update_upgrade_panel()
