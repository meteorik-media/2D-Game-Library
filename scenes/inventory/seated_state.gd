class_name SeatedState
extends Node
## The player sitting on a chair (Item.sittable, see PlacedObject.interact()):
## snaps them onto the seat, freezes movement like any conversation/menu does
## (Player.set_movement_locked()) and shows a small "stand up" hint. Pressing a
## move key or Interact stands them back up where they were -- NOT on the seat,
## which is inside the chair's own collision shape. Parented to the player, so a
## scene change/free cleans it up without any bookkeeping.

const GROUP := &"seated"
const STAND_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact"]

var _player: Node2D
var _return_position := Vector2.ZERO
var _return_z := 0
var _return_mask := 0
var _armed := false  # ignores the very Interact press that sat the player down


## Sits `player` at `seat_position` (global), looking along `facing` (a screen-space
## vector, e.g. PlacedObject.facing -- the way the chair's arrow points; ZERO keeps
## whatever way they were facing). A no-op returning the existing state if they're
## already seated.
static func sit(player: Node2D, seat_position: Vector2, facing := Vector2.ZERO) -> SeatedState:
	var existing := player.get_node_or_null("SeatedState") as SeatedState
	if existing != null:
		return existing
	var state := SeatedState.new()
	state.name = "SeatedState"
	state._player = player
	state._return_position = player.global_position
	state._return_z = player.z_index
	player.add_child(state)
	player.global_position = seat_position
	# The seat is inside the chair's own collision shape, and even a locked player still
	# runs move_and_slide(), which would push them back out of it (off-centre / off the
	# cell) -- so they collide with nothing while seated.
	state._return_mask = player.collision_mask
	player.collision_mask = 0
	var sprite := player.get("sprite") as CharacterSprite
	if sprite != null and facing != Vector2.ZERO:
		sprite.play_idle(_direction_name(facing, sprite.is_isometric))
	# Same Y as the chair is a depth tie that the chair's cube wins (the sitter ends
	# up drawn BEHIND it in Isometric) -- win the tie, like a player standing on a block.
	player.z_index = 1
	if player.has_method("set_movement_locked"):
		player.set_movement_locked(true)
	return state


## CharacterSprite direction name for a screen-space `facing`. Top-Down: the dominant
## axis. Isometric: the four screen diagonals (north = up-left, east = up-right,
## south = down-right, west = down-left, see IsoPlayerMover's header).
static func _direction_name(facing: Vector2, isometric: bool) -> String:
	if isometric:
		if facing.y >= 0.0:
			return "south" if facing.x >= 0.0 else "west"
		return "east" if facing.x >= 0.0 else "north"
	if absf(facing.x) >= absf(facing.y):
		return "east" if facing.x >= 0.0 else "west"
	return "south" if facing.y >= 0.0 else "north"


func _ready() -> void:
	add_to_group(GROUP)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var hint := UiKit.label("Muévete para levantarte", 20, UiKit.ACCENT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -80.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hint)
	await get_tree().process_frame
	_armed = true


func _input(event: InputEvent) -> void:
	if not _armed:
		return
	for action in STAND_ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			stand_up()
			return


func stand_up() -> void:
	if is_instance_valid(_player):
		_player.global_position = _return_position
		_player.z_index = _return_z
		_player.collision_mask = _return_mask
		if _player.has_method("set_movement_locked"):
			_player.set_movement_locked(false)
	queue_free()
