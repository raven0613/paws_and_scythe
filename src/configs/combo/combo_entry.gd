@tool
extends Resource

@export var hand_name: String = "":
	set(value):
		hand_name = value
		emit_changed()

@export var score: float = 0.0:
	set(value):
		score = value
		emit_changed()

var cells: Array = []
var direction := Vector2i.RIGHT
var kind := ""
# 本回合新成立的得分牌型，外框使用 combo_config.gd 的 FRESH_FRAME_COLOR。
var fresh := false

var breakdown := ""
