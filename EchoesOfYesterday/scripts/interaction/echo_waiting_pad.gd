class_name EchoWaitingPad
extends Node2D
## 按已应用的回放物理帧检查脚底所在格，玩家录制可照常穿过。

const IDLE_COLOR := Color("#9d9fb5")
const WAIT_COLOR := Color("#f4d35e")
const RELEASE_COLOR := Color("#75eef3")

@export var station_id := "A"

var _inside: Dictionary[int, bool] = {}
var _waiting: Dictionary[int, EchoController] = {}
var _release_flash: Tween

@onready var _surface: Sprite2D = $Surface
@onready var _caption: Label = $Status


func _ready() -> void:
	add_to_group("mechanism")
	_refresh()


func observe(echo: EchoController) -> void:
	var from_center := to_local(echo.global_position)
	var id := echo.echo_id
	if absf(from_center.x) / 32.0 + absf(from_center.y) / 16.0 > 1.0:
		_inside.erase(id)
		return
	if _inside.has(id):
		return
	_inside[id] = true
	if echo.wait_for_release():
		_waiting[id] = echo
		_refresh()
		GameEvents.mechanism_cue.emit(GameEvents.MechanismCue.ECHO_WAIT)


func release_waiters() -> int:
	var released := 0
	for id in _waiting.keys():
		if _waiting[id].release_waiting():
			_waiting.erase(id)
			released += 1
	if released > 0:
		_refresh()
		_surface.modulate = RELEASE_COLOR
		_release_flash = create_tween()
		_release_flash.tween_property(_surface, "modulate", _status_color(), 0.32)
	return released


func forget_echo(id: int) -> void:
	_inside.erase(id)
	if _waiting.erase(id):
		_refresh()


func force_reset() -> void:
	_inside.clear()
	_waiting.clear()
	_refresh()


func waiting_count() -> int:
	return _waiting.size()


func _refresh() -> void:
	if _release_flash and _release_flash.is_running():
		_release_flash.kill()
	_surface.modulate = _status_color()
	_caption.text = UIText.waiting_station(station_id, _waiting.size())
	_caption.modulate = Color.WHITE if _waiting.is_empty() else WAIT_COLOR


func _status_color() -> Color:
	return IDLE_COLOR if _waiting.is_empty() else WAIT_COLOR
