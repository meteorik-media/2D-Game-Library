class_name SprintDetector
extends RefCounted
## Decides whether the player is sprinting: either the `sprint` action (Left
## Shift by default, rebindable) is held while moving, OR a movement key was
## double-tapped within DOUBLE_TAP_WINDOW_MSEC -- the double-tap sprint stays
## latched until every movement key is released. Shared by Player and
## IsoPlayerMover so both worlds sprint identically.
##
## Feed it input events from _unhandled_input() via handle_event(), then ask
## is_sprinting() once per physics frame.

const DOUBLE_TAP_WINDOW_MSEC := 250

var _last_tap_msec := {}  # movement action -> Time.get_ticks_msec() of its last press
var _double_tap_latched := false


func handle_event(event: InputEvent) -> void:
	if event.is_echo():
		return
	for action: String in DirectionalFacing.ACTIONS:
		if not event.is_action_pressed(action):
			continue
		var now := Time.get_ticks_msec()
		if now - int(_last_tap_msec.get(action, -DOUBLE_TAP_WINDOW_MSEC - 1)) <= DOUBLE_TAP_WINDOW_MSEC:
			_double_tap_latched = true
		_last_tap_msec[action] = now


func is_sprinting() -> bool:
	var moving := Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO
	if not moving:
		_double_tap_latched = false
		return false
	return _double_tap_latched or Input.is_action_pressed("sprint")
