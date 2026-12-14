extends RefCounted
## 八关共用的实验室场景贴图。格位、碰撞和机关接线仍由各关决定。

const FLOOR_ATLAS := preload("res://assets/environment/lab/floor_atlas.png")
const WALL := preload("res://assets/environment/lab/wall_panel.png")
const VENT_WALL := preload("res://assets/environment/lab/wall_vent.png")
const PRESSURE_PLATE := preload("res://assets/environment/lab/pressure_plate.png")
const TIME_LOCK_PLATE := preload("res://assets/environment/lab/time_lock_plate.png")
const PULSE_PLATE := preload("res://assets/environment/lab/pulse_plate.png")
const RECORD_ANCHOR := preload("res://assets/environment/lab/record_anchor.png")
const EXIT_MARKER := preload("res://assets/environment/lab/exit_marker.png")
const INDICATOR_RAIL := preload("res://assets/environment/lab/door_indicator_rail.png")
const INDICATOR_LIGHT := preload("res://assets/mechanisms/light_dot.png")


static func add_backdrop(level: Node2D) -> void:
	var backdrop := CanvasLayer.new()
	backdrop.name = "Backdrop"
	backdrop.layer = -1
	level.add_child(backdrop)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = Color("111827")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(fill)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func make_floor(room_size: Vector2i, grates: Array[Vector2i]) -> TileMapLayer:
	var tile_set := TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tile_set.tile_size = Vector2i(64, 32)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = FLOOR_ATLAS
	atlas.texture_region_size = tile_set.tile_size
	atlas.create_tile(Vector2i.ZERO)
	atlas.create_tile(Vector2i.RIGHT)
	tile_set.add_source(atlas, 0)

	var floor_layer := TileMapLayer.new()
	floor_layer.name = "Floor"
	floor_layer.tile_set = tile_set
	for x in room_size.x:
		for y in room_size.y:
			var cell := Vector2i(x, y)
			var tile := Vector2i.RIGHT if cell in grates else Vector2i.ZERO
			floor_layer.set_cell(cell, 0, tile)
	return floor_layer


static func make_wall(floor_layer: TileMapLayer, cell: Vector2i, vents: Array[Vector2i]) -> Sprite2D:
	var wall := _sprite("", floor_layer.map_to_local(cell), VENT_WALL if cell in vents else WALL)
	# 只移动贴图，Y-sort 仍按格心。
	wall.offset = Vector2(0, -24)
	return wall


static func make_pad(floor_layer: TileMapLayer, cell: Vector2i, pad_name: String, texture: Texture2D = PRESSURE_PLATE) -> Sprite2D:
	return _sprite(pad_name, floor_layer.map_to_local(cell), texture)


static func add_exit_marker(decals: Node2D, pos: Vector2) -> void:
	decals.add_child(_sprite("ExitMarker", pos, EXIT_MARKER))


## 指示灯装在门槛的同一块面板，保持关卡原有的逐灯反馈。
static func add_door_indicators(ysorted: Node2D, pos: Vector2, light_names: Array[String]) -> void:
	var rail := _sprite("DoorIndicatorRail", pos, INDICATOR_RAIL)
	rail.offset = Vector2(0, 7)
	ysorted.add_child(rail)
	for index in light_names.size():
		var light := _sprite(light_names[index], pos, INDICATOR_LIGHT)
		light.unique_name_in_owner = true
		light.offset = Vector2((index - (light_names.size() - 1) * 0.5) * 8, 6)
		ysorted.add_child(light)


## 定位环和边界均画于地面。区界沿用现有判定矩形，并裁到房间地板边缘。
static func add_record_markings(decals: Node2D, floor_layer: TileMapLayer, bounds: Rect2, spawn_cell: Vector2i) -> void:
	var grid := floor_layer.get_used_rect()
	var last := grid.end - Vector2i.ONE
	var footprint := PackedVector2Array([
		floor_layer.map_to_local(grid.position) + Vector2(0, -16),
		floor_layer.map_to_local(Vector2i(last.x, grid.position.y)) + Vector2(32, 0),
		floor_layer.map_to_local(last) + Vector2(0, 16),
		floor_layer.map_to_local(Vector2i(grid.position.x, last.y)) + Vector2(-32, 0),
	])
	var rectangle := PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y),
	])
	for polygon in Geometry2D.intersect_polygons(footprint, rectangle):
		var fill := Polygon2D.new()
		fill.name = "RecordingTint"
		fill.polygon = polygon
		fill.color = Color(0.23, 0.66, 0.72, 0.11)
		decals.add_child(fill)
		var boundary := Line2D.new()
		boundary.name = "RecordingBoundary"
		boundary.points = polygon
		boundary.closed = true
		boundary.width = 2.0
		boundary.default_color = Color(0.48, 0.77, 0.8, 0.7)
		decals.add_child(boundary)

	var marker := _sprite("SpawnMarker", floor_layer.map_to_local(spawn_cell), RECORD_ANCHOR)
	decals.add_child(marker)


static func _sprite(sprite_name: String, pos: Vector2, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	# 墙沿用构建脚本自动分配的唯一节点名。
	if not sprite_name.is_empty():
		sprite.name = sprite_name
	sprite.position = pos
	sprite.texture = texture
	return sprite
