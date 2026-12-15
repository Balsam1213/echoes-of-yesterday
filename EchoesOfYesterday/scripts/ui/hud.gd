extends CanvasLayer
## HUD/教学提示/通关界面(T4.5/T4.7/T4.3 展示层)。文案唯一来源 ui_text.gd(docs/05 §6)。
## 状态来源:GameEvents 总线;本层不直接引用关卡节点。

const COMPLETE_INPUT_DELAY := 1.2  # 通关界面静置秒数:期间吞掉全部输入,防止移动键误触重玩
const RECORD_COLOR := Color(0.957, 0.827, 0.369, 1.0)
const REPLAY_COLOR := Color(0.271, 0.851, 0.949, 1.0)

var _recording := false
var _recording_ready := false
var _playback_total := 0
var _played_frames := 0
var _playback_waiting := false
var _hint_timer := 0.0
var _complete := false
var _complete_ready_at := 0

@onready var _level_label: Label = %LevelLabel
@onready var _echo_label: Label = %EchoLabel
@onready var _key_hints: Label = %KeyHints
@onready var _timeline: ProgressBar = %Timeline
@onready var _timeline_caption: Label = %TimelineCaption
@onready var _time_lock: Label = %TimeLockCountdown
@onready var _power: Label = %PowerCountdown
@onready var _hint_label: Label = %HintLabel
@onready var _complete_overlay: Control = %CompleteOverlay


func _ready() -> void:
	_level_label.text = UIText.LEVEL_TITLE
	_key_hints.text = UIText.T01_KEYS
	_echo_label.text = UIText.echo_count_text(0)
	_clear_feedback()
	_hint_label.visible = false
	_complete_overlay.visible = false
	GameEvents.recording_started.connect(_on_recording_started)
	GameEvents.recording_stopped.connect(_on_recording_stopped)
	GameEvents.recording_progress.connect(_on_recording_progress)
	GameEvents.echo_count_changed.connect(_on_echo_count_changed)
	GameEvents.notify_requested.connect(show_hint)
	GameEvents.echo_playback_progress.connect(_on_playback_progress)
	GameEvents.echo_playback_waiting.connect(_on_playback_waiting)
	GameEvents.time_lock_countdown.connect(_on_time_lock_countdown)
	GameEvents.power_countdown.connect(_on_power_countdown)
	GameEvents.room_resetting.connect(_on_room_resetting)
	GameEvents.level_started.connect(_on_level_started)
	GameEvents.level_completed.connect(_on_level_completed)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint_label.visible = false


func show_hint(text: String) -> void:
	_hint_label.text = text
	_hint_label.visible = true
	_hint_timer = UIText.HINT_SECONDS


func _input(event: InputEvent) -> void:
	## 通关冻结期:_input 先于其他节点处理,吞掉输入(防暂停菜单/移动键误触);
	## 静置 COMPLETE_INPUT_DELAY 后,接受一次非回声的按键按下 → 重玩
	if not _complete:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() < _complete_ready_at:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_complete = false
		_complete_overlay.visible = false  # 章节末关无场景切换,必须显式隐藏结算界面
		GameEvents.advance_requested.emit()


func _show_timeline(caption: String, color: Color, frames: int, frame_limit: int) -> void:
	_timeline_caption.text = caption
	_timeline_caption.modulate = color
	_timeline_caption.show()
	_timeline.modulate = color
	_timeline.max_value = frame_limit
	_timeline.value = frames
	_timeline.show()


func _on_recording_started() -> void:
	_recording = true


func _on_recording_progress(sampled_frames: int, frame_limit: int) -> void:
	var remaining := ceili((frame_limit - sampled_frames) / EchoRecording.SAMPLE_RATE)
	_show_timeline(UIText.TIMELINE_RECORDING % remaining, RECORD_COLOR, sampled_frames, frame_limit)


func _on_recording_stopped(duration: float) -> void:
	_recording = false
	_recording_ready = duration > 0.0
	_show_recording_or_playback()
	if _recording_ready and _playback_total > 0:
		show_hint(UIText.T05_RECORDED)


func _on_echo_count_changed(count: int, cap: int) -> void:
	_echo_label.text = UIText.echo_count_text(count, cap)


func _on_playback_progress(_id: int, played_frames: int, total_frames: int) -> void:
	_played_frames = played_frames
	_playback_total = total_frames
	if not _recording:
		_show_recording_or_playback()


func _on_playback_waiting(waiting: bool) -> void:
	_playback_waiting = waiting
	if not _recording:
		_show_recording_or_playback()


func _show_recording_or_playback() -> void:
	if _playback_total > 0:
		var remaining_frames := _playback_total - _played_frames
		var seconds := ceili(remaining_frames / EchoRecording.SAMPLE_RATE)
		var caption := UIText.TIMELINE_WAITING if _playback_waiting else UIText.TIMELINE_PLAYBACK
		_show_timeline(caption % seconds, REPLAY_COLOR, remaining_frames, _playback_total)
	elif _recording_ready:
		_timeline.hide()
		_timeline_caption.text = UIText.TIMELINE_READY
		_timeline_caption.modulate = RECORD_COLOR
		_timeline_caption.show()
	else:
		_timeline_caption.hide()
		_timeline.hide()


func _on_time_lock_countdown(seconds: int) -> void:
	_time_lock.visible = seconds > 0
	_time_lock.text = UIText.TIME_LOCK_REMAINING % seconds
	_time_lock.modulate = RECORD_COLOR if seconds <= 3 else Color.WHITE


func _on_power_countdown(seconds: int) -> void:
	_power.visible = seconds > 0
	_power.text = UIText.POWER_REMAINING % seconds


func _on_room_resetting(active: bool) -> void:
	if active:
		_clear_feedback()


func _clear_feedback() -> void:
	_recording = false
	_recording_ready = false
	_playback_total = 0
	_played_frames = 0
	_playback_waiting = false
	_hint_timer = 0.0
	_hint_label.hide()
	_show_recording_or_playback()
	_on_time_lock_countdown(0)
	_on_power_countdown(0)


func _on_level_started(level_id: int) -> void:
	_level_label.text = UIText.level_title(level_id)


func _on_level_completed(level_id: int) -> void:
	_clear_feedback()
	_complete = true
	_complete_ready_at = Time.get_ticks_msec() + int(COMPLETE_INPUT_DELAY * 1000.0)
	%CompleteText.text = UIText.complete_body(level_id)
	%CompleteTitle.text = UIText.complete_title(level_id)
	%ReplayHint.text = UIText.complete_hint(level_id)
	_complete_overlay.visible = true
