extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
var failures := 0

func _init() -> void:
	var board := _line([8, 8], [0, 1])
	var raw := Scoring.evaluate(board, [])
	var original: float = raw.base
	var matching: float = _value("matching") * board.size()
	var state := {"hand_count": 2, "settlements": 0, "swaps": 0, "digs": 0}
	var result := Resolver.resolve(raw, board, [], state)
	_check(result.total == raw.total, "Zero cats preserve ordinary scoring")
	for ids in [["matching", "alternating"], ["alternating", "matching"]]:
		result = Resolver.resolve(raw, board, ids, state)
		_check(result.total == (original + matching) * _value("alternating"), "Group additions apply before multiplications in any position")
	var lineup := ["matching", "combo", "solo", "growth"]
	result = Resolver.resolve(raw, board, lineup, state)
	var subtotal := original + matching + _value("growth")
	_check(result.total == subtotal * (raw.multiplier + _value("combo")) * _value("solo"), "Group, settlement and total stages apply in order")
	_check(result.events.filter(func(e): return e.source == "growth").size() == 1, "Growth is once per settlement")
	_check(raw.base == original and not raw.has("events"), "Preview leaves source evaluation untouched")
	_check(state.settlements == 0, "Preview never commits growth")
	_check(result == Resolver.resolve(raw, board, lineup, state), "Preview is deterministic")
	_check(result.events[-1].after == result.total, "Event flow ends at the exact score")
	result = Resolver.resolve(raw, board, ["pairs", "reserve", "peace"], state)
	_check(result.total == original * (1 + _value("pairs")) * (1 + state.hand_count * _value("reserve")) + _value("peace"), "Each cat combines its own scale before applying")
	state.digs = 1
	_check(Resolver.resolve(raw, board, ["peace"], state).total == raw.total, "Dig disables untouched bonus")
	state.digs = 0
	state.swaps = 1
	_check(Resolver.resolve(raw, board, ["peace"], state).total == raw.total, "Swap disables untouched bonus")
	state.swaps = 0
	state.settlements = Rules.SETTLEMENTS - 1
	_check(Resolver.resolve(raw, board, ["growth"], state).total == original + Rules.SETTLEMENTS * _value("growth"), "Growth uses confirmed settlement count")
	_test_patterns()
	_test_matching()
	_test_solo()
	_test_small()
	print("Cat resolver: %d failures" % failures)
	quit(1 if failures else 0)

func _test_patterns() -> void:
	var board := _line([9, 9], [0, 1])
	board[Vector2i(0, 1)] = Card.new(9, 2)
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["crossing", "pairs", "small", "variety"], {})
	var expected: float = raw.base * _value("crossing") * (1 + raw.combo * _value("pairs"))
	expected *= (raw.multiplier + _value("variety")) * _value("small")
	_check(result.total == expected, "Crosses score per group, repeated kinds count once for variety")
	board = _line([1, 2, 3, 4, 5, 6], [0, 0, 0, 0, 0, 0])
	raw = Scoring.evaluate(board, [])
	result = Resolver.resolve(raw, board, ["suited", "long"], {})
	_check(result.total == raw.total * _value("suited") * (1 + _value("long")), "Long suited hand scales once per cat")
	_check(Resolver.resolve(raw, board, ["small", "alternating", "pairs", "matching", "unique"], {}).total == raw.total, "Ineligible effects preserve score")
	var empty := Scoring.evaluate({}, [])
	_check(Resolver.resolve(empty, {}, ["solo", "small", "unique", "copy", "reserve"], {}).events.filter(func(e): return not e.source.is_empty()).is_empty(), "Empty board has no vacuous conditional activations")
	# Three spatially separated kinds: pair, three, straight.
	board = _line([8, 8], [0, 1])
	for x in 3:
		board[Vector2i(x, 2)] = Card.new(9, x)
	for x in Rules.EXTENDED_MIN:
		board[Vector2i(x, 4)] = Card.new(x + 2, x % Rules.SUITS.size())
	raw = Scoring.evaluate(board, [])
	result = Resolver.resolve(raw, board, ["unique", "variety"], {})
	_check(result.total == raw.base * (raw.multiplier + raw.combo * _value("variety")) * _value("unique"), "All distinct kinds activate diversity")
	result = Resolver.resolve(raw, board, ["matching", "reserve"], {"hand_count": 2})
	var reserved: int = result.events.filter(func(e): return e.source == "reserve")[0].group
	_check(result.groups[reserved].kind == "straight", "Highest target uses original scores even after earlier cat boosts")
	_check(Catalog.valid_selection([]) and Catalog.valid_selection(["copy"]), "Zero and single selections are valid")
	_check(not Catalog.valid_selection(["copy", "copy"]) and not Catalog.valid_selection(["missing"]), "Duplicate and unknown cats rejected")
	_check(not Catalog.valid_selection(Catalog.CARDS.keys()), "Selection obeys configured capacity")

