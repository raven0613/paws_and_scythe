extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Income = preload("res://src/service/cat_cards/cat_income.gd")
var failures := 0

func _init() -> void:
	_test_checker()
	print("Suit cats: %d failures" % failures)
	quit(1 if failures else 0)

# 棋盤貓：過關時場上沒有同顏色的牌上下左右相鄰就給錢，貓掌當作任一顏色。
func _test_checker() -> void:
	var result := {"groups": []}
	var amount: int = Catalog.CARDS.checker.rules.checker
	var board := {Vector2i.ZERO: Card.new(2, 0), Vector2i.RIGHT: Card.new(3, 1), Vector2i.DOWN: Card.new(4, 2), Vector2i.ONE: Card.new(5, 3)}
	_check(Income.clear(["checker"], {}, result, board, {}, 0, {}, 1) == [{"id": "checker", "amount": amount}], "Alternating colors pay")
	board[Vector2i.RIGHT] = Card.new(3, 3)
	_check(Income.clear(["checker"], {}, result, board, {}, 0, {}, 1).is_empty(), "Two black cards side by side pay nothing")
	board[Vector2i.RIGHT].material = "paw"
	_check(Income.clear(["checker"], {}, result, board, {}, 0, {}, 1).size() == 1, "A paw card fits either color")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
