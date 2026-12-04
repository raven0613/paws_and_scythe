extends Node

# 出牌與撤銷的操作與演出：選取手牌後點擊待放格或拖曳放下、拖曳描圖紙描圖、黑洞吸收，以及撤銷放牌、交換、挖牌與描圖的回程。
# 動作開始時送出 started，hand_open 為真時飛向格子期間可以選取下一張手牌；結束時送出 finished。
signal started(hand_open: bool)
signal finished

const ActionConfig = preload("res://src/configs/playing_card/action_animation_config.gd")

var _game: RefCounted
var _views: Dictionary
var _hand: Control
var _board: Control
var _animator: Node
var _economy: Node
var _actions: Node

func setup(game: RefCounted, views: Dictionary, hand: Control, board: Control, animator: Node, economy: Node, actions: Node) -> void:
	_game = game
	_views = views
	_hand = hand
	_board = board
	_animator = animator
	_economy = economy
	_actions = actions

# 選取的手牌飛向格子：離手時清除選取，右側手牌逐張補位，拍上格子後接著播放黑洞的吸收。
func place(card: RefCounted, cell: Vector2i) -> void:
	if not _game.place(card, cell):
		return
	var view: Control = _views[card]
	_hand.hold(view)
	started.emit(true)
	_hand.clear_selection()
	_hand.close_gaps(_game.hand)
	await _animator.play_place(view, _board.card_destination(cell))
	await _play_absorb()
	_hand.hold(null)
	finished.emit()

# 放開拖曳的手牌：描圖紙落在可以描圖的牌上時描圖；落在合法待放格即出牌，由放開時的姿態拍入格子；其餘情況飛回原手牌槽位。
func drop(view: Control, cell: Variant, lift: float, tilt: float) -> void:
	if cell != null and _game.can_trace(view.card, cell):
		await _actions.trace(view, cell, {"lift": lift, "tilt": tilt})
		return
	var placed: bool = cell != null and _game.place(view.card, cell)
	started.emit(placed)
	if placed:
		_hand.close_gaps(_game.hand)
		await _animator.play_drop(view, _board.card_destination(cell), lift, tilt)
		await _play_absorb()
	else:
		await _animator.play_drop(view, _hand.card_destination(_game.hand.find(view.card)), lift, tilt, true)
	_hand.hold(null)
	finished.emit()

# 黑洞放下後，被吸收的牌同時沿挖牌的拋物線退場，金礦的金幣飛向金錢，接著黑洞彈跳並跳出吸收的分數；撤銷放牌時沿原路回到原格。
func _play_absorb() -> void:
	var action: Dictionary = _game.history.back()
	if action.absorbed.is_empty():
		return
	for entry in action.absorbed:
		_economy.collect_from(_views[entry.card], entry.paid)
	await _animator.play_blast(action.absorbed.map(func(entry: Dictionary): return _views[entry.card]))
	await _animator.play_gain([{"card": _views[action.card], "amount": action.gain}])

# 撤銷最近一次操作：出牌飛回還原後的手牌槽位，交換沿原弧線回程，挖牌沿原拋物線回到原格；
# 同一次挖掉的多張牌由最後一張起，每隔 BATCH_DIG_STAGGER 依序飛回。退回金礦兌現的金錢時，金錢直接跳到退回後的金額。
func undo() -> void:
	var actions: Array = _game.last_operation()
	var money: int = _game.money
	if not _game.undo():
		return
	if _game.money != money:
		_economy.show_money()
	started.emit(false)
	var motions: Array = []
	for index in actions.size():
		motions.append(_revert.bind(actions[index], ActionConfig.BATCH_DIG_STAGGER * index))
	await _animator.play_together(motions)
	finished.emit()

func _revert(action: Dictionary, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	match action.kind:
		"place":
			var index: int = _game.hand.find(action.card)
			var spacing_duration := minf(ActionConfig.UNDO_HAND_SHIFT_DURATION, ActionConfig.UNDO_PLACE_DURATION)
			_hand.make_room(_game.hand, spacing_duration)
			var returns: Array = [_animator.play_place.bind(_views[action.card], _hand.card_destination(index), true)]
			for entry in action.absorbed:
				_board.prepare_return(_views[entry.card], entry.cell)
				returns.append(_animator.play_undo_dig.bind(_views[entry.card]))
			await _animator.play_together(returns)
		"swap":
			await _animator.play_swap(_views[_game.board[action.a]], _views[_game.board[action.b]], true)
		"dig":
			var card: Control = _views[action.card]
			if action.returned:
				_hand.close_gaps(_game.hand)
				await _animator.play_place(card, _board.card_destination(action.cell), true)
			else:
				_board.prepare_return(card, action.cell)
				await _animator.play_undo_dig(card)
		"trace":
			_views[action.card].set_card(action.card)
