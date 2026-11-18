class_name ArcadeShooter
extends HBoxContainer
## minigame_id "shooter": a 15x15 board of colored tiles (left,
## ArcadeShooterBoard) and a side dispenser (right) of 4 MIXED-color
## columns -- landscape layout, same convention as before (the queue sits
## on a side rather than below like a portrait mobile game would).
##
## Each column is a stack of shooter tokens ({color, ammo}, ammo in
## [AMMO_STEP, AMMO_MAX] -- a multiple of AMMO_STEP except for each color's
## own first-dealt token, which absorbs whatever exact remainder its plain
## round tokens didn't cover, see _generate_dispenser()) -- only the FRONT of
## a column (index 0) is launchable;
## deploying it shifts the rest up automatically (it's just an array pop).
## Separately, a single shared WAITING POOL (`_waiting`, capacity
## WAITING_CAPACITY) holds returned shooters -- unordered, not tied to any
## particular column; every token currently in it is launchable, and
## removing one compacts the rest (rendered left-to-right in array order,
## so there's never a visible "gap" -- see _run_unit()'s return path).
##
## A launched shooter is a real NPC (ArcadeShooterUnit, the same tinted-
## CharacterSprite pattern ArcadeTowerDefenseTower uses) that slides along
## the board's outside edge on a shared route (`_track_type`, an
## `ArcadeTrack.Type` -- picked once for everyone currently in play, see the
## "Ruta" buttons: only changeable while NO shooter is travelling, since
## changing it mid-flight for some shooters but not others would be
## incoherent), always facing the board's CENTER, popping the outermost
## standing tile of its own color at each layer it passes (see
## ArcadeShooterBoard.pop_row/pop_col) and playing a real Attack swing +
## a small flying projectile on every hit. Any number of shooters can be
## out at once, throttled only by a small shared launch cooldown
## (LAUNCH_COOLDOWN) so you can't spam the whole dispenser at once.
##
## Ammo, not the queue itself, is the resource: a hit costs 1 ammo (shown
## live above each travelling shooter). Running dry mid-lap despawns the
## shooter (spent). Surviving a full lap WITH ammo left tries to join the
## shared waiting pool -- if that pool is already full (WAITING_CAPACITY
## shooters all waiting to be relaunched), that's an immediate loss: there's
## nowhere left for it to arrive. Dispenser generation guarantees the EXACT
## total ammo per color needed to clear the board -- spread across possibly
## several tokens, with one non-round token per color making up the exact
## difference -- same "always eventually solvable" spirit as the original
## construction_order trick, just resource-based instead of queue-order-based.
##
## 2 levels to win: level 1 is a single board; level 2 is a "double stack"
## -- a second board sits directly underneath level 2's first one and stays
## completely inert (no dispenser feeds it, nothing can touch it) until the
## top board's `remaining() == 0`. Clearing both wins the machine. The real
## bottom board is actually pre-generated the moment the top phase starts
## (`_generate_pending_bottom()`) -- purely so the top board can draw it as a
## GRAYSCALE preview peeking out beneath its own tiles
## (ArcadeShooterBoard.show_stack_beneath), reading as 2 physically layered
## boards instead of an instant swap, brightness-only so individual colors
## stay unguessable -- then that exact same layout becomes the real bottom
## board once the top phase clears, so the preview is never a lie.

const COLS := 15
const ROWS := 15
const CELL_SIZE := 30.0
## ~70% of the 15x15 board -- some empty background stays, same convention
## as the original design (see ArcadeShooterBoard._generate()'s doc comment).
const TILE_COUNT := 157
const COLORS: Array[Color] = [
	Color(0.85, 0.25, 0.25),  # red
	Color(0.3, 0.8, 0.35),    # green
	Color(0.3, 0.55, 0.95),   # blue
	Color(0.9, 0.8, 0.2),     # yellow
	Color(0.6, 0.35, 0.85),   # purple
	Color(0.95, 0.55, 0.15),  # orange
]
const REWARD := 30

