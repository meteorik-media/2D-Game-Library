extends Label
## The "WASD/Flechas para moverte..." control hint (bottom of Top-Down/
## Isometric): a one-time onboarding reminder, not a permanent HUD element --
## shows for VISIBLE_SECONDS then fades out and stays gone for the rest of
## the session.

const VISIBLE_SECONDS := 10.0
const FADE_SECONDS := 0.6


func _ready() -> void:
	Loc.bind(self, text)
	await get_tree().create_timer(VISIBLE_SECONDS).timeout
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	await tween.finished
	visible = false
