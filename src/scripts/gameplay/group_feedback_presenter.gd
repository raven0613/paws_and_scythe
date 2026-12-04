extends Node

# 牌型成立與消失回饋：Combo 清單先處理失效列退場與保留列遞補，新成立的牌型再依序讓卡片上浮並冒出 combo 列。
# 演出期間照常操作，只收尾受影響的部分：清單沒有改變時沿用進行中的演出並更新分數；清單改變時進行中的清單動畫直接到位，
# 排隊中的牌型不再演出，從新的清單接續。被操作動到、或重新成立牌型的牌立即歸位，其餘上浮中的牌繼續播完；
# 正在播放操作動作的牌不參與上浮。
# 從開始演出到清單與卡片全部完成，active 為真並以 started、completed 通知。
signal started
signal completed

const Entry = preload("res://src/configs/combo/combo_entry.gd")
const Transition = preload("res://src/service/combo/group_transition.gd")
const GroupLift = preload("res://src/scripts/playing_card/group_card_animator.gd")
var active := false
var _combo: Control
var _moving: Callable
var _lifts: Array = []
var _target: Array[Entry] = []
var _run := 0
var _sequencing := false

# moving(card) 為真的牌正在播放操作動作。
func setup(combo: Control, moving: Callable) -> void:
	_combo = combo
	_moving = moving

# board_cards 依格子提供場上的卡牌，新成立牌型的卡片依此上浮。
func play(entries: Array[Entry], board_cards: Dictionary) -> void:
	if _keeps_list(entries):
		return
	_interrupt()
	var run := _run
	_target = entries
	_sequencing = true
	if not active:
		active = true
		started.emit()
	var added: Array = await _combo.transition_to(entries)
	for index in added:
		if run != _run:
			return
		var cards: Array[Control] = []
		for cell in entries[index].cells:
			cards.append(board_cards[cell])
		var lift := _lift(cards)
		await lift.peaked
		if run != _run:
			return
		var reveal: Tween = _combo.reveal(index)
		if not lift.done:
			await lift.finished
		if reveal.is_running():
			await reveal.finished
	if run == _run:
		_sequencing = false
		_check_done()

# 直接採用新的清單，用於發牌、結算與開局等不播放成立演出的更新。
func sync(entries: Array[Entry]) -> void:
	if _keeps_list(entries):
		return
	_interrupt()
	_target = entries
	_combo.entries = entries
	_check_done()

# 結算前全部演出直接到位。
func finish() -> void:
	_interrupt()
	for lift in _lifts.duplicate():
		lift.finish()
	_check_done()

# 被操作動到的牌立即歸位。
func release(card: Control) -> void:
	for lift in _lifts.duplicate():
		lift.release(card)

# 演出期間清單沒有改變時，只把新的分數、明細與是否新成立交給進行中的清單。
func _keeps_list(entries: Array[Entry]) -> bool:
	if not active or not Transition.unchanged(_target, entries):
		return false
	for index in entries.size():
		_target[index].fresh = entries[index].fresh
		_target[index].breakdown = entries[index].breakdown
		_target[index].score = entries[index].score
	return true

func _interrupt() -> void:
	_run += 1
	_sequencing = false
	_combo.finish_transition()

func _lift(cards: Array[Control]) -> Node:
	for card in cards:
		release(card)
	var lift := GroupLift.new()
	add_child(lift)
	_lifts.append(lift)
	lift.finished.connect(func():
		_lifts.erase(lift)
		_check_done())
	lift.play(cards.filter(func(card: Control): return not _moving.call(card)))
	return lift

func _check_done() -> void:
	if active and not _sequencing and _lifts.is_empty():
		active = false
		completed.emit()