# 同點貓依該組張數逐張加分，各組加成不同，標籤顯示單位數值。
func _test_matching() -> void:
	for ranks in [[9, 9], [9, 9, 9], [9, 9, 9, 9]]:
		var board := _line(ranks, range(ranks.size()))
		var raw := Scoring.evaluate(board, [])
		var result := Resolver.resolve(raw, board, ["matching"], {})
		_check(result.total == raw.total + _value("matching") * ranks.size(), "Every equal-rank card adds to its group")
	var two_pair := _line([8, 8, 9, 9], [0, 1, 2, 3])
	_check(Resolver.resolve(Scoring.evaluate(two_pair, []), two_pair, ["matching"], {}).total == Scoring.evaluate(two_pair, []).total, "Mixed ranks receive no bonus")
	_check(Catalog.CARDS.matching.get("badge_unit", false), "Badge shows the per-card bonus")

# 獨奏貓從 x4 起算，第二組得分牌型起每組減一，最低 x1；沒有牌型時維持完整倍率。
func _test_solo() -> void:
	var solo: Dictionary = Catalog.CARDS.solo
	for count in range(1, 6):
		var board := _pairs(count)
		var raw := Scoring.evaluate(board, [])
		var expected: float = maxf(solo.floor, solo.value - solo.fade * (count - 1))
		_check(is_equal_approx(Resolver.resolve(raw, board, ["solo"], {}).total, raw.total * expected), "Solo fades by scoring group count: %d" % count)
	var lone := {Vector2i.ZERO: Card.new(9, 0)}
	var high := Scoring.evaluate(lone, lone.values())
	_check(Resolver.resolve(high, lone, ["solo"], {}).total == high.total * solo.value, "High cards alone keep the full multiplier")
	var board := _pairs(3)
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["champion", "solo"], {})
	_check(result.total == raw.groups[0].score * _value("champion") * solo.value, "Champion leaves one scoring group for solo")

# 小巧貓要求全部有效牌型不超過上限張數，且場上每張牌點數都大於門檻；只有高牌時同樣成立。
func _test_small() -> void:
	var small: Dictionary = Catalog.CARDS.small
	var aces := _line([1, 1], [0, 1])
	var raw := Scoring.evaluate(aces, [])
	_check(Resolver.resolve(raw, aces, ["small"], {}).total == raw.total * small.value, "Aces count as high points")
	var low := aces.duplicate()
	low[Vector2i(5, 5)] = Card.new(small.points, 0)
	raw = Scoring.evaluate(low, [])
	_check(Resolver.resolve(raw, low, ["small"], {}).total == raw.total, "A card at the point threshold blocks the bonus")
	var scattered := _line([9, 11], [0, 1])
	raw = Scoring.evaluate(scattered, scattered.values())
	_check(raw.groups.is_empty() and Resolver.resolve(raw, scattered, ["small"], {}).total == raw.total * small.value, "High cards without hands qualify")
	var four := _line([9, 9, 9, 9], [0, 1, 2, 3])
	raw = Scoring.evaluate(four, [])
	_check(Resolver.resolve(raw, four, ["small"], {}).total == raw.total, "Hands longer than the limit block the bonus")

# 各對子放在不同列並以空列隔開，點數各不相同。
func _pairs(count: int) -> Dictionary:
	var board := {}
	for index in count:
		board[Vector2i(0, index * 2)] = Card.new(index + 9, 0)
		board[Vector2i(1, index * 2)] = Card.new(index + 9, 1)
	return board

func _value(id: String) -> float:
	return Catalog.CARDS[id].value

func _line(ranks: Array, suits: Array) -> Dictionary:
	var board := {}
	for i in ranks.size():
		board[Vector2i(i, 0)] = Card.new(ranks[i], suits[i])
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
