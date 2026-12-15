class_name EchoController
extends CharacterBody2D
## 时间回声(T3.2/T3.3):逐物理帧重演记录数据,播完停留在末帧并保留机关触发能力(docs/02 §6)。
## 位置由记录数据直接赋值,不做物理移动解算——记录数据本身来自合法位置(02 §6)。

signal playback_finished(echo: EchoController)
signal frame_played(echo: EchoController)
signal waiting_changed(echo: EchoController)

static var _next_id := 1

var echo_id := 0
var recording: EchoRecording
var frame_index := 0
var playing := true
var waiting_since := -1

## 调试(T3.5):回放结束打印最大位置误差(轨迹线由 EchoManager 画在世界空间)
@export var debug_trajectory := false

@onready var _sprite: ResearcherSprite = %Sprite

var _max_error := 0.0
var _direction := Vector2.DOWN
var _resume_frame := 0


func setup(rec: EchoRecording) -> void:
	recording = rec
	echo_id = EchoController._next_id
	EchoController._next_id += 1


func _ready() -> void:
	add_to_group("echo")
	add_to_group("echo_trigger")
	if recording != null and not recording.frames.is_empty():
		var first_frame := recording.frames[0]
		_direction = first_frame.get("dir", Vector2.DOWN)
		_sprite.show_pose(first_frame["anim"], _direction)


func _physics_process(_delta: float) -> void:
	if recording == null or not playing or waiting_since >= 0:
		return
	if Engine.get_physics_frames() < _resume_frame:
		return
	if frame_index >= recording.frames.size():
		_finish()
		return
	var f: Dictionary = recording.frames[frame_index]
	global_position = f["pos"]
	_direction = f.get("dir", _direction)
	_sprite.show_pose(f["anim"], _direction)
	_replay_events(f)
	if debug_trajectory:
		var err: float = global_position.distance_to(f["pos"])
		_max_error = maxf(_max_error, err)
	frame_index += 1
	frame_played.emit(self)


func wait_for_release() -> bool:
	if not playing or waiting_since >= 0 or frame_index >= recording.frames.size():
		return false
	waiting_since = Engine.get_physics_frames()
	_sprite.show_pose("idle", _direction)
	waiting_changed.emit(self)
	return true


func release_waiting() -> bool:
	var tick := Engine.get_physics_frames()
	if not playing or waiting_since < 0 or waiting_since >= tick:
		return false
	waiting_since = -1
	_resume_frame = tick + 1
	waiting_changed.emit(self)
	return true


## 交互事件重放(docs/15 §4,E-52):同帧、同目标、同效果——回放一致性核心口径之一。
## 目标按记录时相对关卡根的路径解析;缺失则跳过并告警,不中断回放(旧记录 events 为空,天然兼容)。
func _replay_events(f: Dictionary) -> void:
	var events: Array = f.get("events", [])
	for ev in events:
		var target_path := str(ev.get("target", ""))
		var target := get_tree().current_scene.get_node_or_null(NodePath(target_path))
		if target != null and target.has_method("toggle"):
			target.call("toggle")
		else:
			push_warning("echo %d: interact target missing: %s" % [echo_id, target_path])


func _finish() -> void:
	playing = false
	_sprite.show_pose("idle", _direction)
	if debug_trajectory:
		print("echo %d replay done: %d frames, max_pos_err=%.3f px" % [echo_id, recording.frames.size(), _max_error])
	playback_finished.emit(self)
