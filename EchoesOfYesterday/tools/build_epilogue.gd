extends SceneTree
## godot --headless --path EchoesOfYesterday -s tools/build_epilogue.gd -- [9|10|11]

const LAB := preload("res://tools/lab_visuals.gd")
const WAIT_TEXTURE := "res://assets/environment/lab/waiting_pad.png"
const RELEASE_TEXTURE := "res://assets/environment/lab/release_pad.png"
const LOW_WALL_TEXTURE := "res://assets/environment/lab/low_partition.png"

const ROOMS := {
	9: {
		"size": Vector2i(10, 8),
		"spawn": Vector2i(2, 6), "device": Vector2i(1, 6),
		"corridors": [[Vector2i(2, 6), Vector2i(7, 6)], [Vector2i(2, 1), Vector2i(2, 6)],
			[Vector2i(7, 1), Vector2i(7, 6)]],
		"stations": {"A": Vector2i(2, 4)},
		"releases": [["A", Vector2i(7, 4), 2, "A"]],
		"goals": [Vector2i(2, 1)], "door": Vector2i(7, 2), "exit": Vector2i(7, 1),
	},
	10: {
		"size": Vector2i(14, 10),
		"spawn": Vector2i(6, 8), "device": Vector2i(6, 9),
		"corridors": [[Vector2i(3, 8), Vector2i(10, 8)], [Vector2i(3, 1), Vector2i(3, 8)],
			[Vector2i(6, 1), Vector2i(6, 8)], [Vector2i(10, 1), Vector2i(10, 8)]],
		"stations": {"A": Vector2i(3, 6), "B": Vector2i(10, 6)},
		"releases": [["A", Vector2i(6, 5), 2, "A"], ["B", Vector2i(3, 4), 4, "B"]],
		"goals": [Vector2i(3, 1), Vector2i(10, 1)], "door": Vector2i(6, 2), "exit": Vector2i(6, 1),
	},
	11: {
		"size": Vector2i(18, 14),
		"spawn": Vector2i(8, 11), "device": Vector2i(8, 12),
		"corridors": [[Vector2i(4, 11), Vector2i(13, 11)], [Vector2i(4, 2), Vector2i(4, 11)],
			[Vector2i(8, 1), Vector2i(8, 11)], [Vector2i(13, 2), Vector2i(13, 11)],
			[Vector2i(7, 3), Vector2i(10, 3)]],
		"stations": {"A": Vector2i(4, 9), "B": Vector2i(13, 9), "C": Vector2i(8, 9)},
		"releases": [["C", Vector2i(7, 3), 2, "C"], ["Relay", Vector2i(8, 3), 4, "A,B"]],
		"goals": [Vector2i(4, 2), Vector2i(13, 2), Vector2i(10, 3)],
		"door": Vector2i(8, 2), "exit": Vector2i(8, 1),
		# 第三块压力板前方的高墙会在等距投影中重叠。
		"wall_heights": {
			Vector2i(10, 4): 4, Vector2i(11, 3): 4, Vector2i(11, 4): 8,
			Vector2i(12, 4): 8, Vector2i(12, 5): 8,
		},
	},
}

const ADJACENT: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]
static var FOOTPRINT := PackedVector2Array([Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0)])

var _text: Script
var _wait_texture: Texture2D
var _release_texture: Texture2D
var _low_wall_texture: Texture2D


func _initialize() -> void:
	_text = load("res://scripts/ui/ui_text.gd")
	_wait_texture = load(WAIT_TEXTURE)
	_release_texture = load(RELEASE_TEXTURE)
	_low_wall_texture = load(LOW_WALL_TEXTURE)
	var args := OS.get_cmdline_user_args()
	var ids: Array = ROOMS.keys() if args.is_empty() else [args[0].to_int()]
	for id: int in ids:
		if not ROOMS.has(id):
			push_error("Expected epilogue level 9, 10, or 11")
			quit(1)
			return
		var err := _build(id, ROOMS[id])
		if err != OK:
			push_error("Could not build Level_%02d: %s" % [id, error_string(err)])
			quit(1)
			return
	quit()


