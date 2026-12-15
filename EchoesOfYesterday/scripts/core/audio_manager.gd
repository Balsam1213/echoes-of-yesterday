extends Node

const SETTINGS_PATH := "user://audio.cfg"
const EFFECTS_BUS := &"Effects"
const AMBIENCE_BUS := &"Ambience"
const EFFECTS_DEFAULT := 80
const AMBIENCE_DEFAULT := 55
const EFFECT_VOICES := 8
const AUDIO_DIRECTORY := "res://assets/audio/"
const EFFECTS := [
	&"record_start", &"record_stop", &"echo_spawn", &"echo_dissolve", &"switch_on",
	&"door_open", &"core_on", &"core_off", &"time_lock_tick", &"echo_wait", &"echo_release",
]
const MECHANISM_SOUNDS := {
	GameEvents.MechanismCue.SWITCH_ON: &"switch_on",
	GameEvents.MechanismCue.DOOR_OPEN: &"door_open",
	GameEvents.MechanismCue.CORE_ON: &"core_on",
	GameEvents.MechanismCue.CORE_OFF: &"core_off",
	GameEvents.MechanismCue.ECHO_WAIT: &"echo_wait",
	GameEvents.MechanismCue.ECHO_RELEASE: &"echo_release",
}

var effects_volume := EFFECTS_DEFAULT
var ambience_volume := AMBIENCE_DEFAULT
var _sounds: Dictionary[StringName, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer
var _completion: AudioStreamPlayer
var _in_level := false
var _resetting := false
var _last_dissolve_tick := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cue: StringName in EFFECTS:
		_sounds[cue] = load(AUDIO_DIRECTORY + "sfx_%s.wav" % cue)
	for i in EFFECT_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = EFFECTS_BUS
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice)
		_voices.append(voice)

	_completion = AudioStreamPlayer.new()
	_completion.bus = EFFECTS_BUS
	_completion.stream = load(AUDIO_DIRECTORY + "sfx_level_complete.wav")
	add_child(_completion)

	_ambience = AudioStreamPlayer.new()
	_ambience.bus = AMBIENCE_BUS
	var loop := load(AUDIO_DIRECTORY + "lab_ambience.ogg") as AudioStreamOggVorbis
	loop.loop = true
	_ambience.stream = loop
	add_child(_ambience)
	_load_settings()

	GameEvents.level_started.connect(_on_level_started)
	GameEvents.level_left.connect(_on_level_left)
	GameEvents.room_resetting.connect(_on_room_resetting)
	GameEvents.level_completed.connect(_on_level_completed)
	GameEvents.recording_started.connect(_play_effect.bind(&"record_start"))
	GameEvents.recording_stopped.connect(_on_recording_stopped)
	GameEvents.echo_spawned.connect(_on_echo_spawned)
	GameEvents.echo_dissolved.connect(_on_echo_dissolved)
	GameEvents.mechanism_cue.connect(_on_mechanism_cue)
	GameEvents.time_lock_countdown.connect(_on_time_lock_countdown)
	get_tree().scene_changed.connect(_on_scene_changed)


func set_effects_volume(value: float) -> void:
	effects_volume = clampi(roundi(value), 0, 100)
	_apply_volume(EFFECTS_BUS, effects_volume)
	_save_settings()


func set_ambience_volume(value: float) -> void:
	ambience_volume = clampi(roundi(value), 0, 100)
	_apply_volume(AMBIENCE_BUS, ambience_volume)
	_save_settings()


func _load_settings() -> void:
	effects_volume = EFFECTS_DEFAULT
	ambience_volume = AMBIENCE_DEFAULT
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		effects_volume = clampi(int(config.get_value("volume", "effects", EFFECTS_DEFAULT)), 0, 100)
		ambience_volume = clampi(int(config.get_value("volume", "ambience", AMBIENCE_DEFAULT)), 0, 100)
	_apply_volume(EFFECTS_BUS, effects_volume)
	_apply_volume(AMBIENCE_BUS, ambience_volume)


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("volume", "effects", effects_volume)
	config.set_value("volume", "ambience", ambience_volume)
	if config.save(SETTINGS_PATH) != OK:
		push_warning("无法保存音量设置")


func _apply_volume(bus_name: StringName, percent: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(bus, percent == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(percent / 100.0, 0.001)))


func _on_level_started(_id: int) -> void:
	_in_level = DisplayServer.get_name() != "headless"
	if _in_level and not _ambience.playing:
		_ambience.play()


func _on_level_left() -> void:
	_in_level = false
	_stop_effects()


func _exit_tree() -> void:
	_ambience.stop()
	_stop_effects()


func _on_scene_changed() -> void:
	if not _in_level:
		_ambience.stop()


func _on_room_resetting(active: bool) -> void:
	_resetting = active
	if active:
		_stop_effects()


func _on_level_completed(_id: int) -> void:
	_stop_effects()
	if _in_level:
		_completion.play()


func _on_recording_stopped(duration: float) -> void:
	if duration > 0.0:
		_play_effect(&"record_stop")


func _on_echo_spawned(_id: int) -> void:
	_play_effect(&"echo_spawn")


func _on_echo_dissolved(_id: int, _cause: GameEvents.DissolveCause) -> void:
	var tick := Engine.get_physics_frames()
	if tick != _last_dissolve_tick:
		_last_dissolve_tick = tick
		_play_effect(&"echo_dissolve")


func _on_mechanism_cue(cue: GameEvents.MechanismCue) -> void:
	_play_effect(MECHANISM_SOUNDS[cue])


func _on_time_lock_countdown(seconds: int) -> void:
	if seconds >= 1 and seconds <= 3:
		_play_effect(&"time_lock_tick")


func _play_effect(cue: StringName) -> void:
	if not _in_level or _resetting or get_tree().paused:
		return
	for voice in _voices:
		if not voice.playing:
			voice.stream = _sounds[cue]
			voice.play()
			return


func _stop_effects() -> void:
	for voice in _voices:
		voice.stop()
	_completion.stop()
