extends Node

# 一組牌型成立時的卡片演出：卡片依路徑逐張上浮，最後一張到最高點時送出 peaked，微幅回落並停留後同步歸位，完成時送出 finished。
# 上浮期間卡面 visual 位於 LAYER，卡牌本身的圖層留給選取，因此選取中的牌照樣位於上浮的牌之上。
# 被新的操作動到的牌以 release 立即歸位，其餘的牌繼續播完；finish 讓整組立即歸位。
signal peaked
signal finished

const Config = preload("res://src/configs/playing_card/group_animation_config.gd")
var done := false
var _poses: Array[Dictionary] = []
var _timeline: Tween
var _peak_time := 0.0
var _peaked := false

func play(cards: Array) -> void:
	for order in cards.size():
		var card: Control = cards[order]
		var visual: Node2D = card.group_visual()
		_poses.append({"card": card, "visual": visual, "home": visual.position, "order": order})
		visual.z_index = Config.LAYER
	_peak_time = (cards.size() - 1) * Config.CARD_INTERVAL + Config.LIFT_DURATION
	_timeline = create_tween()
	_timeline.tween_method(_wave_progress, 0.0, _peak_time, _peak_time)
	_timeline.tween_callback(_peak)
	_timeline.tween_method(_wave_progress, _peak_time, _peak_time + Config.REBOUND_DURATION, Config.REBOUND_DURATION)
	_timeline.tween_interval(Config.HOLD_DURATION)
	_timeline.tween_method(_return_progress, 0.0, 1.0, Config.RETURN_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_timeline.tween_callback(finish)

func release(card: Control) -> void:
	for pose in _poses:
		if pose.card == card:
			_rest(pose)
			_poses.erase(pose)
			break
	if _poses.is_empty():
		finish()

func finish() -> void:
	if done:
		return
	done = true
	_timeline.kill()
	for pose in _poses:
		_rest(pose)
	_poses.clear()
	_peak()
	finished.emit()
	queue_free()

func _peak() -> void:
	if not _peaked:
		_peaked = true
		peaked.emit()

static func _rest(pose: Dictionary) -> void:
	pose.visual.position = pose.home
	pose.visual.z_index = 0

func _wave_progress(time: float) -> void:
	for pose in _poses:
		var local_time := maxf(0.0, time - pose.order * Config.CARD_INTERVAL)
		var height: float
		if local_time <= Config.LIFT_DURATION:
			var rise: float = Tween.interpolate_value(0.0, 1.0, local_time, Config.LIFT_DURATION, Tween.TRANS_CUBIC, Tween.EASE_OUT)
			height = Config.LIFT_HEIGHT * rise
		else:
			var rebound: float = Tween.interpolate_value(0.0, 1.0, minf(local_time - Config.LIFT_DURATION, Config.REBOUND_DURATION), Config.REBOUND_DURATION, Tween.TRANS_BACK, Tween.EASE_OUT)
			height = Config.LIFT_HEIGHT - Config.REBOUND_DISTANCE * rebound
		pose.visual.position = pose.home + Vector2.UP * height

func _return_progress(progress: float) -> void:
	var height := (Config.LIFT_HEIGHT - Config.REBOUND_DISTANCE) * (1.0 - progress)
	for pose in _poses:
		pose.visual.position = pose.home + Vector2.UP * height