func _build(id: int, plan: Dictionary) -> Error:
	var level := Node2D.new()
	level.name = "Level_%02d" % id
	level.set_script(load("res://scripts/level/epilogue_level.gd"))
	level.level_id = id
	level.next_scene = "res://scenes/levels/Level_%02d.tscn" % (id + 1) if id < 11 else ""
	LAB.add_backdrop(level)

	var walkable := _walkable_cells(plan.corridors)
	walkable[plan.device] = true  # 终端使用自己的脚印碰撞
	var floor_layer := LAB.make_floor(plan.size, [plan.spawn])
	for cell in floor_layer.get_used_cells():
		if not walkable.has(cell) and not _near_floor(cell, walkable):
			floor_layer.erase_cell(cell)
	level.add_child(floor_layer)
	if id == 11:
		_add_paradox(level, floor_layer)

	var decals := Node2D.new()
	decals.name = "Decals"
	level.add_child(decals)
	LAB.add_exit_marker(decals, floor_layer.map_to_local(plan.exit))
	_add_recording_zone(level, floor_layer, decals, plan.spawn)

	var ysorted := Node2D.new()
	ysorted.name = "YSorted"
	ysorted.y_sort_enabled = true
	level.add_child(ysorted)
	_add_walls(level, ysorted, floor_layer, walkable, plan.get("wall_heights", {}))
	_add_cables(decals, floor_layer, plan)

	var station_paths: Array[NodePath] = []
	for station_id: String in plan.stations:
		var station := _add_station(ysorted, floor_layer.map_to_local(plan.stations[station_id]), station_id)
		station_paths.append(level.get_path_to(station))
	level.station_paths = station_paths

	var release_links: Dictionary[NodePath, String] = {}
	for release: Array in plan.releases:
		var plate := _add_plate(ysorted, floor_layer, release[1], "Release" + release[0], _release_texture, release[2])
		var targets: String = release[3]
		plate.add_child(_label(_text.release_plate(targets.replace(",", "+"), release[2] == 2)))
		release_links[level.get_path_to(plate)] = targets
	level.release_links = release_links

	var goal_paths: Array[NodePath] = []
	var light_names: Array[String] = []
	for index: int in plan.goals.size():
		var goal := _add_plate(ysorted, floor_layer, plan.goals[index], "Goal%d" % (index + 1), LAB.PRESSURE_PLATE, 6)
		goal_paths.append(level.get_path_to(goal))
		light_names.append("Light%d" % (index + 1))
	level.goal_paths = goal_paths

	_instance(ysorted, "res://scenes/mechanisms/LabTimeRecorderDevice.tscn", "TimeRecorderDevice",
		floor_layer.map_to_local(plan.device))
	var door := _instance(ysorted, "res://scenes/mechanisms/LabSecurityDoor.tscn", "SecurityDoor",
		floor_layer.map_to_local(plan.door))
	LAB.add_door_indicators(ysorted, door.position, light_names)
	_add_area(ysorted, "ExitArea", floor_layer.map_to_local(plan.exit), Vector2(44, 20),
		"res://scripts/interaction/exit_area.gd")

	var player := _instance(ysorted, "res://scenes/player/Player.tscn", "Player", floor_layer.map_to_local(plan.spawn))
	player.camera_limit_rect = _camera_limits(floor_layer, plan.size)

	var echo_manager: Node = load("res://scripts/level/echo_manager.gd").new()
	echo_manager.name = "EchoManager"
	echo_manager.unique_name_in_owner = true
	echo_manager.max_echoes = plan.stations.size()
	echo_manager.debug_trajectory = true
	echo_manager.ysorted_path = NodePath("../YSorted")
	level.add_child(echo_manager)

	var ui: CanvasLayer = (load("res://scenes/ui/UI.tscn") as PackedScene).instantiate()
	ui.name = "UI"
	ui.unique_name_in_owner = true
	level.add_child(ui)
	_assign_owner(level, level)

	var packed := PackedScene.new()
	var result := packed.pack(level)
	level.free()
	if result != OK:
		return result
	var path := "res://scenes/levels/Level_%02d.tscn" % id
	result = ResourceSaver.save(packed, path)
	print(path, " ", error_string(result))
	return result


func _walkable_cells(corridors: Array) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for segment: Array in corridors:
		var from: Vector2i = segment[0]
		var to: Vector2i = segment[1]
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				cells[Vector2i(x, y)] = true
	return cells


func _near_floor(cell: Vector2i, walkable: Dictionary[Vector2i, bool]) -> bool:
	return ADJACENT.any(func(offset: Vector2i) -> bool: return walkable.has(cell + offset))


func _add_walls(level: Node2D, ysorted: Node2D, floor_layer: TileMapLayer,
		walkable: Dictionary[Vector2i, bool], wall_heights: Dictionary) -> void:
	var body := StaticBody2D.new()
	body.name = "WallColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	level.add_child(body)
	var footprint := ConvexPolygonShape2D.new()
	footprint.points = FOOTPRINT
	for cell in floor_layer.get_used_cells():
		if walkable.has(cell):
			continue
		var collider := CollisionShape2D.new()
		collider.position = floor_layer.map_to_local(cell)
		collider.shape = footprint
		body.add_child(collider)
		var wall := LAB.make_wall(floor_layer, cell, [])
		var faces_corridor := walkable.has(cell + Vector2i.LEFT) or walkable.has(cell + Vector2i.UP)
		var height: int = wall_heights.get(cell, 8 if faces_corridor else 48)
		if height <= 8:
			wall.texture = _low_wall_texture
			wall.offset = Vector2(0, -height / 2.0)
			if height < 8:
				wall.region_enabled = true
				wall.region_rect = Rect2(0, 0, 64, 32 + height)
		ysorted.add_child(wall)


