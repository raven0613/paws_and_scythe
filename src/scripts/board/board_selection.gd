extends Node

# 場上的牌的選取：依點選順序記錄選取的牌。選取時以根節點放大彈出並旋轉抖動，停在 SELECTED_SCALE，
# 位於 SELECTED_LAYER 並移到同層最上方，因此最後點選的牌蓋在其他選取的牌上；取消時縮回原尺寸。
# 卡面 visual 留給 Hover 呼吸與牌型回饋，兩者的縮放與圖層疊加在選取之上。
const Config = preload("res://src/configs/board/board_config.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")

var _selected: Array[Control] = []
var _tweens: Dictionary = {}

func cards() -> Array:
	return _selected.map(func(view: Control): return view.card)

func toggle(view: Control) -> void:
	if _selected.has(view):
		_selected.erase(view)
		_settle(view, true)
	else:
		_selected.append(view)
		_pop(view)

# animated 為假時立即回到原尺寸，讓接著播放的卡牌動作從原本的姿態出發。
func clear(animated: bool) -> void:
	for view in _selected:
		_settle(view, animated)
	_selected.clear()

# 離開場上的牌立即回到原尺寸並取消選取。
func keep(views: Array) -> void:
	for view in _selected.filter(func(selected: Control): return not views.has(selected)):
		_selected.erase(view)
		_settle(view, false)

func rest_scale(view: Control) -> float:
	return Config.SELECTED_SCALE if _selected.has(view) else 1.0

func rest_layer(view: Control) -> int:
	return Config.SELECTED_LAYER if _selected.has(view) else 0

func _pop(view: Control) -> void:
	_stop(view)
	view.z_index = Config.SELECTED_LAYER
	view.get_parent().move_child(view, -1)
	_tweens[view] = PopBurst.play(self, view, Config.SELECT_PEAK, Config.SELECT_POP, Config.SELECTED_SCALE)

func _settle(view: Control, animated: bool) -> void:
	_stop(view)
	view.z_index = 0
	if not animated:
		view.scale = Vector2.ONE
		view.rotation = 0.0
		return
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "scale", Vector2.ONE, Config.DESELECT_DURATION)
	tween.tween_property(view, "rotation", 0.0, Config.DESELECT_DURATION)
	_tweens[view] = tween

func _stop(view: Control) -> void:
	if _tweens.has(view):
		_tweens[view].kill()
		_tweens.erase(view)
