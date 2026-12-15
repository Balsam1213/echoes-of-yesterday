extends SceneTree
## v0.6 表现回归。通过关卡的真实输入、机关入口和场景推进检查 HUD 与音频。

const AUDIO_SETTINGS := "user://audio.cfg"
const SAVE_PATH := "user://save.json"
const SELECT_SCENE := "res://scenes/ui/LevelSelect.tscn"

var _files: Dictionary[String, PackedByteArray] = {}
var _fails := 0
var _hud_echo := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_backup(AUDIO_SETTINGS)
	_backup(SAVE_PATH)
	var fixture := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	fixture.store_string('{"unlocked_levels":[1,2,3,4,5,6,7]}')
	fixture.close()
	var save := root.get_node("SaveManager")
	save.load_save()
	root.get_node("GameEvents").echo_playback_progress.connect(_on_playback_progress)

	await _load_level(3)
	await _test_timeline()
	await _test_volume()
	await _load_level(8)
	await _test_finale()

	_restore(AUDIO_SETTINGS)
	_restore(SAVE_PATH)
	root.get_node("AudioManager")._load_settings()
	save.load_save()
	print("REGRESSION V0.6 RESULT: ", "ALL PASS" if _fails == 0 else "%d FAILS" % _fails)
	quit(0 if _fails == 0 else 1)


func _test_timeline() -> void:
	var caption: Label = _ui("%TimelineCaption")
	var bar: ProgressBar = _ui("%Timeline")
	var player := current_scene.get_node("%Player")
	var player_sprite: AnimatedSprite2D = player.get_node("%Sprite")
	var audio := root.get_node("AudioManager")
	for direction in ["down", "up", "left", "right"]:
		var frames := player_sprite.sprite_frames
		_check("four-way artwork " + direction, frames.get_frame_count("idle_" + direction) == 2
			and frames.get_frame_count("walk_" + direction) == 4 and frames.get_frame_count("interact_" + direction) == 2)
	_check("initial HUD is clear and lab ambience loops", not caption.visible and audio._ambience.playing
		and audio._ambience.stream.loop)

	await _tap("record_toggle")
	await _frames(6)
	_check("recording tracks sampled frames", caption.text.begins_with("正在记录")
		and bar.value == player.recorder._buffer.frames.size() and bar.max_value == 1800.0)
	_check("record start cue", _has_clip("sfx_record_start.wav"))
	await _frames(130)
	Input.action_press("move_left")
	await _frames(4)
	Input.action_release("move_left")
	await _frames(2)
	_check("player uses movement facing in idle", player_sprite.animation == &"idle_left")
	await _tap("record_toggle")
	_check("finished recording is ready", caption.visible and caption.text.begins_with("记录就绪")
		and not bar.visible and _has_clip("sfx_record_stop.wav"))
	await _tap("play_echo")
	var old_id := _hud_echo
	var old_echo: Node = get_first_node_in_group("echo")
	_check("first echo starts playing", old_id != 0 and bar.visible and caption.text.begins_with("回声回放"))

	await _tap("record_toggle")
	await _frames(20)
	_check("recording takes precedence over an earlier playback", caption.text.begins_with("正在记录"))
	await _tap("record_toggle")
	_check("stopping recording restores active playback", _hud_echo == old_id and caption.text.begins_with("回声回放"))
	await _tap("play_echo")
	var new_id := _hud_echo
	_check("latest playing echo is tracked", new_id != 0 and new_id != old_id and bar.max_value < 30)
	await _frames(30)
	_check("finishing newest echo restores earlier playback", _hud_echo == old_id and bar.max_value > 130)
	await _tap("play_echo")
	_check("third echo takes over progress", _hud_echo != old_id and _hud_echo != new_id)
	await _tap("delete_echo")
	_check("deleting newest echo restores earlier playback", _hud_echo == old_id and bar.max_value > 130)

	_pause_key()
	var remaining := bar.value
	await _frames(8)
	_check("pause freezes replay progress", paused and bar.value == remaining)
	_pause_key()
	for i in 150:
		if not old_echo.playing:
			break
		await physics_frame
	var echo_sprite: AnimatedSprite2D = old_echo.get_node("%Sprite")
	_check("echo parks facing its final recorded direction", not old_echo.playing
		and echo_sprite.animation == &"idle_left" and echo_sprite.sprite_frames == player_sprite.sprite_frames)
	_check("HUD returns to recording-ready after playback", _hud_echo == 0 and caption.text.begins_with("记录就绪"))
	await _tap("record_toggle")
	await _tap("reset_room")
	_check("Backspace clears recording, echoes and HUD", not player.recorder.is_recording
		and not caption.visible and not bar.visible and get_nodes_in_group("echo").is_empty())


