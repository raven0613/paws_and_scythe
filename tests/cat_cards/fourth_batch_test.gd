extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
var failures := 0

func _init() -> void:
	_test_specialists()
	_test_combo_growth()
	print("Fourth cat batch: %d failures" % failures)
	quit(1 if failures else 0)

# 兩對、三條與同花順的專精貓與既有專精貓相同：第一組起每組都讓同種牌型的倍率增加。
func _test_specialists() -> void:
	var fixtures := {"two_pairs": [8, 8, 9, 9], "trips": [8, 8, 8], "straight_flushes": [2, 3, 4, 5, 6]}
	for id in fixtures:
		var suited: bool = id == "straight_flushes"
		var board := _line(fixtures[id], 0, 0, suited)
		board.merge(_line(fixtures[id].map(func(rank_value): return rank_value + 2), 2, 1, suited))
		var raw := Scoring.evaluate(board, [])
		var result := Resolver.resolve(raw, board, [id], {})
		_check(is_equal_approx(result.total, raw.total * (1 + raw.combo * Catalog.CARDS[id].value)), "Specialist counts every group including the first: " + id)
	var four := _line([8, 8, 8, 8])
	_check(Resolver.resolve(Scoring.evaluate(four, []), four, ["trips"], {}).total == Scoring.evaluate(four, []).total, "A four is not a three")
	var house := _line([8, 8, 8, 9, 9])
	_check(Resolver.resolve(Scoring.evaluate(house, []), house, ["two_pairs"], {}).total == Scoring.evaluate(house, []).total, "A full house is not two pair")

# 連環貓讓第二組起每組 Combo 再加倍率，雪球貓依 Combo 數加倍率；王牌貓只留一組 Combo。
func _test_combo_growth() -> void:
	var chain: float = Catalog.CARDS.chain.value
	var snowball: float = Catalog.CARDS.snowball.value
	for count in range(1, 5):
		var board := _pairs(count)
		var raw := Scoring.evaluate(board, [])
		_check(is_equal_approx(_total(board, ["chain"]), raw.base * (raw.multiplier + chain * (count - 1))), "Chain adds from the second combo: %d" % count)
		_check(is_equal_approx(_total(board, ["snowball"]), raw.base * (raw.multiplier + snowball * count)), "Snowball adds every combo: %d" % count)
		_check(is_equal_approx(_total(board, ["chain", "snowball"]), raw.base * (raw.multiplier + chain * (count - 1) + snowball * count)), "Both combo cats stack: %d" % count)
	var board := _pairs(3)
	var champion := _total(board, ["champion"])
	_check(_total(board, ["champion", "chain"]) == champion, "A single kept combo leaves chain at zero")
	_check(is_equal_approx(_total(board, ["champion", "snowball"]), champion * (1 + snowball)), "A single kept combo gives snowball one step")
	var scattered := _line([9, 11])
	var high := Scoring.evaluate(scattered, scattered.values())
	_check(Resolver.resolve(high, scattered, ["chain", "snowball"], {}).total == high.total, "High cards without combos receive no combo bonus")

func _total(board: Dictionary, ids: Array) -> float:
	return Resolver.resolve(Scoring.evaluate(board, []), board, ids, {}).total

# 各對子放在不同列並以空列隔開，點數各不相同。
func _pairs(count: int) -> Dictionary:
	var board := {}
	for index in count:
		board[Vector2i(0, index * 2)] = Card.new(index + 2, 0)
		board[Vector2i(1, index * 2)] = Card.new(index + 2, 1)
	return board

func _line(ranks: Array, y := 0, suit_offset := 0, same_suit := false) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, y)] = Card.new(ranks[x], suit_offset if same_suit else (x + suit_offset) % Rules.SUITS.size())
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
