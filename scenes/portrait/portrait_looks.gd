class_name PortraitLooks
extends RefCounted
## What each character's dialogue portrait looks like: a hair style, an accessory and their
## palette ramps. Keyed by character id (favor id, or the Dialogic speaker). A key nobody has
## edited gets a stable default derived from its name. Saved to user://, shared by all saves.

const SAVE_PATH := "user://portrait_looks.cfg"
const ART := "res://assets/portraits/"
## Option lists. New art: add its name here and its files (see assets/portraits/README.md).
const HAIR := ["none"]
const ACCESSORY := ["none"]
const OPTIONS := {
	"hair": HAIR,
	"hair_color": ["pink", "red", "orange", "yellow", "olive", "green", "teal", "blue", "indigo", "purple", "wine", "gray"],
	"skin_color": ["orange", "wine", "yellow", "pink", "gray", "olive", "teal", "blue", "purple"],
	"accessory": ACCESSORY,
	"accessory_color": ["teal", "pink", "yellow", "green", "blue", "red", "gray"],
}


static func default_look(key: String) -> Dictionary:
	var seed_value := absi(hash(key))
	var look := {}
	for field: String in OPTIONS:
		var values: Array = OPTIONS[field]
		look[field] = values[seed_value % values.size()]
		seed_value /= 7
	look["hair"] = HAIR[0]
	look["accessory"] = ACCESSORY[0]
	return look


static func get_look(key: String) -> Dictionary:
	var look := default_look(key)
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		for field: String in OPTIONS:
			var value: String = str(file.get_value(key, field, look[field]))
			if value in OPTIONS[field]:
				look[field] = value
	return look


static func set_look(key: String, look: Dictionary) -> void:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)  # a missing file just starts empty
	for field: String in OPTIONS:
		file.set_value(key, field, look[field])
	file.save(SAVE_PATH)


## Path of a style's file; the "base" style uses the files in base/.
static func art(folder: String, style: String, file: String) -> String:
	if style == "base":
		return "%sbase/%s.png" % [ART, file]
	return "%s%s/%s/%s.png" % [ART, folder, style, file]