func _test_volume() -> void:
	var audio := root.get_node("AudioManager")
	_pause_key()
	_ui("%EffectsVolume").value = 0.0
	_ui("%AmbienceVolume").value = 37.0
	var config := ConfigFile.new()
	var stored := config.load(AUDIO_SETTINGS) == OK
	_check("pause menu stores two independent audio volumes", stored
		and config.get_value("volume", "effects", -1) == 0
		and config.get_value("volume", "ambience", -1) == 37)
	_check("muting effects leaves ambience on", AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Effects"))
		and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience")))
	audio._load_settings()
	_check("stored volumes reload", audio.effects_volume == 0 and audio.ambience_volume == 37)
	_ui("%EffectsVolume").value = 80.0
	_pause_key()


func _test_finale() -> void:
	var power: Label = _ui("%PowerCountdown")
	var clock: Label = _ui("%TimeLockCountdown")
	var player := current_scene.get_node("%Player")
	var core := current_scene.get_node("%Core")
	var lock := current_scene.get_node("%TimeLock")
	var audio := root.get_node("AudioManager")
	_check("environment setting survives next level", _ui("%AmbienceVolume").value == 37 and audio._ambience.playing)

	core.toggle()
	lock._on_body_entered(player)
	_check("finale shows independent starting clocks", power.visible and clock.visible
		and power.text == "断电 10 秒" and clock.text == "时间锁 10 秒")
	await _frames(75)
	_check("clocks follow the mechanism timers", power.text == "断电 9 秒" and clock.text == "时间锁 9 秒")
	_pause_key()
	await _frames(75)
	_check("both clocks freeze on pause", paused and power.text == "断电 9 秒" and clock.text == "时间锁 9 秒")
	_pause_key()
	core.toggle()
	_check("restoring power clears only blackout clock", not power.visible and clock.visible)
	_pause_key()
	_ui("%BtnRestart").pressed.emit()
	_check("pause-menu restart clears clocks and short sounds", not paused and not power.visible and not clock.visible
		and not _has_clip("sfx_core_on.wav", true) and audio._ambience.playing)
	core.toggle()
	lock._on_body_entered(player)
	await _frames(615)
	_check("real expiry clears both clocks and restores core", not power.visible and not clock.visible and core.is_on)

	var completion := {"finished": false}
	audio._completion.finished.connect(func() -> void: completion.finished = true, CONNECT_ONE_SHOT)
	current_scene.get_node("%ExitArea").player_entered.emit()
	for i in 45:
		if audio._completion.playing or completion.finished:
			break
		await physics_frame
	_check("completion plays while the world is frozen",
		paused and (audio._completion.playing or completion.finished))
	await create_timer(1.3).timeout
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await scene_changed
	_check("campaign completion enters level select and clears audio",
		current_scene.scene_file_path == SELECT_SCENE and not audio._ambience.playing and not audio._completion.playing)
	_check("v0.5 progress is retained and the final level is saved",
		root.get_node("SaveManager").unlocked_levels == [1, 2, 3, 4, 5, 6, 7, 8])


func _on_playback_progress(id: int, _played: int, _total: int) -> void:
	_hud_echo = id


func _load_level(id: int) -> void:
	change_scene_to_file("res://scenes/levels/Level_%02d.tscn" % id)
	await scene_changed


func _ui(path: String) -> Node:
	return current_scene.get_node("UI").get_node(path)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _pause_key() -> void:
	var event := InputEventAction.new()
	event.action = &"pause"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = InputEventAction.new()
	event.action = &"pause"
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _has_clip(name: String, playing_only := false) -> bool:
	for player: AudioStreamPlayer in root.get_node("AudioManager").get_children():
		if (player.playing or not playing_only) and player.stream != null and player.stream.resource_path.ends_with(name):
			return true
	return false


func _backup(path: String) -> void:
	if FileAccess.file_exists(path):
		_files[path] = FileAccess.get_file_as_bytes(path)


func _restore(path: String) -> void:
	if _files.has(path):
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(_files[path])
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _check(label: String, passed: bool) -> void:
	print("PASS " if passed else "FAIL ", label)
	if not passed:
		_fails += 1
