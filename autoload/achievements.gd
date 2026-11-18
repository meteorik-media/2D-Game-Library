extends Node
## Achievement tracking, BOTH ways at once (Stardew-style per-save stats
## feeding a Steam-style global achievements list): `_state` is account-wide (Steam-style --
## once unlocked, STAYS unlocked forever, independent of which save slot is
## loaded or whether a new game starts, storage entirely separate from
## SaveStore, see `storage_path`) and `_save_state` is scoped to whichever
## save is currently active (round-trips through SaveStore's own snapshot()/
## apply_pending(), see get_save_state_list()/set_save_state(), same as Gold/
## Favor's own get_state()/set_state()) -- it resets to empty on a brand new
## game and is replaced wholesale on a load, so it only ever reflects THIS
## save's own history, and can be BEHIND the global list (e.g. "gold_100" was
## already unlocked forever in a previous save, but a fresh save hasn't hit
## 100 gold yet this playthrough). AchievementsScreen reads whichever one
## fits where it was opened from: the south room's pedestal (per-save
## progress, Scope.SAVE) vs the main menu button (the Steam-style permanent
## list, Scope.GLOBAL) -- see that screen's own Scope.
##
## The TRIGGER conditions themselves still read live per-save state (current
## Gold, current Favor, ...) via the systems' own signals; report() is what
## watches for the moment a condition is met and records it into BOTH state
## dicts at once (see report()'s own doc comment for why the global side only
## sometimes fires the unlock signal/toast).
##
## Definitions (id/name/description/color -- no real icon art yet, same flat-
## color-placeholder convention as everything else, see AchievementsScreen)
## live in ACHIEVEMENTS below. Most are wired entirely from signals already,
## right here in _ready(); the rest get one `report()` call at the exact
## moment they happen -- MinigameLauncher.win(), CraftingScreen._take_output(),
## NPC._die(), ShopScreen._on_buy_pressed(), and the Coliseo world scripts'
## own survival timer (report_coliseo_seconds()).

signal unlocked(id: StringName)

## Display order in AchievementsScreen's grid. `color` is a flat placeholder
## swatch (this project has no real achievement icon art yet), same
## convention as ArcadeShooter's dispenser tokens / every other placeholder
## visual here.
const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": &"gold_100", "name": "Primer Centenar", "description": "Junta 100 de oro.", "color": Color(0.9, 0.8, 0.2)},
	{"id": &"favor_max", "name": "Mejor Amigo", "description": "Llega al favor máximo con un personaje.", "color": Color(0.95, 0.55, 0.75)},
	{"id": &"coliseo_5min", "name": "Sobreviviente", "description": "Sobrevive 5 minutos seguidos en el Coliseo.", "color": Color(0.85, 0.25, 0.25)},
	{"id": &"craft_first", "name": "Manos a la Obra", "description": "Craftea tu primer objeto.", "color": Color(0.6, 0.4, 0.25)},
	{"id": &"first_kill", "name": "Primera Sangre", "description": "Derrota a tu primer hostil.", "color": Color(0.7, 0.2, 0.2)},
	{"id": &"first_equip", "name": "Bien Vestido", "description": "Equípate tu primera prenda.", "color": Color(0.3, 0.55, 0.95)},
	{"id": &"first_purchase", "name": "Cliente Frecuente", "description": "Compra algo en una tienda.", "color": Color(0.3, 0.8, 0.35)},
	{"id": &"first_sleep", "name": "Buenas Noches", "description": "Duerme por primera vez.", "color": Color(0.55, 0.42, 0.6)},
	{"id": &"clear_shooter", "name": "Puntería", "description": "Supera Color Shooter.", "color": Color(0.85, 0.25, 0.25)},
	{"id": &"clear_match3", "name": "Combinación Perfecta", "description": "Supera Match-3.", "color": Color(0.3, 0.8, 0.35)},
	{"id": &"clear_tower_defense", "name": "Defensor", "description": "Supera Defensa de Torres.", "color": Color(0.3, 0.55, 0.95)},
	{"id": &"clear_runner", "name": "Corredor", "description": "Supera Runner.", "color": Color(0.9, 0.8, 0.2)},
	{"id": &"clear_card_battler", "name": "Duelista", "description": "Supera Duelo de Cartas.", "color": Color(0.6, 0.35, 0.85)},
	{"id": &"clear_clash", "name": "Estratega", "description": "Supera High Value Target.", "color": Color(0.95, 0.55, 0.15)},
	{"id": &"clear_all_minigames", "name": "Maestro del Arcade", "description": "Supera los 6 minijuegos.", "color": Color(0.95, 0.85, 0.4)},
]

