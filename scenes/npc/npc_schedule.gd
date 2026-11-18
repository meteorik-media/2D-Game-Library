class_name NpcSchedule
extends RefCounted
## A day plan for an NPC: a list of [start hour, action] pairs on the game clock
## (GameClock.get_clock_hour(), 5.0-24.99 then 0.0-0.99 after midnight). The
## action in effect is the latest one whose start hour has passed; before the
## first start hour (the small hours) the last action of the list carries over.
##
## Actions:
##   {"spot": [area, across, up]}   walk to and wait at a room spot (see RoomLayout.room_uv)
##   {"follow": true}               keep walking after the player, stopping next to them

var entries: Array = []


func _init(schedule_entries: Array) -> void:
	entries = schedule_entries.duplicate()
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## The action in effect at `hour`.
func action_at(hour: float) -> Dictionary:
	var current: Dictionary = entries.back()[1]
	for entry: Array in entries:
		if hour >= float(entry[0]):
			current = entry[1]
	return current


static func spot(area: String, across: int, up: int) -> Dictionary:
	return {"spot": [area, across, up]}


static func follow() -> Dictionary:
	return {"follow": true}
