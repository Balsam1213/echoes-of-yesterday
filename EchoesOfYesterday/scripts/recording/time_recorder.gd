class_name TimeRecorder
extends Node
## 行动记录器(T3.1):R 开始/结束,60Hz 逐物理帧采样,满 30 秒自动结束(docs/02 §5)。
## 采样在 _physics_process 内进行——回放一致性的根基(NFR-02)。
## 作为 Player 子节点存在;仅保留最近一条已完成记录(02 §5.3,多记录为第 3 关需求)。

var recording: EchoRecording = null  # 最近一条已完成记录
var is_recording := false

var _buffer: EchoRecording = null
var _player: PlayerController
var _start_pos := Vector2.ZERO  # 本次记录的起点(记录完成回到原位,docs/13 §5.1)
var _pending_events: Array = []  # 本帧待写入的交互事件(Player.interacted → 采样帧落地,docs/15 §4)


func _ready() -> void:
	_player = get_parent() as PlayerController
	_player.interacted.connect(_on_player_interacted)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("record_toggle"):
		if is_recording:
			_stop()
		else:
			_start()
		return
	if is_recording:
		_sample()


func discard_buffer() -> void:
	## 丢弃未完成记录(通关静默取消时调用,E-09);不影响已完成记录
	if is_recording:
		is_recording = false
		_buffer = null
		_pending_events = []


func clear_all() -> void:
	## 关卡重置:未完成与已完成记录一并清除(docs/02 §8.2 第 1 步)
	is_recording = false
	_buffer = null
	recording = null
	_pending_events = []


func _start() -> void:
	## 记录区规则(docs/13 §5.1):只能从初始记录区开始;区外按 R 仅提示,不开始
	if not _player.in_recording_zone:
		GameEvents.notify_requested.emit(UIText.T_RECORD_ZONE)
		return
	_buffer = EchoRecording.new()
	_start_pos = _player.global_position
	is_recording = true
	_pending_events = []
	GameEvents.recording_started.emit()
	GameEvents.recording_progress.emit(0, EchoRecording.MAX_FRAMES)


func _stop() -> void:
	is_recording = false
	recording = _buffer
	_buffer = null
	_pending_events = []
	GameEvents.recording_stopped.emit(recording.duration())
	_player.reset_to(_start_pos)  # 记录完成回到原位;回声生成位置 = 记录起点,杜绝远端起录


func _on_player_interacted(target: Node2D) -> void:
	## 有效交互事件(docs/02 §5.2 events 字段,L5 起填充):存相对关卡根的节点路径,
	## 回声重放时经 current_scene 解析(echo_controller._replay_events)
	if not is_recording:
		return
	var scene := _player.get_tree().current_scene
	var target_path := str(target.get_path()) if scene == null else str(scene.get_path_to(target))
	_pending_events.append({"type": "interact", "target": target_path})


func _sample() -> void:
	if _buffer.frames.size() >= EchoRecording.MAX_FRAMES:
		_stop()  # 满 30 秒自动结束(E-03)
		return
	# 交互事件:PlayerController 在本物理帧触发的 interacted 先入队,随本帧采样一并落地
	_buffer.frames.append({
		"t": _buffer.frames.size(),
		"pos": _player.global_position,
		"dir": _player.direction,
		"anim": _player.anim_state,
		"events": _pending_events,
	})
	_pending_events = []
	GameEvents.recording_progress.emit(_buffer.frames.size(), EchoRecording.MAX_FRAMES)