## minigame_id -> the achievement it reports on win -- MinigameLauncher.win()
## looks itself up here instead of every minigame needing to know its own id.
const MINIGAME_ACHIEVEMENTS: Dictionary = {
	&"shooter": &"clear_shooter",
	&"match3": &"clear_match3",
	&"tower_defense": &"clear_tower_defense",
	&"runner": &"clear_runner",
	&"card_battler": &"clear_card_battler",
	&"clash": &"clear_clash",
}

const COLISEO_SURVIVE_SECONDS := 300.0

## Where GLOBAL (account-wide) unlock state persists -- a var (not const) so
## tests can point it elsewhere without touching a real player's actual file,
## same convention as SaveStore.save_dir.
var storage_path := "user://achievements.json"

## String(id) -> {"unlocked": bool, "unlocked_at": "YYYY-MM-DD"}. Keyed by
## plain String, not StringName -- JSON only round-trips String keys.
var _state: Dictionary = {}

## String(id) -> true, for whichever save is currently active -- NOT
## persisted to `storage_path` (see class doc comment): SaveStore's own
## snapshot()/apply_pending() round-trip this instead, same as Gold/Favor's
## get_state()/set_state(). reset_save_state() clears it for a brand new game.
var _save_state: Dictionary = {}

## Best (highest) elapsed seconds reported THIS SESSION for the Coliseo
## survival achievement -- see report_coliseo_seconds()/progress(). Not
## persisted: only the eventual unlock is permanent, the in-progress timer
## itself is meant to reset on a fresh run, same as any other survival-run
## attempt would.
var _coliseo_best_seconds := 0.0


func _ready() -> void:
	_load()
	Gold.changed.connect(_on_gold_changed)
	Favor.favor_changed.connect(_on_favor_changed)
	GameClock.day_started.connect(_on_day_started)
	Inventory.equipment_changed.connect(_on_equipment_changed)
	unlocked.connect(_on_unlocked)


func _on_gold_changed(new_value: int) -> void:
	if new_value >= 100:
		report(&"gold_100")


func _on_favor_changed(_character_id: String, new_level: int) -> void:
	if new_level >= Favor.MAX_LEVEL:
		report(&"favor_max")


## day_started only fires once the FIRST day has already elapsed (i.e. you
## slept through it), so `day > 1` alone is enough -- no need to special-case
## the game's very first day.
func _on_day_started(day: int) -> void:
	if day > 1:
		report(&"first_sleep")


func _on_equipment_changed() -> void:
	report(&"first_equip")


## Called by the Coliseo world scripts periodically while the player is
## alive and still in the arena -- keeps the best continuous run seen this
## session, unlocking once it reaches COLISEO_SURVIVE_SECONDS. A fresh
## ColiseoSpawner run (re-entering, or after the previous timer was torn
## down) starts back at 0 -- see coliseo_topdown.gd/coliseo_isometric.gd.
func report_coliseo_seconds(seconds: float) -> void:
	_coliseo_best_seconds = maxf(_coliseo_best_seconds, seconds)
	if _coliseo_best_seconds >= COLISEO_SURVIVE_SECONDS:
		report(&"coliseo_5min")


## Marks `id` unlocked for THIS save unconditionally (idempotent) -- every
## call site above calls this whenever its condition is true RIGHT NOW for
## the current save, so `_save_state` always reflects live per-save progress
## even once the same id is already globally unlocked from a past save. Only
## touches the GLOBAL list -- and only then persists + fires the unlock
## signal/toast -- the FIRST time ever, same Steam semantics as an
## achievement that doesn't re-pop every playthrough.
func report(id: StringName) -> void:
	_save_state[String(id)] = true
	if is_unlocked(id):
		return
	_state[String(id)] = {"unlocked": true, "unlocked_at": _today()}
	_save()
	unlocked.emit(id)


## Global (Steam-style, account-wide) unlock state -- see class doc comment.
func is_unlocked(id: StringName) -> bool:
	return _state.get(String(id), {}).get("unlocked", false)


## This save's own unlock state -- what the south room's pedestal shows.
func is_unlocked_for_save(id: StringName) -> bool:
	return _save_state.get(String(id), false)


func unlocked_count() -> int:
	var n := 0
	for entry: Dictionary in ACHIEVEMENTS:
		if is_unlocked(entry["id"]):
			n += 1
	return n


func unlocked_count_for_save() -> int:
	var n := 0
	for entry: Dictionary in ACHIEVEMENTS:
		if is_unlocked_for_save(entry["id"]):
			n += 1
	return n


