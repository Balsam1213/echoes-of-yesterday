class_name ResearcherSprite
extends AnimatedSprite2D


func show_pose(state: String, direction: Vector2) -> void:
	var facing: String
	if absf(direction.x) > absf(direction.y):
		facing = "left" if direction.x < 0.0 else "right"
	else:
		facing = "up" if direction.y < 0.0 else "down"
	var pose := StringName("%s_%s" % [state, facing])
	if animation != pose:
		play(pose)
