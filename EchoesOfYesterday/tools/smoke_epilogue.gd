extends SceneTree
## 尾声标准解和密封审计，可用 -- 9 单独验证首关灰盒。

const SAVE_PATH := "user://save.json"
const SELECT_SCENE := "res://scenes/ui/LevelSelect.tscn"
const DIRECTIONS := [&"move_left", &"move_right", &"move_up", &"move_down"]
const NEIGHBORS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]

var _failed := false
var _player: Node2D
var _floor: TileMapLayer
var _door: StaticBody2D
var _spawn: Vector2i
var _backup: PackedByteArray
var _had_save := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_had_save = FileAccess.file_exists(SAVE_PATH)
	if _had_save:
		_backup = FileAccess.get_file_as_bytes(SAVE_PATH)
	_check_campaign_resources()
	var save := root.get_node("SaveManager")
	save.unlocked_levels.assign(range(1, 8))
	await _load_scene(SELECT_SCENE)
	_check("chapter 3 must be cleared before the epilogue", _menu_state([true, true, true]))
	var menu := current_scene.get_node("Center/VBox") as Control
	_check("both level-select columns and help fit the viewport", root.get_visible_rect().encloses(menu.get_global_rect()))
	save.unlocked_levels.append(8)
	save.save()
	save.load_save()
	await _load_scene(SELECT_SCENE)
	_check("old save with level 8 cleared unlocks level 9 only", _menu_state([false, true, true]))
	current_scene.get_node("%EpilogueButtons").get_child(0).pressed.emit()
	await scene_changed
	if _check("level select opens level 9", current_scene.name == &"Level_09"):
		await _level_09()
	if not _failed and OS.get_cmdline_user_args().is_empty():
		await _level_10()
		if not _failed:
			await _level_11()
	_finish()


func _check_campaign_resources() -> void:
	var echo: Node = (load("res://scenes/echo/Echo.tscn") as PackedScene).instantiate()
	var sprite_frames: SpriteFrames = echo.get_node("Sprite").sprite_frames
	var audio := root.get_node("AudioManager")
	_check("shared audio has campaign and epilogue cues",
		audio._sounds.has(&"record_start") and audio._sounds.has(&"echo_dissolve")
		and audio._sounds.has(&"core_on") and audio._sounds.has(&"echo_wait") and audio._sounds.has(&"echo_release"))
	for id in range(1, 9):
		var level: Node = (load("res://scenes/levels/Level_%02d.tscn" % id) as PackedScene).instantiate()
		var sprite: AnimatedSprite2D = level.get_node("YSorted/Player/Sprite")
		var manager := level.get_node("EchoManager")
		_check("level %d uses the shared character, echo manager and pause UI" % id,
			sprite.sprite_frames == sprite_frames and sprite_frames.has_animation(&"interact_left")
			and manager.get_script().resource_path.ends_with("echo_manager.gd")
			and level.get_node("UI").scene_file_path == "res://scenes/ui/UI.tscn")
		level.free()
	echo.free()


func _level_09() -> void:
	await _bind_level()
	_check("level 9 closed exit is sealed", not _reachable(Vector2i(7, 1)))
	_check("west goal requires passing through the station tile", not _reachable(Vector2i(2, 1), [Vector2i(2, 4)]))
	await _route([Vector2i(7, 6), Vector2i(7, 4)])
	await _frames(4)
	await _route([Vector2i(7, 6), _spawn])
	await _record_and_launch([Vector2i(2, 1)])
	var pad := current_scene.get_node("%WaitA")
	if not await _until(func() -> bool: return pad.waiting_count() == 1, "level 9 empty press leaves echo waiting"):
		return
	var echo := get_first_node_in_group("echo")
	var frame: int = echo.frame_index
	var still: Vector2 = echo.position
	var hud := current_scene.get_node("%UI")
	var caption: Label = hud.get_node("%TimelineCaption")
	var bar: ProgressBar = hud.get_node("%Timeline")
	var remaining := bar.value
	await _frames(15)
	_check("waiting freezes position, frames and HUD progress", echo.frame_index == frame and echo.position == still
		and bar.value == remaining and caption.text.begins_with("等待放行") and remaining > 0.0)
	_check("waiting uses the shared directional idle animation",
		String(echo.get_node("%Sprite").animation).begins_with("idle_")
		and echo.get_node("%Sprite").sprite_frames == _player.get_node("%Sprite").sprite_frames)
	await _tap(&"delete_echo")
	_check("deleting the waiting echo frees pad and slot", pad.waiting_count() == 0 and get_nodes_in_group("echo").is_empty())
	await _tap(&"play_echo")
	if not await _until(func() -> bool: return pad.waiting_count() == 1, "saved route can be replayed after deletion"):
		return
	await _tap(&"reset_room")
	_check("room reset clears the station, record and waiting HUD",
		pad.waiting_count() == 0 and _player.recorder.recording == null and not caption.visible)

	await _record_and_launch([Vector2i(2, 1)])
	if not await _until(func() -> bool: return pad.waiting_count() == 1, "level 9 station ready"):
		return
	await _route([Vector2i(7, 6), Vector2i(7, 4)])
	if not await _until(_door.is_open, "level 9 player releases echo and opens door"):
		return
	await _frames(2)  # 门在物理帧之间更新碰撞体
	_check("level 9 exit is reachable with gate open", _reachable(Vector2i(7, 1)))
	await _route([Vector2i(7, 1)])
	if OS.get_cmdline_user_args().is_empty():
		await _advance("Level_10")
	else:
		_check("level 9 reaches its exit and points to the next level",
			paused and current_scene.next_scene.ends_with("Level_10.tscn"))


