extends Node

# 結算後的演出：先同時演出材質與印章效果，接著演出貓牌給錢、扣次數與違建貓的費用，過關時再演出貓牌成長與贈與，全部完成後返回。
# 有貓牌消失或變回原樣時送出 loadout_changed，讓貓牌區依新的持有清單排版。
signal loadout_changed

const BadgePalette = preload("res://src/service/cat_cards/activation/badge_palette.gd")
const ActivationTiming = preload("res://src/service/cat_cards/activation/activation_timing.gd")
const CatText = preload("res://src/scripts/cat_cards/cat_score_text.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Items = preload("res://src/service/items/item_catalog.gd")

var _game: RefCounted
var _views: Dictionary
var _animator: Node
var _economy: Node
var _board: Control
var _cats: Control
var _items: Control

func setup(game: RefCounted, views: Dictionary, animator: Node, economy: Node, board: Control, cats: Control, items: Control) -> void:
	_game = game
	_views = views
	_animator = animator
	_economy = economy
	_board = board
	_cats = cats
	_items = items

func play() -> void:
	await _play_seals()
	await _play_income()
	await _play_upkeep()
	await _play_sprawl()
	await _play_growth()
	await _play_gifts()

# 年輪成長的牌彈跳並跳出加分，燒毀的電池永久刪除並讓金礦的金幣飛向金錢；接著傳送帶由上往下一批一批發動，
# 同一批的傳送帶同時彈跳放大，上下的牌同時飛到新的格子並留在那一格，全部落定後換下一批。
func _play_seals() -> void:
	var aftermath: Dictionary = _game.aftermath
	var motions: Array = [_animator.play_gain.bind(_gains(aftermath.growth))]
	for card in aftermath.sealed:
		_views[card].refresh_marks()
	for card in aftermath.burned:
		_economy.collect_from(_views[card], aftermath.payouts.get(card, 0))
		motions.append(_animator.play_delete.bind(_views[card], true))
	await _animator.play_together(motions)
	for card in aftermath.burned:
		_views[card].queue_free()
		_views.erase(card)
	for batch in aftermath.conveys:
		var steps: Array = batch.conveyors.map(func(card: RefCounted): return _animator.play_pop.bind(_views[card]))
		for move in batch.moves:
			steps.append(_convey.bind(_views[move.card], move.to))
		await _animator.play_together(steps)

func _convey(view: Control, cell: Vector2i) -> void:
	await _animator.play_move(view, _board.card_destination(cell))
	_board.prepare_return(view, cell)

# 結算時給錢的貓牌發動並跳出 +$N，標籤到位時金幣從貓牌飛向金錢。
func _play_income() -> void:
	if _game.cat_income.is_empty():
		return
	for entry in _game.cat_income:
		_cats.get_card(entry.id).begin_feedback(Feedback.INCOME_BADGE % entry.amount, BadgePalette.fills({"target": ""}))
	await _wait(ActivationTiming.arrival())
	for entry in _game.cat_income:
		_economy.collect(_cats.get_card(entry.id).get_global_rect().get_center(), entry.amount)
	await _wait(ActivationTiming.finish() - ActivationTiming.arrival())

# 扣耐久的貓牌發動並跳出剩下的耐久，扣命數的貓牌只更新說明；次數用完時原牌彈起放大、旋轉縮小消失，
# 變成它的 Copy Cat 發動並變回原樣，標籤收回後其餘貓牌滑到新位置。
func _play_upkeep() -> void:
	var upkeep: Dictionary = _game.cat_upkeep
	var worn: Array = upkeep.charges.filter(func(entry: Dictionary): return Feedback.CHARGE_BADGES.has(Catalog.CARDS[entry.card].rules.charge_use))
	if worn.is_empty() and upkeep.expired.is_empty() and upkeep.reverted.is_empty():
		return
	for entry in worn:
		var badge: String = Feedback.CHARGE_BADGES[Catalog.CARDS[entry.card].rules.charge_use] % entry.left
		_cats.get_card(entry.id).begin_feedback(badge, BadgePalette.fills({"target": ""}))
	for id in upkeep.reverted:
		_cats.get_card(id).begin_feedback(Feedback.REVERT_BADGE, BadgePalette.fills({"target": ""}))
	var motions: Array = upkeep.expired.map(func(id: String): return _cats.play_vanish.bind(id))
	motions.append(_wait.bind(ActivationTiming.finish()))
	await _animator.play_together(motions)
	if not upkeep.expired.is_empty() or not upkeep.reverted.is_empty():
		loadout_changed.emit()
		_cats.slide_from(upkeep.previous)

# 違建貓收費時發動並跳出 -$N，金幣從金錢飛向貓牌；錢不夠時跳出拆除的張數，被拆除的牌沿挖牌的拋物線退場。
func _play_sprawl() -> void:
	if _game.sprawl_fees.is_empty():
		return
	var motions: Array = [_wait.bind(ActivationTiming.finish())]
	for fee in _game.sprawl_fees:
		var cat: Control = _cats.get_card(fee.id)
		if fee.paid > 0:
			cat.begin_feedback(Feedback.FEE_BADGE % fee.paid, BadgePalette.fills({"target": ""}))
			_economy.pay(cat.get_global_rect().get_center(), fee.paid)
		else:
			cat.begin_feedback(Feedback.DEMOLISH_BADGE % fee.removed.size(), BadgePalette.fills({"target": ""}))
			for card in fee.removed:
				motions.append(_animator.play_dig.bind(_views[card]))
	await _animator.play_together(motions)

# 過關時鍍金貓發動並跳出鍍上的材質，加上材質的牌彈跳並換上新的標示；廚師貓發動並跳出產生的點心，
# 點心落進轉換牌區並彈出，轉換牌區已滿時跳出吃掉的點心。
func _play_gifts() -> void:
	if _game.cat_gifts.is_empty():
		return
	var motions: Array = [_wait.bind(ActivationTiming.finish())]
	var arrived: Array = []
	for gift in _game.cat_gifts:
		var badge := ""
		if gift.kind == "gild":
			badge = Feedback.GILD_BADGE % Materials.MATERIALS[gift.material].name
			_views[gift.card].refresh_marks()
			motions.append(_animator.play_pop.bind(_views[gift.card]))
		else:
			badge = (Feedback.EATEN_BADGE if gift.eaten else Feedback.TREAT_BADGE) % Items.definition(gift.item).name
			if not gift.eaten:
				arrived.append(gift.item)
		_cats.get_card(gift.id).begin_feedback(badge, BadgePalette.fills({"target": ""}))
	if not arrived.is_empty():
		_items.show_items(_game.items, _game.hand_bonuses)
		for index in _game.items.size():
			if arrived.any(func(item: Dictionary): return is_same(item, _game.items[index])):
				_items.get_view(index).hide_for_arrival()
				_items.get_view(index).play_arrival()
	await _animator.play_together(motions)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

# 過關時成長的貓牌發動，標籤顯示增加的數值；標籤到位時歷練貓加分的牌彈跳並跳出加分，貓牌收回後返回。
func _play_growth() -> void:
	var growth: Dictionary = _game.clear_growth
	if growth.is_empty() or growth.cats.is_empty():
		return
	for entry in growth.cats:
		_cats.get_card(entry.id).begin_feedback(CatText.effect({"op": "add", "amount": entry.amount}), BadgePalette.fills({"target": ""}))
	await get_tree().create_timer(ActivationTiming.arrival()).timeout
	var rest := get_tree().create_timer(ActivationTiming.finish() - ActivationTiming.arrival())
	await _animator.play_gain(_gains(growth.cards))
	if rest.time_left > 0.0:
		await rest.timeout

func _gains(entries: Array) -> Array:
	return entries.map(func(entry: Dictionary): return {"card": _views[entry.card], "amount": entry.amount})
