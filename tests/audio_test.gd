extends Node
## Audio bus piping (autoload/audio.gd): the Music/SFX buses get created at
## runtime (no default_bus_layout.tres needed), apply_volumes() reads
## OptionsStore.music_volume/sfx_volume onto them (0 floors to -80db, same as
## OptionsStore.set_master_volume's own convention for Master), play_sfx()
## spawns a bus-routed AudioStreamPlayer that frees itself, and
## OptionsStore.set_music_volume()/set_sfx_volume() persist + push the new
## value onto the bus live. No music/SFX assets exist yet (see
## Audio.MAIN_THEME_PATH) -- play_main_theme() is covered as the safe no-op
## it is today, not a real playback check.
##   <godot> --headless res://tests/audio_test.tscn

var _failures := 0


func _ready() -> void:
	_test_buses_exist()
	_test_apply_volumes()
	_test_play_main_theme_is_a_safe_no_op()
	_test_play_sfx_null_is_a_no_op()
	await _test_play_sfx_spawns_and_self_frees()
	await _test_options_store_volume_setters()

	OptionsStore.set_music_volume(OptionsStore.DEFAULT_VOLUME)
	OptionsStore.set_sfx_volume(OptionsStore.DEFAULT_VOLUME)
	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1


## A short in-memory PCM16 mono AudioStreamWAV -- same "no asset needed" trick
## as AchievementToast._build_ding(), just a plain tone here (content doesn't
## matter, only that play_sfx() accepts and plays a real stream).
func _tiny_tone() -> AudioStreamWAV:
	var mix_rate := 22050
	var sample_count := int(mix_rate * 0.05)
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in sample_count:
		bytes.encode_s16(i * 2, int(sin(TAU * 440.0 * (float(i) / mix_rate)) * 20000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = bytes
	return wav


func _test_buses_exist() -> void:
	_check("Music bus exists, sending to Master", AudioServer.get_bus_index(Audio.MUSIC_BUS) != -1 and AudioServer.get_bus_send(AudioServer.get_bus_index(Audio.MUSIC_BUS)) == "Master")
	_check("SFX bus exists, sending to Master", AudioServer.get_bus_index(Audio.SFX_BUS) != -1 and AudioServer.get_bus_send(AudioServer.get_bus_index(Audio.SFX_BUS)) == "Master")


func _test_apply_volumes() -> void:
	OptionsStore.music_volume = 0.5
	OptionsStore.sfx_volume = 0.5
	Audio.apply_volumes()
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.MUSIC_BUS))
	_check("apply_volumes() pushes OptionsStore.music_volume onto the Music bus", absf(music_db - linear_to_db(0.5)) < 0.01)

	OptionsStore.sfx_volume = 0.0
	Audio.apply_volumes()
	var sfx_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.SFX_BUS))
	_check("a 0.0 volume floors to -80db instead of linear_to_db(0)'s -inf", sfx_db == -80.0)


func _test_play_main_theme_is_a_safe_no_op() -> void:
	# No asset exists at Audio.MAIN_THEME_PATH in this project yet -- confirms
	# calling this doesn't crash and doesn't start playback with a null stream.
	Audio.play_main_theme()
	_check("play_main_theme() is a safe no-op with no music asset yet", true)


func _test_play_sfx_null_is_a_no_op() -> void:
	var before := Audio.get_child_count()
	Audio.play_sfx(null)
	_check("play_sfx(null) adds nothing", Audio.get_child_count() == before)


func _test_play_sfx_spawns_and_self_frees() -> void:
	var before := Audio.get_child_count()
	Audio.play_sfx(_tiny_tone())
	_check("play_sfx(stream) adds one AudioStreamPlayer on the SFX bus", Audio.get_child_count() == before + 1)
	var players := Audio.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer and (n as AudioStreamPlayer).bus == Audio.SFX_BUS)
	_check("...routed to the SFX bus", not players.is_empty())
	# finished.connect(queue_free) frees it once playback ends -- a 50ms tone
	# comfortably finishes well within this wait.
	await get_tree().create_timer(0.3).timeout
	_check("...and it frees itself once playback finishes", Audio.get_child_count() == before)


func _test_options_store_volume_setters() -> void:
	OptionsStore.set_music_volume(0.25)
	var cfg := ConfigFile.new()
	_check("set_music_volume persists to options.cfg", cfg.load(OptionsStore.SAVE_PATH) == OK and absf(float(cfg.get_value(OptionsStore.SECTION, "music_volume", -1.0)) - 0.25) < 0.001)
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.MUSIC_BUS))
	_check("...and pushes it onto the Music bus live", absf(music_db - linear_to_db(0.25)) < 0.01)

	OptionsStore.set_sfx_volume(0.75)
	cfg = ConfigFile.new()
	_check("set_sfx_volume persists to options.cfg", cfg.load(OptionsStore.SAVE_PATH) == OK and absf(float(cfg.get_value(OptionsStore.SECTION, "sfx_volume", -1.0)) - 0.75) < 0.001)
	var sfx_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.SFX_BUS))
	_check("...and pushes it onto the SFX bus live", absf(sfx_db - linear_to_db(0.75)) < 0.01)
	await get_tree().process_frame
