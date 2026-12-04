extends Node

# 每關開始時的貓牌發動跟著發牌進行：門神貓、工匠貓與眼尖貓在各自的牌從牌庫出發時放大並跳出這次做的事，眼尖貓以先抽的第一張為準。
# 門神貓被擋住時跳出被擋住了，擋在起始格的牌同時閃紅微震：擋住的牌已在場上時於發牌開始時發動，
# 擋住的牌在這次發牌中放上起始格時，於它落定時發動。
const BadgePalette = preload("res://src/service/cat_cards/activation/badge_palette.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")

var _game: RefCounted
var _views: Dictionary
var _cats: Control
var _animator: Node
# 等待觸發的發動，以觸發的牌為 key：_departures 在牌出發時發動，_landings 在牌落定時發動。
var _departures: Dictionary = {}
var _landings: Dictionary = {}

func setup(game: RefCounted, views: Dictionary, cats: Control, animator: Node) -> void:
	_game = game
	_views = views
	_cats = cats
	_animator = animator

# 每關發牌開始時呼叫，dealt 為這次發牌依序發出的牌。
func begin(dealt: Array) -> void:
	_departures = {}
	_landings = {}
	for opening in _game.cat_openings:
		if opening.kind != "blocked":
			_wait(_departures, opening.card, opening)
		elif dealt.has(_game.board[opening.cell]):
			_wait(_landings, _game.board[opening.cell], opening)
		else:
			_fire(opening)

func departed(view: Control) -> void:
	for opening in _departures.get(view.card, []):
		_fire(opening)
	_departures.erase(view.card)

func landed(view: Control) -> void:
	for opening in _landings.get(view.card, []):
		_fire(opening)
	_landings.erase(view.card)

static func _wait(pending: Dictionary, card: RefCounted, opening: Dictionary) -> void:
	pending[card] = pending.get(card, []) + [opening]

func _fire(opening: Dictionary) -> void:
	var badge: String = Feedback.OPENING_BADGES[opening.kind]
	if opening.kind == "drawn":
		badge = badge % opening.count
	_cats.get_card(opening.id).begin_feedback(badge, BadgePalette.fills({"target": ""}))
	if opening.kind == "blocked":
		_animator.play_blocked(_views[_game.board[opening.cell]])
