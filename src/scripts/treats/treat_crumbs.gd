@tool
extends "res://src/scripts/motion/square_particles.gd"

const Config = preload("res://src/configs/treats/treat_motion_config.gd")

func _init() -> void:
	gravity = Config.CRUMB_GRAVITY

# sources 每項為碎屑的位置、噴出方向與顏色，向方向兩側散開並帶向上的初速。
func burst(sources: Array) -> void:
	for source in sources:
		var angle: float = source.direction.angle() + _rng.randf_range(-Config.CRUMB_SPREAD, Config.CRUMB_SPREAD)
		launch({
			"origin": source.point,
			"velocity": Vector2.from_angle(angle) * _rng.randf_range(Config.CRUMB_SPEED.x, Config.CRUMB_SPEED.y) + Vector2.UP * Config.CRUMB_LIFT,
			"life": _rng.randf_range(Config.CRUMB_LIFETIME.x, Config.CRUMB_LIFETIME.y),
			"size": _rng.randf_range(Config.CRUMB_SIZE.x, Config.CRUMB_SIZE.y),
			"angle": 0.0, "spin": 0.0, "color": source.color,
		})