const DISPENSER_COLUMNS := 4
const WAITING_CAPACITY := 4
const AMMO_STEP := 5
const AMMO_MAX := 40
## The smallest a color's remaining need can be while still being worth
## peeling ANOTHER round chunk off of -- below this, splitting further would
## push some token under AMMO_STEP. See _generate_dispenser()'s forced-split
## loop.
const AMMO_MIN_SPLIT := AMMO_STEP * 2
## The FLOOR on how many tokens a color's ammo splits into, whenever there's
## enough of it to support that many (each token still >= AMMO_STEP) -- see
## _generate_dispenser(). Below this many tiles, a color degrades gracefully
## to however many tokens actually fit (down to a single one).
const MIN_TOKENS_PER_COLOR := 3
## Odds of peeling one MORE round chunk off a color's remaining ammo once
## MIN_TOKENS_PER_COLOR is already satisfied -- keeps colors spread across
## more than the bare minimum without a hard cap on how many.
const CHUNK_CONTINUE_CHANCE := 0.6
## Time to slide from one edge point to the next -- a real tween, not a
## snap, since a shooter is now a visible sliding NPC rather than an
## instant-teleporting marker.
const STEP_DURATION := 0.14
## How long a hit's projectile visual takes to fly from shooter to tile.
const PROJECTILE_DURATION := 0.1
## Shared across every column/waiting cell -- the anti-spam "trick": any
## single launch (from anywhere) briefly disables every other launch too.
const LAUNCH_COOLDOWN := 0.35

signal cleared(reward: int)

## Tests set this true to skip real tween/cooldown/projectile timing (await
## a single process_frame per step instead) -- a full loop route is
## 2*(COLS+ROWS) steps, far too slow to actually wait out in a headless test.
var fast_forward := false

var _isometric: bool
var _board: ArcadeShooterBoard
var _board_wrap: CenterContainer

## _columns[i]: Array[Dictionary], front = index 0 (the only launchable one).
## _waiting: Array[Dictionary], up to WAITING_CAPACITY, unordered/shared,
## every entry launchable -- see the class doc comment.
var _columns: Array = []
var _waiting: Array = []
var _active_units: Array[ArcadeShooterUnit] = []
var _cooldown_left := 0.0
## Shared by every in-flight shooter -- see the class doc comment on why
## it's global, not per-shooter. Only changeable while _active_units is empty.
var _track_type := ArcadeTrack.Type.LOOP_CW

var _level := 1
## Only meaningful once _level == 2: "top" (the only live board) or
## "bottom" (the top cleared, this is now the live board).
var _level2_phase := "top"
var _game_over := false

## The REAL bottom board's grid/construction_order, pre-generated the moment
## level 2's top phase starts purely to feed the top board's grayscale
## show_stack_beneath preview (see ArcadeShooterBoard's own doc comment) --
## reused as-is (not regenerated) once the bottom phase actually takes over,
## so the preview and the real board are always the same layout. Cleared
## back to empty once consumed.
var _pending_bottom_grid: Array[int] = []
var _pending_bottom_order: Array[int] = []

var _column_vboxes: Array[VBoxContainer] = []
var _waiting_box: HBoxContainer
var _track_buttons: Array[Button] = []
var _level_label: Label
var _status: Label
var _lose_box: VBoxContainer


func _init(isometric: bool) -> void:
	_isometric = isometric


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_board_wrap = CenterContainer.new()
	_board_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_board_wrap)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220.0
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 10)
	add_child(sidebar)

	_level_label = UiKit.label("", 16, UiKit.LOCKED)
	sidebar.add_child(_level_label)
	sidebar.add_child(UiKit.spacer(4))

	sidebar.add_child(UiKit.label("Ruta (solo sin disparadores en circuito)", 13, UiKit.LOCKED))
	var track_group := ButtonGroup.new()
	for entry: Array in [
		[ArcadeTrack.Type.LOOP_CW, "⟳ Horario"],
		[ArcadeTrack.Type.LOOP_CCW, "⟲ Antihorario"],
		[ArcadeTrack.Type.VERTICAL, "↕ Vertical"],
		[ArcadeTrack.Type.HORIZONTAL, "↔ Horizontal"],
	]:
		var b := UiKit.button(entry[1], 14)
		b.custom_minimum_size = Vector2(0, 32)
		b.toggle_mode = true
		b.button_group = track_group
		b.button_pressed = entry[0] == _track_type
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select_track.bind(entry[0]))
		sidebar.add_child(b)
		_track_buttons.append(b)

	sidebar.add_child(UiKit.spacer(8))
	sidebar.add_child(UiKit.label("Casillas de espera", 16, UiKit.LOCKED))
	_waiting_box = HBoxContainer.new()
	_waiting_box.add_theme_constant_override("separation", 6)
	sidebar.add_child(_waiting_box)

	sidebar.add_child(UiKit.spacer(4))
	sidebar.add_child(UiKit.label("Disparadores", 16, UiKit.LOCKED))
	var columns_box := HBoxContainer.new()
	columns_box.add_theme_constant_override("separation", 6)
	sidebar.add_child(columns_box)
	for i in DISPENSER_COLUMNS:
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		columns_box.add_child(vbox)
		_column_vboxes.append(vbox)

	_status = UiKit.body_text("", 15, UiKit.LOCKED)
	sidebar.add_child(_status)

	_lose_box = VBoxContainer.new()
	_lose_box.add_theme_constant_override("separation", 8)
	_lose_box.hide()
	var retry := UiKit.button("Reintentar", 16)
	retry.pressed.connect(_retry)
	_lose_box.add_child(retry)
	sidebar.add_child(_lose_box)

	_start_level(1)


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		if _cooldown_left == 0.0:
			_refresh_dispenser_ui()

	var route_locked := not _active_units.is_empty()
	for b in _track_buttons:
		b.disabled = route_locked or _game_over