func _add_recording_zone(level: Node2D, floor_layer: TileMapLayer, decals: Node2D, spawn: Vector2i) -> void:
	var center := floor_layer.map_to_local(spawn)
	var size := Vector2(50, 26)
	_add_area(level, "RecordingZone", center, size, "res://scripts/interaction/recording_zone.gd")
	LAB.add_record_markings(decals, floor_layer, Rect2(center - size / 2, size), spawn)


func _add_paradox(level: Node2D, floor_layer: TileMapLayer) -> void:
	var field := _instance(level, "res://scenes/mechanisms/ParadoxField.tscn", "FieldSea", Vector2.ZERO)
	for x: int in [4, 8, 13]:
		for y in range(4, 8):
			field.add_cell(floor_layer.map_to_local(Vector2i(x, y)))
		var marker := _label(_text.SHARED_PARADOX)
		marker.position += floor_layer.map_to_local(Vector2i(x, 7))
		marker.modulate = Color("#d4bdf1")
		field.add_child(marker)


func _add_cables(decals: Node2D, floor_layer: TileMapLayer, plan: Dictionary) -> void:
	for release: Array in plan.releases:
		for station_id: String in release[3].split(","):
			var cable := Line2D.new()
			var from := floor_layer.map_to_local(release[1])
			var to := floor_layer.map_to_local(plan.stations[station_id])
			cable.points = PackedVector2Array([from, Vector2(from.x, to.y), to])
			cable.width = 2.0
			cable.default_color = Color(0.44, 0.64, 0.74, 0.42)
			decals.add_child(cable)


func _add_station(parent: Node2D, pos: Vector2, id: String) -> Node2D:
	var station := Node2D.new()
	station.name = "Wait" + id
	station.unique_name_in_owner = true
	station.position = pos
	station.set_script(load("res://scripts/interaction/echo_waiting_pad.gd"))
	station.station_id = id
	parent.add_child(station)
	var surface := Sprite2D.new()
	surface.name = "Surface"
	surface.texture = _wait_texture
	station.add_child(surface)
	var label := _label("")
	label.name = "Status"
	station.add_child(label)
	return station


func _add_plate(parent: Node2D, floor_layer: TileMapLayer, cell: Vector2i, plate_name: String,
		texture: Texture2D, mask: int) -> Area2D:
	var plate := _instance(parent, "res://scenes/mechanisms/PressureSwitch.tscn", plate_name,
		floor_layer.map_to_local(cell)) as Area2D
	plate.collision_mask = mask
	var surface := LAB.make_pad(floor_layer, cell, plate_name + "Surface", texture)
	parent.add_child(surface)
	plate.bind_pad(surface)
	return plate


func _label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.position = Vector2(-56, -41)
	label.size = Vector2(112, 13)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 2
	return label


func _instance(parent: Node, path: String, node_name: String, pos: Vector2) -> Node2D:
	var node: Node2D = (load(path) as PackedScene).instantiate()
	node.name = node_name
	node.unique_name_in_owner = true
	node.position = pos
	parent.add_child(node)
	return node


func _add_area(parent: Node2D, node_name: String, pos: Vector2, size: Vector2, script_path: String) -> void:
	var area := Area2D.new()
	area.name = node_name
	area.unique_name_in_owner = true
	area.position = pos
	area.collision_layer = 8
	area.collision_mask = 2
	area.set_script(load(script_path))
	var box := RectangleShape2D.new()
	box.size = size
	var collider := CollisionShape2D.new()
	collider.shape = box
	area.add_child(collider)
	parent.add_child(area)


func _camera_limits(floor_layer: TileMapLayer, size: Vector2i) -> Rect2i:
	var last := size - Vector2i.ONE
	var top := floor_layer.map_to_local(Vector2i.ZERO).y - 64
	var left := floor_layer.map_to_local(Vector2i(0, last.y)).x - 32
	var right := floor_layer.map_to_local(Vector2i(last.x, 0)).x + 32
	var bottom := floor_layer.map_to_local(last).y + 16
	return Rect2i(int(left), int(top), int(right - left), int(bottom - top))


func _assign_owner(node: Node, owner: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = owner
		_assign_owner(child, owner)