## Wholesale replace, for a load -- see SaveStore.apply_pending(). `ids` is a
## plain Array of String/StringName ids, e.g. from get_save_state_list().
func set_save_state(ids: Array) -> void:
	_save_state = {}
	for id in ids:
		_save_state[String(id)] = true


## What SaveStore.snapshot() writes into the save file.
func get_save_state_list() -> Array:
	return _save_state.keys()


## A brand new game starts with none of THIS save's own achievements unlocked
## yet -- see SaveStore.apply_pending()'s fresh-start branch (mirrors
## `defeated`/`collected` being cleared there too). Never touches the global list.
func reset_save_state() -> void:
	_save_state = {}


## Live (current, target) for the handful of achievements with a meaningful
## partial state -- everything else is boolean (0/1 until the instant it
## pops to 1/1), see AchievementsScreen's per-achievement progress bar.
## `for_save` mirrors is_unlocked()/is_unlocked_for_save(): the boolean and
## "cleared all" cases read THIS save's own unlock state instead of the
## global one (the live metrics -- gold, favor, coliseo -- are per-save either way).
func progress(id: StringName, for_save: bool = false) -> Vector2i:
	match id:
		&"gold_100":
			return Vector2i(mini(Gold.value, 100), 100)
		&"favor_max":
			return Vector2i(_best_favor_level(), Favor.MAX_LEVEL)
		&"coliseo_5min":
			return Vector2i(mini(int(_coliseo_best_seconds), int(COLISEO_SURVIVE_SECONDS)), int(COLISEO_SURVIVE_SECONDS))
		&"clear_all_minigames":
			var cleared := 0
			for minigame_achievement: StringName in MINIGAME_ACHIEVEMENTS.values():
				if (is_unlocked_for_save(minigame_achievement) if for_save else is_unlocked(minigame_achievement)):
					cleared += 1
			return Vector2i(cleared, MINIGAME_ACHIEVEMENTS.size())
	var done := is_unlocked_for_save(id) if for_save else is_unlocked(id)
	return Vector2i(1, 1) if done else Vector2i(0, 1)


## The highest favor LEVEL reached with any character -- Favor has no
## "list every character_id" getter of its own, but get_state() (already
## public, what SaveStore itself reads) hands back the same read-only
## {character_id: {level, points}} data a progress bar needs.
func _best_favor_level() -> int:
	var best := 0
	for entry: Dictionary in Favor.get_state().values():
		best = maxi(best, int(entry.get("level", 1)))
	return best


## Auto-derives the "cleared every minigame" achievement the instant the
## LAST of the 6 individual ones lands, instead of every minigame's own win
## path needing to know about the other 5. Also fires the unlock toast for
## every achievement, this one included.
func _on_unlocked(id: StringName) -> void:
	if MINIGAME_ACHIEVEMENTS.values().has(id):
		var all_cleared := true
		for minigame_achievement: StringName in MINIGAME_ACHIEVEMENTS.values():
			if not is_unlocked(minigame_achievement):
				all_cleared = false
				break
		if all_cleared:
			report(&"clear_all_minigames")
	_show_toast(id)


func _show_toast(id: StringName) -> void:
	var def := _definition(id)
	if def.is_empty() or not is_inside_tree():
		return
	# report() can fire from deep inside another node's own _ready() (e.g. a
	# world spawning its fixtures) while `root` is still busy setting up ITS
	# children -- a direct add_child(toast) here can hit Godot's "Parent node
	# is busy" guard. Deferring the whole spawn+add+setup as one unit runs it
	# at the next safe idle point instead, AND keeps setup() (which needs
	# get_tree()/is_inside_tree() to work, for the ding sound and fade timer)
	# running only once `toast` is actually, really in the tree.
	call_deferred("_spawn_toast", Loc.t(def["name"]))


func _spawn_toast(achievement_name: String) -> void:
	var toast := AchievementToast.new()
	get_tree().root.add_child(toast)
	toast.setup(achievement_name)


func _definition(id: StringName) -> Dictionary:
	for entry: Dictionary in ACHIEVEMENTS:
		if entry["id"] == id:
			return entry
	return {}


func _today() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [now["year"], now["month"], now["day"]]


func _load() -> void:
	_state = {}
	if not FileAccess.file_exists(storage_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(storage_path)) != OK:
		return
	var parsed: Variant = json.data
	if parsed is Dictionary:
		_state = parsed


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(storage_path.get_base_dir())
	var file := FileAccess.open(storage_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(_state, "\t"))
	file.close()