## Only takes effect while nothing is currently travelling -- see the class
## doc comment (the buttons are also disabled then, this is a second guard
## in case a click lands the same frame a shooter launches).
func _select_track(type: ArcadeTrack.Type) -> void:
	if not _active_units.is_empty():
		return
	_track_type = type


## Starts `level` from scratch (level 2 always restarts at its own "top"
## phase -- see the class doc comment on losing during level 2).
func _start_level(level: int) -> void:
	_level = level
	_level2_phase = "top"
	_game_over = false
	_lose_box.hide()
	_setup_board()
	match _level:
		1:
			_level_label.text = Loc.t("Nivel 1 / 2")
		2:
			_level_label.text = Loc.t("Nivel 2 / 2 -- capa superior")


func _retry() -> void:
	_start_level(_level)


## Replaces the live board with a freshly generated one (new level, or the
## bottom layer taking over once level 2's top layer is fully cleared) and
## refills the dispenser to match it. Any shooters still travelling the
## OLD board are torn down first -- see the class doc comment: a board
## transition only ever happens right as it hits `remaining() == 0`, so
## nothing meaningful is lost by sweeping them immediately instead of
## letting them finish a now-pointless lap. The waiting pool is NOT reset
## here -- Reintentar/level advance affects the board+columns, not shooters
## that had already made it safely back to waiting.
## `forced_grid`/`forced_order`, when given, are passed straight through to
## the new board's own setup() -- used ONLY by the level2-top -> level2-bottom
## transition, to make the real bottom board match the layout already
## glimpsed via show_stack_beneath's preview (see _generate_pending_bottom()).
func _setup_board(forced_grid: Array[int] = [], forced_order: Array[int] = []) -> void:
	_cancel_active_units()
	if _board:
		_board.queue_free()
	_board = ArcadeShooterBoard.new()
	_board_wrap.add_child(_board)
	_board.setup(COLS, ROWS, CELL_SIZE, _isometric, COLORS, TILE_COUNT, forced_grid, forced_order)
	# Only level 2's top phase has an actual hidden board waiting underneath
	# it -- the bottom phase's own board IS the real thing once it's live,
	# and level 1 has no second layer at all. See ArcadeShooterBoard's own
	# doc comment on show_stack_beneath.
	_board.show_stack_beneath = _level == 2 and _level2_phase == "top"
	if _board.show_stack_beneath:
		_generate_pending_bottom()
		_board.stack_beneath_grid = _pending_bottom_grid
		_board.stack_beneath_colors = COLORS
	_generate_dispenser()


## Builds the REAL bottom board's grid/construction_order right away (rather
## than waiting for the top phase to actually clear) purely so
## show_stack_beneath has real per-tile colors to desaturate -- generated via
## a throwaway ArcadeShooterBoard never added to the tree (only its data is
## kept, `.free()`d immediately after, since a Control not in the tree never
## draws anyway). Stored in _pending_bottom_grid/_order and later handed back
## into the real bottom board's own setup() as forced_grid/forced_order once
## the top phase clears (_on_board_cleared()), so the preview is never a lie.
func _generate_pending_bottom() -> void:
	var preview := ArcadeShooterBoard.new()
	preview.setup(COLS, ROWS, CELL_SIZE, _isometric, COLORS, TILE_COUNT)
	_pending_bottom_grid = preview.grid.duplicate()
	_pending_bottom_order = preview.construction_order.duplicate()
	preview.free()


