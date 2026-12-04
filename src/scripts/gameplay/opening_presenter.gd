extends Node

# 每關開始時的貓牌發動：發牌完成後，門神貓、工匠貓與眼尖貓放大並跳出這次做的事；門神貓被擋住時，擋在起始格的牌同時閃紅微震。
const BadgePalette = preload("res://src/service/cat_cards/activation/badge_palette.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")

var _game: RefCounted
var _views: Dictionary
var _cats: Control
var _animator: Node

func setup(game: RefCounted, views: Dictionary, cats: Control, animator: Node) -> void:
	_game = game
	_views = views
	_cats = cats
	_animator = animator

func play() -> void:
	for opening in _game.cat_openings:
		var badge: String = Feedback.OPENING_BADGES[opening.kind]
		if opening.kind == "drawn":
			badge = badge % opening.count
		_cats.get_card(opening.id).begin_feedback(badge, BadgePalette.fills({"target": ""}))
		if opening.kind == "blocked":
			_animator.play_blocked(_views[_game.board[opening.cell]])
