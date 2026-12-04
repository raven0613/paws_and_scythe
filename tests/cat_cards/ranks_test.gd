extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
var failures := 0

func _init() -> void:
	_test_matching()
	_test_runs()
	print("Rank cats: %d failures" % failures)
	quit(1 if failures else 0)

# 同點貓依該組張數逐張加分，各組加成不同，標籤顯示單位數值。
func _test_matching() -> void:
	for ranks in [[9, 9], [9, 9, 9], [9, 9, 9, 9]]:
		var board := Boards.row(ranks, range(ranks.size()))
		var raw := Scoring.evaluate(board, [])
		var result := Resolver.resolve(raw, board, ["matching"], {})
		_check(result.total == raw.total + Boards.value("matching") * ranks.size(), "Every equal-rank card adds to its group")
	var two_pair := Boards.row([8, 8, 9, 9], [0, 1, 2, 3])
	_check(Resolver.resolve(Scoring.evaluate(two_pair, []), two_pair, ["matching"], {}).total == Scoring.evaluate(two_pair, []).total, "Mixed ranks receive no bonus")
	_check(Catalog.CARDS.matching.get("badge_unit", false), "Badge shows the per-card bonus")

func _test_runs() -> void:
	var fixtures := [
		[[8, 8], 1], [[8, 8, 8], 2], [[8, 8, 8, 8], 3],
		[[8, 8, 9, 9], 2], [[8, 8, 8, 9, 9], 3], [[9, 9, 8, 8, 8], 3],
		[[2, 3, 4, 5, 6], 0], [[8, 9, 8, 9, 8], 0],
	]
	for fixture in fixtures:
		var board := Boards.line(fixture[0])
		var raw := Scoring.evaluate(board, [])
		var result := Boards.resolve(board, ["consecutive"])
		_check(result.total == raw.total + fixture[1] * Boards.value("consecutive"), "Runs count adjacent equal ranks within the adopted group")
		var events: Array = result.events.filter(func(e): return e.source == "consecutive")
		_check(events.size() == (1 if fixture[1] > 0 else 0), "One accumulated addition per group")
	var board := Boards.line([8, 8])
	board[Vector2i(0, 1)] = Card.new(8, 2)
	var raw := Scoring.evaluate(board, [])
	_check(Boards.resolve(board, ["consecutive"]).total == (raw.base + raw.combo * Boards.value("consecutive")) * raw.multiplier, "Crossing runs count independently in each direction")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
