extends Node
## Quit-time cleanup for a Dialogic quirk that segfaults the process on exit
## (exit code 139, AFTER the game/tests already finished fine).
##
## A Dialogic Text event whose speaker has no matching .dch file ("Nobody:
## Hello.") builds a throw-away DialogicCharacter at runtime and registers it
## in the character directory (DialogicResourceUtil.register_runtime_resource()).
## That directory is a Dictionary shared with Engine metadata and
## ProjectSettings, both of which outlive the scripting server -- so the live
## script-instance Resource sitting in it gets freed after GDScript is already
## torn down. Dropping every non-path (i.e. runtime-registered) entry on the way
## out avoids it. The real fix is still to give every speaker a .dch file (see
## dialogic/characters/); this is the safety net for the ones that slip through.

const EXTENSIONS: Array[String] = ["dch", "dtl"]


func _exit_tree() -> void:
	for extension in EXTENSIONS:
		var directory: Dictionary = DialogicResourceUtil.get_directory(extension)
		for key in directory.keys():
			if not directory[key] is String:
				directory.erase(key)
		if Engine.has_meta(extension + "_directory"):
			Engine.remove_meta(extension + "_directory")
