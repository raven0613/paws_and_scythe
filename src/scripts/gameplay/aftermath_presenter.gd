extends Node

# 結算後的演出：先同時演出材質與印章效果，過關時接著演出貓牌成長，全部完成後返回。
const BadgePalette = preload("res://src/service/cat_cards/activation/badge_palette.gd")
const ActivationTiming = preload("res://src/service/cat_cards/activation/activation_timing.gd")
const CatText = preload("res://src/scripts/cat_cards/cat_score_text.gd")

var _game: RefCounted
var _views: Dictionary
var _animator: Node
var _economy: Node
var _board: Control
var _cats: Control

func setup(game: RefCounted, views: Dictionary, animator: Node, economy: Node, board: Control, cats: Control) -> void:
	_game = game
	_views = views
	_animator = animator
	_economy = economy
	_board = board
	_cats = cats

func play() -> void:
	await _play_seals()
	await _play_growth()

# 年輪成長的牌彈跳並跳出加分，燒毀的電池永久刪除並讓金礦的金幣飛向金錢，傳送帶移動的牌飛到新的格子。
func _play_seals() -> void:
	var aftermath: Dictionary = _game.aftermath
	var motions: Array = [_animator.play_gain.bind(_gains(aftermath.growth))]
	for card in aftermath.sealed:
		_views[card].refresh_marks()
	for card in aftermath.burned:
		_economy.collect_from(_views[card], aftermath.payouts.get(card, 0))
		motions.append(_animator.play_delete.bind(_views[card]))
	for move in aftermath.moves:
		motions.append(_animator.play_place.bind(_views[move.card], _board.card_destination(move.to)))
	await _animator.play_together(motions)
	for card in aftermath.burned:
		_views[card].queue_free()
		_views.erase(card)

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
