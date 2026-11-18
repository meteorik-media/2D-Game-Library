extends Node

## Dev-edition debug flags, toggled from the Devtools tab of the pause menu
## (Q, see PauseMenu) -- Release builds never show that tab or open it.
## Anything that draws/shows debug visuals reads a flag with get_flag() and
## listens to `changed` to react live; nothing else needs to know who flips
## them. Add a new flag by appending to FLAGS (the tab builds its checkboxes
## from that list).

signal changed(flag: StringName, value: bool)

## Each entry: [flag, Spanish label shown in the Devtools tab (see Loc)].
const FLAGS: Array = [
	[&"show_grid", "Mostrar grid"],
	[&"show_hitboxes", "Mostrar hitboxes"],
	[&"show_clock_controls", "Mostrar controles del reloj"],
	[&"show_favor", "Mostrar favor (dialogic)"],
]

const FLASH_SECONDS := 0.3

var _flags := {}
var _flashes: Array = []  # {kind, pos, ..., until_msec} -- transient hitbox events


func get_flag(flag: StringName) -> bool:
	return _flags.get(flag, false)


func set_flag(flag: StringName, value: bool) -> void:
	if get_flag(flag) == value:
		return
	_flags[flag] = value
	if flag == &"show_hitboxes" and not value:
		_flashes.clear()
	changed.emit(flag, value)


## An Attack swing: the arc's origin, facing vector, range and half-angle
## (radians). Only recorded while hitboxes are shown.
func report_arc(origin: Vector2, facing: Vector2, arc_range: float, half_angle: float) -> void:
	if not get_flag(&"show_hitboxes"):
		return
	_flashes.append({"kind": "arc", "pos": origin, "facing": facing, "range": arc_range,
			"half_angle": half_angle, "until_msec": _until()})


## A hostile contact hit: circle of the range it landed from.
func report_circle(center: Vector2, radius: float) -> void:
	if not get_flag(&"show_hitboxes"):
		return
	_flashes.append({"kind": "circle", "pos": center, "radius": radius, "until_msec": _until()})


## Still-live transient events (expired ones are dropped here).
func active_flashes() -> Array:
	var now := Time.get_ticks_msec()
	_flashes = _flashes.filter(func(f: Dictionary) -> bool: return f["until_msec"] > now)
	return _flashes


func _until() -> int:
	return Time.get_ticks_msec() + int(FLASH_SECONDS * 1000.0)
