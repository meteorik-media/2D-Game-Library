extends Node2D
## Bundles the dev/atmosphere systems any room can just instance: day/night
## ambient lighting + vignette, the Q devtools grid overlay, an always-on
## clock readout (with devtools-only time controls), and the shared Pausa/
## Inventario/Keybinds/Opciones menu (see scenes/screens/pause_menu.gd,
## which owns its own ESC/E toggling).


func _ready() -> void:
	# After the whole room has finished its own _ready(): restores a loaded save if one
	# is pending (see SaveStore), otherwise just marks a fresh world session.
	SaveStore.apply_pending.call_deferred(get_parent())
