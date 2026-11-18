class_name NpcProfiles
extends RefCounted
## Per-NPC "profile" data keyed by `favor_id` (the same id Favor/Social use):
## a one-line bio, which items the NPC loves/likes/dislikes/hates, and which
## day plan (NpcSchedule) they follow. Pure data, same spirit as NpcSchedule:
## adding a new NPC to the Social tab's Gustos/Horario info is one entry here.
##
## What the PLAYER gets to see is gated elsewhere: a gift reaction is only
## revealed once that exact item has been given (Favor.record_gift()), and the
## schedule only from Favor level SCHEDULE_UNLOCK_LEVEL on (CharacterInfoPanel).

const REACTION_LOVED := &"loved"
const REACTION_LIKED := &"liked"
const REACTION_NEUTRAL := &"neutral"
const REACTION_DISLIKED := &"disliked"
const REACTION_HATED := &"hated"

## Display order of the reactions (best first) in the Gustos tab.
const REACTION_ORDER: Array[StringName] = [REACTION_LOVED, REACTION_LIKED, REACTION_NEUTRAL, REACTION_DISLIKED, REACTION_HATED]

## Multiplier on a gift's Favor (on top of GiftScreen.TAG_MULTIPLIERS). Negative
## means the NPC takes it badly and Favor goes DOWN.
const REACTION_MULTIPLIERS := {
	REACTION_LOVED: 2.0,
	REACTION_LIKED: 1.5,
	REACTION_NEUTRAL: 1.0,
	REACTION_DISLIKED: -0.5,
	REACTION_HATED: -1.0,
}

const REACTION_LABELS := {
	REACTION_LOVED: "Le encanta",
	REACTION_LIKED: "Le gusta",
	REACTION_NEUTRAL: "Le da igual",
	REACTION_DISLIKED: "No le gusta",
	REACTION_HATED: "Lo odia",
}

## Favor level at which the NPC's daily schedule shows up in the Social tab.
const SCHEDULE_UNLOCK_LEVEL := 3
## Favor levels for the other Social-tab reveals (see CharacterInfoPanel):
## birthday date, the live "where are they right now" line, and a hint at one
## loved item that hasn't been discovered by gifting yet.
const BIRTHDAY_UNLOCK_LEVEL := 2
const NOW_UNLOCK_LEVEL := 4
const HINT_UNLOCK_LEVEL := 4

## Birthdays repeat every BIRTHDAY_CYCLE game days (GameClock.current_day has no
## months/seasons); a gift on the NPC's birthday is worth BIRTHDAY_MULTIPLIER x.
const BIRTHDAY_CYCLE := 28
const BIRTHDAY_MULTIPLIER := 2.0

const PROFILES := {
	"Passerby": {
		"tint": Color(1.0, 0.92, 0.25),  # WorldNpcs.YELLOW_TINT
		"bio": [
			[1, "Curioso y sociable; siempre anda dando vueltas por la sala principal."],
			[2, "Dice que se mudó aquí \"solo de paso\", hace ya bastante tiempo."],
			[4, "En el fondo le encanta tener alguien con quien charlar por las mañanas."],
		],
		"birthday": 12,
		REACTION_LOVED: [&"apple", &"copper_ring"],
		REACTION_LIKED: [&"health_potion", &"lucky_amulet", &"leather_cap"],
		REACTION_DISLIKED: [&"rusty_key", &"stone"],
		REACTION_HATED: [&"wood"],
	},
	"Wanderer": {
		"tint": Color(1.0, 0.65, 0.3),  # the orange NPC's own tint in npc.tscn
		"bio": [
			[1, "Viajero que va y viene entre la tienda y la sala principal."],
			[2, "Nunca se queda mucho en un mismo lugar; dice que le da la inquietud."],
			[4, "Guarda un mapa viejo lleno de lugares que todavía no visita."],
		],
		"birthday": 20,
		REACTION_LOVED: [&"lucky_amulet", &"wooden_pickaxe"],
		REACTION_LIKED: [&"stone", &"wood", &"leather_boots"],
		REACTION_DISLIKED: [&"apple"],
		REACTION_HATED: [&"rusty_key"],
	},
}