## Tallies how many tiles of each color the fresh board actually needs, then
## builds each color's tokens as a run of random 5..40 multiples of 5 PLUS
## one final "exact" token that absorbs whatever's left -- ANY value in
## [AMMO_STEP, AMMO_MAX], not necessarily a multiple of 5, so the color's
## total lands EXACTLY on its tile count (clamped up to AMMO_STEP only in the
## rare case a color has fewer than AMMO_STEP tiles at all, since no token can
## go below the minimum). Splitting isn't just "while there's more than
## AMMO_MAX left" -- that alone would leave most colors (whose whole need
## usually fits under AMMO_MAX) as a single giant token, which trivializes
## the dispenser into "one shot per color" and kills the ammo-management
## puzzle. Instead, `target_tokens` is computed up front as the most tokens
## (capped at MIN_TOKENS_PER_COLOR) that could possibly fit given `needed`
## (each token >= AMMO_STEP) -- this is what guarantees the loop below can
## always hit that target without ever running the numbers negative, no
## matter how unlucky the random chunk sizes get along the way (each pick is
## capped to leave enough behind for however many mandatory tokens are still
## owed). Once the mandatory minimum is met, it keeps peeling more with
## CHUNK_CONTINUE_CHANCE odds each time -- so a color's need normally comes
## out as 3+ tokens (e.g. 36 as 15+10+5+6), same "spread across possibly
## several tokens" feel the original design had, just exact now instead of
## overshooting, and never fewer than MIN_TOKENS_PER_COLOR when the color has
## enough tiles to support it (degrading gracefully to fewer, down to a
## single token, only when it truly doesn't). That final exact token is then
## swapped into the FIRST dealt slot for its color (topmost row, leftmost
## column tie-break -- see the swap loop below and
## _refresh_dispenser_ui()/_make_token_button()) so the player always sees
## the "makes it land exact" token before any of that color's plain round
## ones. Tokens are otherwise shuffled together and dealt round-robin into
## DISPENSER_COLUMNS mixed columns -- dealing is row-major, so an array
## index's (row, col) is exactly (index / DISPENSER_COLUMNS, index %
## DISPENSER_COLUMNS), which is why "first dealt slot" reduces to "smallest
## index" per color. The waiting pool itself is reset empty (see
## _setup_board()'s own doc comment).
func _generate_dispenser() -> void:
	var tiles_needed: Array[int] = []
	tiles_needed.resize(COLORS.size())
	tiles_needed.fill(0)
	for v in _board.grid:
		if v >= 0:
			tiles_needed[v] += 1

	var tokens: Array[Dictionary] = []
	for color in COLORS.size():
		var needed: int = tiles_needed[color]
		if needed == 0:
			continue
		# The most tokens (round chunks + the final exact one) `needed` can
		# possibly support, each >= AMMO_STEP -- capped at MIN_TOKENS_PER_COLOR
		# since anything beyond the minimum is the CHUNK_CONTINUE_CHANCE
		# coinflip's job, not a hard requirement.
		var target_tokens: int = mini(MIN_TOKENS_PER_COLOR, needed / AMMO_STEP)
		var remaining: int = needed
		var chunk_count := 0
		while remaining > AMMO_MAX or chunk_count < target_tokens - 1 or (remaining >= AMMO_MIN_SPLIT and randf() < CHUNK_CONTINUE_CHANCE):
			# Leave enough behind for whatever's still mandatory after this
			# pick (the rest of target_tokens, if not met yet) -- otherwise
			# just the final exact token's own AMMO_STEP minimum.
			var reserve: int = AMMO_STEP * (target_tokens - chunk_count - 1) if chunk_count < target_tokens - 1 else AMMO_STEP
			var chunk_max: int = mini(AMMO_MAX, remaining - reserve)
			var chunk: int = ((randi() % (chunk_max / AMMO_STEP)) + 1) * AMMO_STEP
			tokens.append({"color": color, "ammo": chunk})
			remaining -= chunk
			chunk_count += 1
		# The exact remainder -- any value, not just a multiple of 5. Only
		# clamped when a color has fewer than AMMO_STEP tiles total, since no
		# token can go below the dispenser's own minimum.
		tokens.append({"color": color, "ammo": maxi(remaining, AMMO_STEP), "exact": true})
	tokens.shuffle()

	# Move each color's "exact" token to the first dealt slot ITS OWN color
	# occupies (see the doc comment above) -- a swap, not a re-sort, so the
	# rest of the shuffle (including which colors mix into which columns)
	# stays untouched.
	var first_index_of_color: Dictionary = {}
	for i in tokens.size():
		var c: int = tokens[i]["color"]
		if not first_index_of_color.has(c):
			first_index_of_color[c] = i
	for i in tokens.size():
		if tokens[i].get("exact", false):
			var target: int = first_index_of_color[tokens[i]["color"]]
			if target != i:
				var tmp: Dictionary = tokens[target]
				tokens[target] = tokens[i]
				tokens[i] = tmp

	_columns.clear()
	for i in DISPENSER_COLUMNS:
		_columns.append([])
	for i in tokens.size():
		_columns[i % DISPENSER_COLUMNS].append(tokens[i])

	_waiting.clear()
	_refresh_dispenser_ui()


