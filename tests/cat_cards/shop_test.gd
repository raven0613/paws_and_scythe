extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
var failures := 0

func _init() -> void:
	_test_miser()
	print("Shop cats: %d failures" % failures)
	quit(1 if failures else 0)

# 守財貓：結算開始時每持有 step 元，總分倍率加一次，不滿一個 step 的零頭不算。
func _test_miser() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	var step: int = Catalog.CARDS.miser.step
	var money := step * 4 + step - 1
	_check(is_equal_approx(Boards.total(board, ["miser"], {"money": money}), raw.total * (1 + 4 * Boards.value("miser"))), "Every full step of money counts")
	var game := Boards.game(["miser"])
	_check(game.cat_state().money == game.money, "The run reports the money held")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
