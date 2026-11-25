@tool
extends Node2D

# 方塊粒子：每顆從 origin 以 velocity 射出，受 gravity 落下，在 life 秒內縮小消失；angle 與 spin 為初始角度與每秒轉角。
var speed := 1.0
var gravity := 0.0
var _time := 0.0
var _pieces: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func launch(piece: Dictionary) -> void:
	_pieces.append(piece.merged({"born": _time}))

func clear() -> void:
	_pieces = []
	queue_redraw()

func _process(delta: float) -> void:
	if _pieces.is_empty():
		return
	_time += delta * speed
	_pieces = _pieces.filter(func(piece: Dictionary) -> bool: return _time - piece.born < piece.life)
	queue_redraw()

func _draw() -> void:
	for piece in _pieces:
		var age: float = _time - piece.born
		var p: float = age / piece.life
		var point: Vector2 = piece.origin + piece.velocity * age + Vector2(0.0, gravity * age * age / 2)
		var side: float = piece.size * (1.0 - p * p)
		draw_set_transform(point, piece.angle + piece.spin * age)
		draw_rect(Rect2(Vector2.ONE * -side / 2, Vector2.ONE * side), piece.color)
	draw_set_transform(Vector2.ZERO)