func _refresh_dispenser_ui() -> void:
	for child in _waiting_box.get_children():
		child.queue_free()
	for i in WAITING_CAPACITY:
		var token = _waiting[i] if i < _waiting.size() else null
		var btn := _make_token_button(token)
		if token != null:
			btn.disabled = _game_over or (_cooldown_left > 0.0 and not fast_forward)
			btn.pressed.connect(_deploy_from_waiting.bind(i))
		_waiting_box.add_child(btn)

	for i in DISPENSER_COLUMNS:
		var vbox := _column_vboxes[i]
		for child in vbox.get_children():
			child.queue_free()
		if _columns[i].is_empty():
			# An emptied column still gets ONE placeholder slot -- same look
			# the waiting pool uses for a free spot -- so it keeps its own
			# button-width footprint instead of collapsing to 0 and shifting
			# every column after it left (the reported bug: draining a
			# column used to visibly shove the rest of the dispenser over).
			vbox.add_child(_make_token_button(null))
			continue
		for j in _columns[i].size():
			var btn := _make_token_button(_columns[i][j])
			if j == 0:
				btn.disabled = _game_over or (_cooldown_left > 0.0 and not fast_forward)
				btn.pressed.connect(_deploy_from_column.bind(i))
			vbox.add_child(btn)


## `token` null renders an empty slot (a faint placeholder, always
## disabled); otherwise a colored block -- the "stock" look stays a flat
## placeable-looking cube (see the class doc comment: only the DEPLOYED
## unit gets the NPC treatment), with its ammo count on top.
func _make_token_button(token) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 36)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	if token == null:
		sb.bg_color = Color(1, 1, 1, 0.08)
		sb.border_width_top = 2
		sb.border_width_bottom = 2
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_color = Color(1, 1, 1, 0.25)
		b.disabled = true
	else:
		sb.bg_color = COLORS[token["color"]]
		b.text = str(token["ammo"])
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("disabled", sb)
	return b


func _deploy_from_column(column: int) -> void:
	if _game_over or (_cooldown_left > 0.0 and not fast_forward):
		return
	if _columns[column].is_empty():
		return
	_launch(_columns[column].pop_front())


## `i` indexes the CURRENT _waiting array -- removing it compacts the rest
## left by one, which is exactly the "no fixed slot, they slide over" feel
## the pool is meant to have (a plain array pop does this for free).
func _deploy_from_waiting(i: int) -> void:
	if _game_over or (_cooldown_left > 0.0 and not fast_forward):
		return
	if i >= _waiting.size():
		return
	_launch(_waiting.pop_at(i))


func _launch(token: Dictionary) -> void:
	if not fast_forward:
		_cooldown_left = LAUNCH_COOLDOWN
	_refresh_dispenser_ui()

	var unit := ArcadeShooterUnit.new()
	unit.setup(_isometric, COLORS[token["color"]])
	var board_ref := _board
	board_ref.add_child(unit)
	unit.position = board_ref.edge_point(ArcadeTrack.steps(_track_type, COLS, ROWS)[0])
	unit.set_ammo(token["ammo"])
	_active_units.append(unit)
	_run_unit(unit, token, board_ref)


