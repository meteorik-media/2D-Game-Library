extends Node
## Background music + SFX plumbing: the "two runtime-created buses, no
## default_bus_layout.tres needed" shape, so
## no music/SFX asset needs to exist for this to be wired correctly.
##
## No music or sound-effect assets exist in The Library yet -- this is just
## the piping, ready for whenever they land: drop a
## file at MAIN_THEME_PATH and play_main_theme() starts working with zero
## other changes, and any future one-shot effect only needs play_sfx(stream).
##
## Volumes live on OptionsStore (music_volume / sfx_volume, linear 0..1,
## persisted) -- same split OptionsStore already has for master_volume vs the
## Master bus. This node just applies them to the Music/SFX buses.

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const MAIN_THEME_PATH := "res://assets/music/main_theme.ogg"

var _music_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)
	# ResourceLoader.exists() first, not just load()-and-check-null: load()ing a
	# path with nothing there logs a Godot engine error to the console on every
	# single boot (noisy in every test run) instead of just returning null quietly.
	if ResourceLoader.exists(MAIN_THEME_PATH):
		_music_player.stream = _looped(load(MAIN_THEME_PATH) as AudioStream)
	else:
		push_warning("Audio: %s not added yet -- running without music" % MAIN_THEME_PATH)
	apply_volumes()


## Idempotent -- safe to call from every screen that wants the theme going.
## A no-op today (no stream loaded), starts working the moment MAIN_THEME_PATH exists.
func play_main_theme() -> void:
	if _music_player.stream != null and not _music_player.playing:
		_music_player.play()


func stop_main_theme() -> void:
	_music_player.stop()


## One-shot effect on the SFX bus; frees itself when done. No SFX assets exist
## yet -- this is the hook for when they do (see AchievementToast's own
## synthesized ding for the one sound this project generates in code instead
## of loading an asset, unrelated to this bus).
func play_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = SFX_BUS
	p.stream = stream
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Re-reads OptionsStore.music_volume / sfx_volume (linear 0..1) onto the buses.
func apply_volumes() -> void:
	_set_bus_linear(MUSIC_BUS, OptionsStore.music_volume)
	_set_bus_linear(SFX_BUS, OptionsStore.sfx_volume)


func _set_bus_linear(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(idx, linear_to_db(v) if v > 0.0 else -80.0)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


## WAVs have no loop info unless the import set it; force forward-loop over the
## whole clip. Duplicated so the shared imported resource isn't mutated.
func _looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		var stride := (2 if wav.stereo else 1) * (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / stride
		return wav
	return stream
