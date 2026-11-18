class_name Build
## Which EDITION of The Library is running. One codebase, two exports
## (export_presets.cfg) -- no long-lived branches:
##
##   DEV      everything: devtools overlay (Q), tests, tools. Also what you get
##            running from the Godot editor.
##   RELEASE  what gets shared: tests/ and tools/ are excluded from the export
##            and the devtools overlay is disabled.
##
## Edition comes from the custom feature tag set per export preset
## (edition_dev / edition_release). An EXPORTED build with no tag falls back to
## RELEASE (the safe default -- never leak dev stuff by accident); the editor
## defaults to DEV. To try Release from the editor, launch with args after `--`:
##   --edition=release

enum Edition { DEV, RELEASE }

static var _edition := -1


static func edition() -> Edition:
	if _edition == -1:
		_edition = _detect()
	return _edition as Edition


static func is_dev() -> bool:
	return edition() == Edition.DEV


static func edition_name() -> String:
	return ["dev", "release"][edition()]


static func _detect() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--edition="):
			match arg.get_slice("=", 1).to_lower():
				"release":
					return Edition.RELEASE
				"dev":
					return Edition.DEV
	if OS.has_feature("edition_release"):
		return Edition.RELEASE
	if OS.has_feature("edition_dev"):
		return Edition.DEV
	# Untagged: editor = dev, any exported build = release (safe default).
	return Edition.DEV if OS.has_feature("editor") else Edition.RELEASE