## Human-readable names for RoomLayout areas, for schedule lines.
const AREA_LABELS := {
	"main": "Sala principal",
	"north": "Sala norte",
	"east": "Tienda",
	"west": "Sala oeste",
	"south": "Cuarto sur",
}


## The NPC's overworld sprite tint (for its portrait stand-in in the Social screen).
static func tint(favor_id: String) -> Color:
	return PROFILES.get(favor_id, {}).get("tint", Color.WHITE)


static func has_profile(favor_id: String) -> bool:
	return PROFILES.has(favor_id)


## The bio lines unlocked at `level` (each entry is [min level, text]).
static func bio(favor_id: String, level: int = 1) -> String:
	var lines := PackedStringArray()
	for entry: Array in PROFILES.get(favor_id, {}).get("bio", []):
		if level >= int(entry[0]):
			lines.append(entry[1])
	return "\n".join(lines)


## Day of the BIRTHDAY_CYCLE the NPC's birthday falls on (0 = none).
static func birthday(favor_id: String) -> int:
	return int(PROFILES.get(favor_id, {}).get("birthday", 0))


static func day_in_cycle(day: int) -> int:
	return (maxi(day, 1) - 1) % BIRTHDAY_CYCLE + 1


static func is_birthday_today(favor_id: String) -> bool:
	var b := birthday(favor_id)
	return b > 0 and day_in_cycle(GameClock.current_day) == b


## "Where is the NPC right now" per their schedule and the game clock.
static func current_activity(favor_id: String) -> String:
	var plan := schedule(favor_id)
	if plan == null:
		return ""
	return action_label(plan.action_at(GameClock.get_clock_hour()))


## Every item the profile has a non-neutral opinion about.
static func opinion_items(favor_id: String) -> Array:
	var ids := []
	var profile: Dictionary = PROFILES.get(favor_id, {})
	for r in REACTION_ORDER:
		if r != REACTION_NEUTRAL:
			ids.append_array(profile.get(r, []))
	return ids


## [discovered, total] over opinion_items() -- neutral items don't count.
static func discovery_progress(favor_id: String) -> Vector2i:
	var known := Favor.known_gifts(favor_id)
	var found := 0
	var items := opinion_items(favor_id)
	for id in items:
		if known.has(String(id)):
			found += 1
	return Vector2i(found, items.size())


static func is_fully_discovered(favor_id: String) -> bool:
	var p := discovery_progress(favor_id)
	return p.y > 0 and p.x >= p.y


## First loved item not yet discovered by gifting (&"" if none left) -- the hint.
static func undiscovered_loved(favor_id: String) -> StringName:
	var known := Favor.known_gifts(favor_id)
	for id: StringName in PROFILES.get(favor_id, {}).get(REACTION_LOVED, []):
		if not known.has(String(id)):
			return id
	return &""


## How `favor_id` feels about `item_id` (REACTION_NEUTRAL if not listed).
static func reaction(favor_id: String, item_id: StringName) -> StringName:
	var profile: Dictionary = PROFILES.get(favor_id, {})
	for r in REACTION_ORDER:
		if r != REACTION_NEUTRAL and item_id in profile.get(r, []):
			return r
	return REACTION_NEUTRAL


static func schedule(favor_id: String) -> NpcSchedule:
	match favor_id:
		"Passerby":
			return WorldNpcs.yellow_schedule()
		"Wanderer":
			return WorldNpcs.orange_schedule()
	return null


## The schedule as display lines, one per entry ("05:00  Tienda"). Entries that
## repeat the same place back to back are folded into the first one.
static func schedule_lines(favor_id: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var plan := schedule(favor_id)
	if plan == null:
		return lines
	var last := ""
	for entry: Array in plan.entries:
		var text := action_label(entry[1])
		if text == last:
			continue
		last = text
		lines.append("%s  %s" % [hour_label(float(entry[0])), text])
	return lines


static func action_label(action: Dictionary) -> String:
	if action.has("follow"):
		return "Te sigue"
	var area: String = action["spot"][0]
	return AREA_LABELS.get(area, area)


static func hour_label(hour: float) -> String:
	var h := int(hour)
	return "%02d:%02d" % [h, int(round((hour - h) * 60.0))]