func _level_10() -> void:
	await _bind_level()
	_check("level 10 closed exit is sealed", not _reachable(Vector2i(6, 1)))
	var a := current_scene.get_node("%WaitA")
	var b := current_scene.get_node("%WaitB")
	await _record_and_launch([Vector2i(10, 8), Vector2i(10, 1)])
	if not await _until(func() -> bool: return b.waiting_count() == 1, "level 10 B waits first"):
		return

	await _route([Vector2i(3, 8), Vector2i(3, 4)])
	_check("player cannot activate the echo-only release plate", b.waiting_count() == 1)
	await _route([Vector2i(3, 8), _spawn])
	await _record_and_launch([Vector2i(3, 8), Vector2i(3, 1)])
	if not await _until(func() -> bool: return a.waiting_count() == 1, "level 10 A waits without freeing B"):
		return
	_check("recording the A route did not release B", b.waiting_count() == 1)
	await _route([Vector2i(6, 5)])
	if not await _until(_door.is_open, "level 10 player releases A, A releases B, and both hold the exit"):
		return
	await _frames(2)
	_check("level 10 exit opens after both goals", _reachable(Vector2i(6, 1)))
	await _route([Vector2i(6, 1)])
	await _advance("Level_11")


func _level_11() -> void:
	await _bind_level()
	_check("level 11 closed exit is sealed", not _reachable(Vector2i(8, 1)))
	for lane: Vector2i in [Vector2i(4, 2), Vector2i(13, 2)]:
		_check("level 11 mandatory station on lane %s" % lane, _reachable(lane)
			and not _reachable(lane, [Vector2i(lane.x, 9)]))
	var a := current_scene.get_node("%WaitA")
	var b := current_scene.get_node("%WaitB")
	var c := current_scene.get_node("%WaitC")
	await _record_and_launch([Vector2i(4, 11), Vector2i(4, 2)])
	await _record_and_launch([Vector2i(13, 11), Vector2i(13, 2)])
	var center_route := [Vector2i(8, 3), Vector2i(10, 3)]
	await _record_and_launch(center_route)
	if not await _until(func() -> bool: return a.waiting_count() + b.waiting_count() + c.waiting_count() == 3,
			"level 11 all three echoes wait south of the field"):
		return
	await _route([Vector2i(8, 3), Vector2i(7, 3)])
	if not await _until(func() -> bool: return c.waiting_count() == 0, "level 11 the northern player plate releases C"):
		return
	await _route([Vector2i(8, 3), Vector2i(8, 6)])
	var manager := current_scene.get_node("%EchoManager")
	if not await _until(func() -> bool: return manager.echo_count() == 2, "level 11 entering the shared field early dissolves C"):
		return
	_check("early crossing preserves A and B at their stations", a.waiting_count() == 1 and b.waiting_count() == 1)
	await _route([_spawn])
	await _tap(&"play_echo")
	if not await _until(func() -> bool: return c.waiting_count() == 1, "level 11 C can be replaced without rerecording A or B"):
		return
	await _route([Vector2i(8, 3), Vector2i(7, 3)])
	if not await _until(_door.is_open, "level 11 C releases both wings, and three echoes park on all goals"):
		return
	await _frames(2)
	_check("level 11 final exit opens after three goals", _reachable(Vector2i(8, 1)))
	await _route([Vector2i(8, 3), Vector2i(8, 1)])
	await _advance("LevelSelect")
	_check("finished epilogue levels remain available", current_scene.scene_file_path == SELECT_SCENE
		and _menu_state([false, false, false]) and root.get_node("SaveManager").is_level_unlocked(11))