## Owns one shooter's whole life from launch to despawn/return. Concurrent
## by nature -- Godot suspends/resumes each `await` independently, so any
## number of these can be in flight together with no manual scheduler.
func _run_unit(unit: ArcadeShooterUnit, token: Dictionary, board_ref: ArcadeShooterBoard) -> void:
	var color: int = token["color"]
	var center: Vector2 = board_ref.origin + GridSkin.cell_center((COLS - 1) / 2.0, (ROWS - 1) / 2.0, CELL_SIZE, _isometric)

	for step: Dictionary in ArcadeTrack.steps(_track_type, COLS, ROWS):
		if not is_instance_valid(unit):
			return
		var target: Vector2 = board_ref.edge_point(step)
		var facing := GridSkin.facing_from_delta(center - unit.position, _isometric)
		unit.play_slide(facing)
		if fast_forward:
			unit.position = target
			await get_tree().process_frame
		else:
			var tw := create_tween()
			tw.tween_property(unit, "position", target, STEP_DURATION)
			await tw.finished
		if not is_instance_valid(unit):
			return

		# Find the exact tile a pop would hit BEFORE popping it (pop_row/
		# pop_col only report success/failure, not where) so the projectile
		# visual can fly to the real target instead of a guess.
		var tile_col: float
		var tile_row: float
		var will_hit: bool
		if step["axis"] == "row":
			var col := board_ref.outermost_in_row(step["index"], color, step["side"] == "right")
			will_hit = col != -1
			tile_col = col
			tile_row = step["index"]
		else:
			var row := board_ref.outermost_in_col(step["index"], color, step["side"] == "bottom")
			will_hit = row != -1
			tile_col = step["index"]
			tile_row = row
		if not will_hit:
			continue

		var popped: bool
		if step["axis"] == "row":
			popped = board_ref.pop_row(step["index"], color, step["side"] == "right")
		else:
			popped = board_ref.pop_col(step["index"], color, step["side"] == "bottom")
		if not popped:
			continue

		var facing_hit := GridSkin.facing_from_delta(center - unit.position, _isometric)
		var tile_center: Vector2 = board_ref.origin + GridSkin.cell_center(tile_col, tile_row, CELL_SIZE, _isometric)
		_spawn_projectile(unit.position, tile_center, COLORS[color], board_ref)
		unit.play_attack(facing_hit)
		token["ammo"] -= 1
		unit.set_ammo(token["ammo"])
		if board_ref.remaining() == 0:
			_active_units.erase(unit)
			unit.queue_free()
			_on_board_cleared()
			return
		if token["ammo"] <= 0:
			_active_units.erase(unit)
			unit.queue_free()
			return

	# Completed a full lap with ammo left -- try to join the shared waiting
	# pool (see the class doc comment: unordered, any free spot, NOT tied to
	# this shooter's origin column).
	if not is_instance_valid(unit):
		return
	_active_units.erase(unit)
	unit.queue_free()
	if _game_over:
		return
	if _waiting.size() < WAITING_CAPACITY:
		_waiting.append(token)
		_refresh_dispenser_ui()
	else:
		_lose(Loc.t("¡Derrota! No quedó ninguna casilla de espera libre para un disparador que regresaba."))


## A short-lived flying dot -- same purely-visual convention
## ArcadeTowerDefenseBoard's RANGED projectiles use (a real NPC unit doing
## the shooting, a simple drawn shot for the actual bullet).
func _spawn_projectile(from: Vector2, to: Vector2, color: Color, board_ref: ArcadeShooterBoard) -> void:
	if fast_forward:
		return
	var dot := ColorRect.new()
	dot.color = color
	dot.size = Vector2(8, 8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.position = from - dot.size / 2.0
	board_ref.add_child(dot)
	var tw := create_tween()
	tw.tween_property(dot, "position", to - dot.size / 2.0, PROJECTILE_DURATION)
	tw.finished.connect(dot.queue_free)


func _cancel_active_units() -> void:
	for u in _active_units:
		if is_instance_valid(u):
			u.queue_free()
	_active_units.clear()


func _on_board_cleared() -> void:
	_cancel_active_units()
	if _level == 1:
		_start_level(2)
	elif _level2_phase == "top":
		_level2_phase = "bottom"
		_status.text = Loc.t("¡Capa superior lista! Empieza la capa inferior.")
		_setup_board(_pending_bottom_grid, _pending_bottom_order)
		_pending_bottom_grid = []
		_pending_bottom_order = []
		_level_label.text = Loc.t("Nivel 2 / 2 -- capa inferior")
	else:
		_status.text = Loc.t("¡Ambos niveles superados!")
		cleared.emit(REWARD)


func _lose(reason: String) -> void:
	_cancel_active_units()
	_game_over = true
	_status.text = reason
	_lose_box.show()
	_refresh_dispenser_ui()
