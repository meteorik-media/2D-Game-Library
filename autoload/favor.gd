extends Node
## Per-character relationship meter -- tiered
## (1..MAX_LEVEL, POINTS_PER_LEVEL points per tier) instead of a single raw
## number. Simplified for this project: no Social-skill multiplier (the-hub
## has no skills system) and no portrait-tier gating (no real character art
## yet) -- just level/points, saved by SaveStore like Gold.
##
## Unlike the original, add_favor() also accepts negative amounts (points are
## clamped at 0, but there's no auto-delevel) so a dialogue choice can visibly
## dock favor, not just grant it -- see dialogic/timelines/npc_intro_placeholder.dtl's
## `do Favor.add_favor(...)` calls, and PauseMenu's Social tab / the
## show_favor devtools overlay for where the number is actually shown.

signal favor_changed(character_id: String, new_level: int)

const MAX_LEVEL := 5
const POINTS_PER_LEVEL := 100.0

var _favor := {}
## The favor_id of whoever the player is talking to RIGHT NOW ("" outside a
## conversation). NPC.interact() sets it and clears it when the Dialogic
## timeline ends, so ONE shared timeline can reward whichever NPC is speaking
## through add_favor_to_talker()/add_favor_once_per_day_to_talker() instead of
## hardcoding a character id inside the .dtl (which silently credited every
## NPC's chat to the same person).
var talking_to := ""


## Timeline-friendly add_favor(): credits the NPC currently being talked to.
## No-op when nobody with a favor_id is the talker.
func add_favor_to_talker(amount: float) -> void:
	if talking_to != "":
		add_favor(talking_to, amount)


## Timeline-friendly add_favor_once_per_day() for the current talker.
func add_favor_once_per_day_to_talker(amount: float) -> bool:
	if talking_to == "":
		return false
	return add_favor_once_per_day(talking_to, amount)


## Whether the player has already had the one-shot first conversation with
## `character_id`. Lives in the same per-character entry as level/points, so
## it is saved (and survives scene reloads, e.g. a city re-entered after a
## trip) with no format change.
func has_met(character_id: String) -> bool:
	return bool(_favor.get(character_id, {}).get("met", false))


func mark_met(character_id: String) -> void:
	if not _favor.has(character_id):
		_favor[character_id] = {"level": 1, "points": 0.0}
	_favor[character_id]["met"] = true


func add_favor(character_id: String, amount: float) -> void:
	if not _favor.has(character_id):
		_favor[character_id] = {"level": 1, "points": 0.0}

	var entry: Dictionary = _favor[character_id]
	entry.points = maxf(0.0, entry.points + amount)
	while entry.points >= POINTS_PER_LEVEL and entry.level < MAX_LEVEL:
		entry.points -= POINTS_PER_LEVEL
		entry.level += 1
	favor_changed.emit(character_id, entry.level)


## Same as add_favor(), but no-ops (returns false) if this character_id
## already got a once-per-day trickle today -- see
## dialogic/timelines/npc_chat_placeholder.dtl's `do
## Favor.add_favor_once_per_day(...)` call, the repeatable small-talk chat
## NPC.gd opens once you've already met someone (see NPC.interact()), so
## re-chatting the same day can't farm favor. The day marker lives right in
## the same per-character_id entry add_favor() already uses, so it's saved
## by SaveStore for free (see get_state()/set_state()) with no format change.
func add_favor_once_per_day(character_id: String, amount: float) -> bool:
	if not _favor.has(character_id):
		_favor[character_id] = {"level": 1, "points": 0.0}

	var entry: Dictionary = _favor[character_id]
	var today := GameClock.current_day
	if entry.get("last_chat_day", -1) == today:
		return false

	entry["last_chat_day"] = today
	add_favor(character_id, amount)
	return true


## Devtool-only: jumps straight by whole tiers (clamped 1..MAX_LEVEL) and
## resets points, same as the ported original.
func add_level(character_id: String, delta: int) -> void:
	if not _favor.has(character_id):
		_favor[character_id] = {"level": 1, "points": 0.0}

	var entry: Dictionary = _favor[character_id]
	var new_level: int = clampi(entry.level + delta, 1, MAX_LEVEL)
	if new_level == entry.level:
		return

	entry.level = new_level
	entry.points = 0.0
	favor_changed.emit(character_id, new_level)


## Remembers that `character_id`'s reaction to `item_id` has been seen (the
## Social tab's Gustos list only shows discovered ones). Stored in the same
## per-character entry as level/points, so SaveStore keeps it for free.
func record_gift(character_id: String, item_id: StringName, reaction: StringName) -> void:
	if not _favor.has(character_id):
		_favor[character_id] = {"level": 1, "points": 0.0}
	var gifts: Dictionary = _favor[character_id].get_or_add("gifts", {})
	gifts[String(item_id)] = String(reaction)


## item id (String) -> reaction (String) for every gift already given.
func known_gifts(character_id: String) -> Dictionary:
	return _favor.get(character_id, {}).get("gifts", {})


func get_level(character_id: String) -> int:
	return _favor.get(character_id, {}).get("level", 1)


func get_points(character_id: String) -> float:
	return _favor.get(character_id, {}).get("points", 0.0)


func get_state() -> Dictionary:
	return _favor.duplicate(true)


func set_state(state: Dictionary) -> void:
	_favor = state.duplicate(true)
	for character_id in _favor:
		favor_changed.emit(character_id, _favor[character_id].get("level", 1))