func _record_and_launch(route: Array) -> void:
	await _tap(&"record_toggle")
	await _route(route)
	await _frames(6)
	await _tap(&"record_toggle")
	_check("recording returns to starting cell", _player.global_position.distance_to(_floor.map_to_local(_spawn)) <= 4.0)
	await _tap(&"play_echo")


func _bind_level() -> void:
	await _frames(3)
	_player = current_scene.get_node("%Player")
	_floor = current_scene.get_node("Floor")
	_door = current_scene.get_node("%SecurityDoor")
	_spawn = _floor.local_to_map(_player.position)
	var sprite: AnimatedSprite2D = _player.get_node("%Sprite")
	var audio := root.get_node("AudioManager")
	_check("shared v0.6 character and audio in %s" % current_scene.name,
		sprite.sprite_frames.resource_path.ends_with("researcher_frames.tres") and audio._ambience.playing)
	var echo_label: Label = current_scene.get_node("%UI").get_node("%EchoLabel")
	_check("initial HUD shows this level's echo cap",
		echo_label.text.count("○") == current_scene.level_id - 8)


func _route(stops: Array) -> void:
	var cell := _floor.local_to_map(_player.position)
	for stop: Vector2i in stops:
		while cell != stop and not _failed:
			if cell.x != stop.x:
				cell.x += signi(stop.x - cell.x)
			else:
				cell.y += signi(stop.y - cell.y)
			await _walk_cell(cell)
	await _frames(3)


func _walk_cell(cell: Vector2i) -> void:
	var expected := _floor.map_to_local(cell)
	for i in 100:
		var offset := expected - _player.position
		if paused or (absf(offset.x) <= 3.0 and absf(offset.y) <= 3.0):
			break
		_axis(offset.x, DIRECTIONS[0], DIRECTIONS[1])
		_axis(offset.y, DIRECTIONS[2], DIRECTIONS[3])
		await physics_frame
	for action in DIRECTIONS:
		Input.action_release(action)
	var reached := paused or _player.position.distance_to(expected) <= 4.5
	if not reached:
		_check("route reaches %s from %s" % [cell, _player.position], false)


func _axis(offset: float, negative: StringName, positive: StringName) -> void:
	if offset < -3.0:
		Input.action_release(positive)
		Input.action_press(negative)
	elif offset > 3.0:
		Input.action_release(negative)
		Input.action_press(positive)
	else:
		Input.action_release(negative)
		Input.action_release(positive)


func _reachable(target: Vector2i, blocked: Array = []) -> bool:
	var probe := PhysicsShapeQueryParameters2D.new()
	var foot := CircleShape2D.new()
	foot.radius = 6.0
	probe.shape = foot
	probe.collision_mask = 1
	var space := _player.get_world_2d().direct_space_state
	var bounds := _floor.get_used_rect()
	var visited := {_spawn: true}
	var queue: Array[Vector2i] = [_spawn]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if cell == target:
			return true
		for delta in NEIGHBORS:
			var next := cell + delta
			if visited.has(next) or not bounds.has_point(next) or next in blocked:
				continue
			var free := true
			var from := _floor.map_to_local(cell)
			var to := _floor.map_to_local(next)
			for step in range(1, 9):
				var point := from.lerp(to, step / 8.0)
				probe.transform = Transform2D(0.0, point + Vector2(0, -6))
				if _floor.local_to_map(point) in blocked or not space.intersect_shape(probe, 1).is_empty():
					free = false
					break
			if free:
				visited[next] = true
				queue.append(next)
	return false


func _advance(expected: String) -> void:
	if not _check("completed level freezes gameplay", paused):
		return
	var hud := current_scene.get_node("%UI")
	while Time.get_ticks_msec() < hud._complete_ready_at:
		await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_ENTER
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await _until(func() -> bool: return current_scene != null and current_scene.name == expected,
		"completion advances to " + expected)


func _menu_state(disabled: Array) -> bool:
	var buttons := current_scene.get_node("%EpilogueButtons")
	if buttons.get_child_count() != disabled.size():
		return false
	for index in disabled.size():
		if buttons.get_child(index).disabled != disabled[index]:
			return false
	return true


func _load_scene(path: String) -> void:
	change_scene_to_file(path)
	await scene_changed


func _until(condition: Callable, message: String) -> bool:
	for i in 380:
		if condition.call():
			return _check(message, true)
		await physics_frame
	return _check(message, false)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _check(message: String, ok: bool) -> bool:
	print("PASS " if ok else "FAIL ", message)
	_failed = _failed or not ok
	return ok


func _finish() -> void:
	if _had_save:
		var save := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		save.store_buffer(_backup)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	print("EPILOGUE RESULT: ", "FAIL" if _failed else "ALL PASS")
	quit(1 if _failed else 0)
