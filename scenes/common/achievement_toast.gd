class_name AchievementToast
extends CanvasLayer
## A brief "¡Logro desbloqueado!" notification -- same "shows for a few
## seconds then fades and is gone for good" treatment as this project's other
## onboarding popup (movement_hint.gd's "WASD para moverte..." hint), plus a
## short synthesized two-note "ding" (see _build_ding() -- a
## tone generated in code, not an audio asset, same placeholder-everything
## convention as this project's flat-color visuals; there IS no audio
## pipeline here yet to source a real one from).
##
## Spawned by Achievements.gd itself (see its _show_toast()) straight onto
## get_tree().root, not whatever screen/world happens to be current, so it
## shows above ANY of them -- including while MinigameLauncher has the whole
## tree paused, since an achievement can unlock mid-minigame (see
## process_mode below).

const VISIBLE_SECONDS := 3.0
const FADE_SECONDS := 0.5
const DING_MIX_RATE := 44100
const DING_DURATION := 0.35
## Vertical space claimed per toast already on screen -- multiple unlocks in
## quick succession (routine: clearing the last minigame reports BOTH that
## minigame's own achievement AND clear_all_minigames within the same
## frame -- see Achievements._on_unlocked()) stack downward instead of
## rendering on top of each other at the same spot.
const STACK_OFFSET := 56.0

## Built once and reused -- a short procedural tone never changes, no reason
## to resynthesize it on every single unlock.
static var _ding: AudioStreamWAV


func setup(achievement_name: String) -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_top += 24.0 + _stack_index() * STACK_OFFSET
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiKit.panel_stylebox(16.0))
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	box.add_child(UiKit.label("¡Logro desbloqueado!", 14, UiKit.ACCENT))
	box.add_child(UiKit.label(achievement_name, 20, UiKit.TEXT))

	_play_ding()
	_fade_out(panel)


## How many OTHER AchievementToasts are already showing (siblings on `root`,
## since _spawn_toast() adds this one there before calling setup()) -- this
## one's own stacking slot.
func _stack_index() -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	for sibling in get_parent().get_children():
		if sibling != self and sibling is AchievementToast:
			n += 1
	return n


func _play_ding() -> void:
	if _ding == null:
		_ding = _build_ding()
	var player := AudioStreamPlayer.new()
	player.stream = _ding
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## Two quick sine-wave notes (A5 then E6), each with an exponential decay
## envelope -- reads as a bright notification chime rather than a flat beep.
## Built as a plain in-memory AudioStreamWAV (PCM16 mono) so nothing needs an
## actual audio asset file.
func _build_ding() -> AudioStreamWAV:
	var sample_count := int(DING_MIX_RATE * DING_DURATION)
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in sample_count:
		var t := float(i) / DING_MIX_RATE
		var freq := 880.0 if t < 0.12 else 1318.5
		var envelope := exp(-t * 9.0)
		var sample := sin(TAU * freq * t) * envelope * 0.5
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = DING_MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _fade_out(panel: Control) -> void:
	await get_tree().create_timer(VISIBLE_SECONDS).timeout
	if not is_instance_valid(panel):
		return
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 0.0, FADE_SECONDS)
	await tween.finished
	queue_free()
