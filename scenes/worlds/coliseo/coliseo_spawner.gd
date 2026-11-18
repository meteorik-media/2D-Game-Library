class_name ColiseoSpawner
extends Node
## Simple endless wave spawner for the Coliseo -- reuses the EXISTING HOSTILE
## NPC type and its drop-table loot (see scenes/npc/npc.gd), no new combat/AI:
## mobs patrol a single cell (they don't chase, same as the north room's
## mobs), so the player has to go find and fight them. One shared script for
## both worlds, same idea as NorthRoomLoot.spawn_mobs -- everything world-
## shape-specific comes in as Callables/flags from the caller.

const NPC_SCENE := preload("res://scenes/npc/npc.tscn")
const SPAWN_INTERVAL := 4.0
const MAX_ALIVE := 6
const TINTS: Array[Color] = [Color(0.85, 0.3, 0.3), Color(0.85, 0.55, 0.2), Color(0.55, 0.3, 0.85)]
const BASE_HP := 60
const HP_PER_WAVE := 10
const DROP_TABLE: Array = [[&"stone", 1, 2, 0.7], [&"apple", 1, 1, 0.35], [&"health_potion", 1, 1, 0.12]]
const MOBS_PER_WAVE := 4  # spawns before the wave counter ticks up
## Chase range (px): once the player's this close, a mob goes after them
## instead of just standing there (see NPC.set_chase()) -- ~3-4 cells, but
## Isometric's cells read bigger on screen than Top-Down's, same ratio
## ItemUse's PLACE_REACH/PLACE_REACH_TOPDOWN already uses for reach distances.
const SIGHT_RANGE_TOPDOWN := 130.0
const SIGHT_RANGE_ISOMETRIC := 260.0

signal wave_changed(wave: int)

var wave := 1

var _parent: Node
var _player: Node
var _spawn_cells: Array[Vector2i]
var _cell_to_world: Callable
var _nav_grid: AStarGrid2D
var _dir_map: Dictionary
var _isometric := false
var _pos_to_cell: Callable
var _sight_range := 0.0
var _spawned := 0


## Starts spawning into `parent` (the world root, so mobs land in the "npcs"
## group it's already listening on). `spawn_cells` are candidate grid cells;
## `pos_to_cell` is the world's own grid_cell_at(); the rest matches what
## NPC.configure_at_cells() needs.
func start(parent: Node, player: Node, spawn_cells: Array[Vector2i], cell_to_world: Callable,
		nav_grid: AStarGrid2D, dir_map: Dictionary, isometric: bool, pos_to_cell: Callable) -> void:
	_parent = parent
	_player = player
	_spawn_cells = spawn_cells
	_cell_to_world = cell_to_world
	_nav_grid = nav_grid
	_dir_map = dir_map
	_isometric = isometric
	_pos_to_cell = pos_to_cell
	_sight_range = SIGHT_RANGE_ISOMETRIC if isometric else SIGHT_RANGE_TOPDOWN

	var timer := Timer.new()
	timer.wait_time = SPAWN_INTERVAL
	timer.timeout.connect(_on_timeout)
	add_child(timer)
	timer.start()
	_spawn_one()  # one right away, don't make the player wait out the first interval


func _on_timeout() -> void:
	if _alive_count() >= MAX_ALIVE:
		return
	_spawn_one()


func _alive_count() -> int:
	var alive := 0
	for node in _parent.get_tree().get_nodes_in_group("npcs"):
		if String(node.name).begins_with("ColiseoMob_"):
			alive += 1
	return alive


func _spawn_one() -> void:
	_spawned += 1
	if _spawned > 1 and (_spawned - 1) % MOBS_PER_WAVE == 0:
		wave += 1
		wave_changed.emit(wave)

	var cell: Vector2i = _spawn_cells[randi() % _spawn_cells.size()]
	var npc: NPC = NPC_SCENE.instantiate()
	npc.name = "ColiseoMob_%d" % _spawned
	npc.npc_type = NPC.NPCType.HOSTILE
	npc.max_hp = BASE_HP + wave * HP_PER_WAVE
	npc.drop_table = DROP_TABLE
	var sprite: CharacterSprite = npc.get_node("Sprite")
	sprite.tint = TINTS[_spawned % TINTS.size()]
	sprite.is_isometric = _isometric
	_parent.add_child(npc)
	npc.configure_at_cells(_cell_to_world, cell, cell, _nav_grid, _dir_map)
	npc.player_range_changed.connect(_player.set_nearby_npc)
	npc.set_chase(_player, _sight_range, _pos_to_cell)
