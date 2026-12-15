extends LevelManagerBase
## 尾声三关的接线。关卡构建时提供等待台、放行板和出口条件。

@export var level_id := 9
@export var station_paths: Array[NodePath] = []
@export var release_links: Dictionary[NodePath, String] = {}
@export var goal_paths: Array[NodePath] = []

var _goals: Array[PressureSwitch] = []
var _release_plates: Array[PressureSwitch] = []
var _lights: Array[Sprite2D] = []

@onready var _door: SecurityDoor = %SecurityDoor
@onready var _device: TimeRecorderDevice = %TimeRecorderDevice
@onready var _field: ParadoxField = get_node_or_null("%FieldSea")


func _level_id() -> int:
	return level_id


func _on_ready() -> void:
	var by_id: Dictionary[String, EchoWaitingPad] = {}
	for path in station_paths:
		var station := get_node(path) as EchoWaitingPad
		by_id[station.station_id] = station
		_echo_mgr.waiting_pads.append(station)
	for path in release_links:
		var plate := get_node(path) as PressureSwitch
		var targets: Array[EchoWaitingPad] = []
		for id in release_links[path].split(","):
			targets.append(by_id[id])
		plate.switch_activated.connect(_release.bind(targets, release_links[path]))
		_release_plates.append(plate)
	for index in goal_paths.size():
		var goal := get_node(goal_paths[index]) as PressureSwitch
		goal.switch_activated.connect(_update_door)
		goal.switch_deactivated.connect(_update_door)
		_goals.append(goal)
		_lights.append(get_node("%%Light%d" % (index + 1)))
	if _field:
		_field.paradox_triggered.connect(_on_paradox)
	_update_door()
	var introductions := [UIText.T90_INTRO, UIText.T100_INTRO, UIText.T110_INTRO]
	_device.proximity_hint_text = introductions[level_id - 9]
	GameEvents.notify_requested.emit(_device.proximity_hint_text)


func _release(targets: Array[EchoWaitingPad], target_names: String) -> void:
	var released := 0
	for station in targets:
		released += station.release_waiters()
	if released > 0:
		GameEvents.mechanism_cue.emit(GameEvents.MechanismCue.ECHO_RELEASE)
	else:
		GameEvents.notify_requested.emit(UIText.RELEASE_EMPTY % target_names)


func _update_door() -> void:
	var ready := true
	for index in _goals.size():
		var active := _goals[index].is_active()
		_lights[index].modulate = Color("#f4d35e") if active else Color("#596671")
		ready = ready and active
	_door.set_open(ready)


func _on_paradox(echo: Node2D) -> void:
	_echo_mgr.dissolve(echo, GameEvents.DissolveCause.PARADOX)
	_update_door()


func _on_reset_extra() -> void:
	for plate in _release_plates:
		plate.force_reset()
	for goal in _goals:
		goal.force_reset()
	if _field:
		_field.force_reset()
	_device.force_reset()
	_door.force_reset()
	_update_door()
