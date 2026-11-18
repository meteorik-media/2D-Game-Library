extends Node
## The Coliseo (wave-survival side room): ColiseoLayout's cell math, both
## world flavors building cleanly, the hub's arcade-room door being wired to
## them, and Teleport's data assembly. Doesn't drive an actual scene change
## (get_tree().change_scene_to_file() would free this test's own root, since
## it's the current_scene when run standalone) -- that leg needs a windowed
## look, same as the other real-movement checks in worlds_smoke_test.
##   <godot> --headless res://tests/coliseo_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"
const ISOMETRIC := "res://scenes/worlds/isometric_world/isometric_world.tscn"
const COLISEO_TOPDOWN := "res://scenes/worlds/coliseo/coliseo_topdown.tscn"
const COLISEO_ISOMETRIC := "res://scenes/worlds/coliseo/coliseo_isometric.tscn"

var _failures := 0


func _ready() -> void:
	SaveStore.pending = {}
	Inventory.clear()
	Inventory.set_active(0)

	_test_layout()
	await _test_coliseo_world(COLISEO_TOPDOWN, false)
	await _test_coliseo_world(COLISEO_ISOMETRIC, true)
	await _test_arcade_door(TOPDOWN)
	await _test_arcade_door(ISOMETRIC)
	_test_live_globals()

	Inventory.clear()
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


func _new_world(path: String) -> Node:
	var world: Node = load(path).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame  # SaveStore.apply_pending() is deferred
	return world


func _test_layout() -> void:
	var floors := ColiseoLayout.floor_cells()
	_check("coliseo layout: arena + the 2-wide door gap", floors.size() == ColiseoLayout.SIZE * ColiseoLayout.SIZE + 2)
	var walls := ColiseoLayout.wall_cells(floors)
	_check("coliseo layout: the corners are walled, the door cell itself isn't", walls.has(Vector2i(-1, -1)) and not walls.has(ColiseoLayout.door_cell()))
	_check("coliseo layout: entrance sits just inside the door", ColiseoLayout.entrance_cell() == Vector2i(ColiseoLayout.DOOR_COLUMN, 1) and floors.has(ColiseoLayout.entrance_cell()))
	_check("coliseo layout: spawn cells exclude the entrance", not ColiseoLayout.spawn_cells().has(ColiseoLayout.entrance_cell()) and ColiseoLayout.spawn_cells().size() == ColiseoLayout.SIZE * ColiseoLayout.SIZE - 1)


func _test_coliseo_world(path: String, isometric: bool) -> void:
	var world := await _new_world(path)
	var label: String = "iso" if isometric else "top-down"
	_check("%s coliseo: grid_is_isometric matches the scene" % label, world.grid_is_isometric() == isometric)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	_check("%s coliseo: the player spawns on floor, inside the arena" % label,
			player != null and world.grid_cell_is_floor(world.grid_cell_at(player.global_position)))

	var doors := get_tree().get_nodes_in_group("teleport_doors")
	_check("%s coliseo: exactly one door (back to the hub)" % label, doors.size() == 1)
	if doors.size() == 1:
		var door_uv := ColiseoLayout.door_cell()
		var expected: Vector2i = world._uv_to_cell(door_uv.x, door_uv.y) if isometric else (world.arena as ColiseoArenaTopdown).cell_of(door_uv.x, door_uv.y)
		_check("%s coliseo: the door sits on the arena's door cell" % label, world.grid_cell_at((doors[0] as Node2D).global_position) == expected)
		_check("%s coliseo: the door is wired to Teleport.return_from" % label,
				(doors[0] as TeleportDoor).on_enter.get_object() == Teleport and (doors[0] as TeleportDoor).on_enter.get_method() == &"return_from")

	_check("%s coliseo: nav grid covers a spawn cell" % label, world.nav_grid.is_in_boundsv(world.grid_cell_at(player.global_position)) and not world.nav_grid.is_point_solid(world.grid_cell_at(player.global_position)))

	world.queue_free()
	await get_tree().process_frame


func _test_arcade_door(hub_path: String) -> void:
	var world := await _new_world(hub_path)
	var label: String = "iso" if world.grid_is_isometric() else "top-down"
	var doors := get_tree().get_nodes_in_group("teleport_doors")
	_check("%s hub: the arcade room has exactly one door (to the Coliseo)" % label, doors.size() == 1)
	if doors.size() == 1:
		var door := doors[0] as TeleportDoor
		var notch := RoomLayout.arcade_door_cells(not world.grid_is_isometric())[0]
		var expected: Vector2i = RoomLayout.topdown_cell(notch.x, notch.y) if not world.grid_is_isometric() else world._uv_to_cell(notch.x, notch.y)
		_check("%s hub: the door sits in the notch carved through the back wall" % label, world.grid_cell_at(door.global_position) == expected)
		_check("%s hub: the door is wired to _enter_coliseo" % label, door.on_enter.get_object() == world and door.on_enter.get_method() == &"_enter_coliseo")
	world.queue_free()
	await get_tree().process_frame


func _test_live_globals() -> void:
	Gold.add(37)
	var globals: Dictionary = Teleport._live_globals()
	_check("Teleport._live_globals: gold is read live, not stale", globals["gold"]["value"] == Gold.value)
	_check("Teleport._live_globals: inventory/equipment/clock come along too", globals.has("inventory") and globals.has("equipment") and globals.has("clock") and globals.has("hotbar_active"))
	Gold.set_state({"value": 0})
