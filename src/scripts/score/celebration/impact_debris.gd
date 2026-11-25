@tool
extends "res://src/scripts/motion/square_particles.gd"

const Config = preload("res://src/configs/score/celebration_config.gd")
# 碎片顏色，由分數依當次表演等級的填色設定。
var palette: Array = []

func _init() -> void:
	gravity = Config.DEBRIS_GRAVITY

# 由噴出點射出目前填色色盤的方塊，以噴出方向為中心向兩側散開。
func burst(origin: Vector2, emitter: Dictionary) -> void:
	var direction: Vector2 = emitter.direction
	for index in emitter.count:
		var angle := direction.angle() + _rng.randf_range(-emitter.spread, emitter.spread)
		launch({
			"origin": origin,
			"velocity": Vector2.from_angle(angle) * _rng.randf_range(emitter.speed.x, emitter.speed.y),
			"life": _rng.randf_range(Config.DEBRIS_LIFETIME.x, Config.DEBRIS_LIFETIME.y),
			"size": _rng.randf_range(Config.DEBRIS_SIZE.x, Config.DEBRIS_SIZE.y),
			"angle": _rng.randf() * TAU,
			"spin": _rng.randf_range(-Config.DEBRIS_SPIN, Config.DEBRIS_SPIN),
			"color": palette[_rng.randi() % palette.size()],
		})
