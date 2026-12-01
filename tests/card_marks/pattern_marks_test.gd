extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
var failures := 0

func _init() -> void:
	_test_paw()
	_test_psychedelic()
	_test_chain()
	_test_train()
	_test_mixed_boosts()
	print("Pattern marks: %d failures" % failures)
	quit(1 if failures else 0)

# 貓掌當作任何花色：同花可以補上，交叉時橫向與直向各自判定，紅黑貓視為任一顏色。
func _test_paw() -> void:
	var cells := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	var board := _row([2, 5, 8, 11, 13], [0, 0, 1, 0, 0])
	_check(_kinds(board) == [], "A mixed row has no flush")
	board[cells[2]].material = "paw"
	_check(_kinds(board) == ["flush"], "A paw completes the flush")
	var cross := _row([2, 5, 8, 11, 13], [0, 0, 0, 0, 0])
	cross[cells[2]].material = "paw"
	for y in [1, 2, 3, 4]:
		cross[Vector2i(2, y)] = Card.new([3, 6, 9, 12][y - 1], 1)
	_check(_kinds(cross).count("flush") == 2, "A crossing paw joins flushes of two suits")
	var alternating := {Vector2i.ZERO: Card.new(7, 0), Vector2i.RIGHT: Card.new(7, 3)}
	var raw := Scoring.evaluate(alternating, [])
	_check(Resolver.resolve(raw, alternating, ["alternating"], {}).total == raw.total, "Two black cards do not alternate")
	alternating[Vector2i.RIGHT].material = "paw"
	var bonus: float = Catalog.CARDS.alternating.value
	_check(is_equal_approx(Resolver.resolve(raw, alternating, ["alternating"], {}).total, raw.total * bonus), "A paw counts as either colour")

# 迷幻的點數同時視為原點數與上下一點，A 與 K 相鄰；計分仍取原本的點數。
func _test_psychedelic() -> void:
	var spread: int = Materials.MATERIALS.psychedelic.rank_spread
	var pair := _row([9, 9 + spread], [0, 1])
	_check(_kinds(pair) == [], "Neighbouring ranks are not a pair")
	pair[Vector2i.RIGHT].material = "psychedelic"
	var result := Scoring.evaluate(pair, [])
	_check(_kinds(pair) == ["pair"], "A psychedelic card joins a neighbouring pair")
	_check(result.groups[0].score == Rules.HAND_BONUSES.pair + Card.new(9, 0).points() + Card.new(9 + spread, 0).points(), "Scoring keeps the original points")
	var wrap := _row([1, 13], [0, 1])
	wrap[Vector2i.RIGHT].material = "psychedelic"
	_check(_kinds(wrap) == ["pair"], "King and ace are neighbours")
	var straight := _row([3, 4, 4, 6, 7], [0, 1, 2, 3, 0])
	straight[Vector2i(2, 0)].material = "psychedelic"
	_check(_kinds(straight) == ["straight"], "A psychedelic card fills the gap of a straight")
	var four := _row([13, 13, 13, 13, 12], [0, 1, 2, 3, 0])
	four[Vector2i(4, 0)].material = "psychedelic"
	var long := Scoring.evaluate(four, [])
	_check(long.groups.size() == 1 and long.groups[0].kind == "four" and long.groups[0].cells.size() == Rules.FOUR_SIZE + 1, "A psychedelic card extends a four")
	var raw := Scoring.evaluate(four, [])
	var matching: float = Catalog.CARDS.matching.value
	var expected: float = raw.groups[0].score + matching * four.size()
	_check(is_equal_approx(Resolver.resolve(raw, four, ["matching"], {}).total, expected), "Judged ranks make the group the same rank")
	var house := _row([5, 5, 6, 9, 9], [0, 1, 2, 0, 1])
	house[Vector2i(2, 0)].material = "psychedelic"
	_check(_kinds(house) == ["full_house"], "A psychedelic card completes a full house")

# 鎖鏈讓所在每組牌型分數 ×1.5，同組多張相加，交叉時兩組各算。
func _test_chain() -> void:
	var bonus: float = Materials.MATERIALS.chain.group_bonus
	var board := _row([8, 8, 8], [0, 1, 2])
	var plain: float = Scoring.evaluate(board, []).groups[0].score
	board[Vector2i.ZERO].material = "chain"
	var once: Dictionary = Scoring.evaluate(board, []).groups[0]
	_check(is_equal_approx(once.score, plain * (1 + bonus)) and once.base_score == plain, "One chain multiplies its group")
	board[Vector2i.RIGHT].material = "chain"
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, plain * (1 + 2 * bonus)), "Chains in one group add")
	board[Vector2i(1, 1)] = Card.new(8, 3)
	var crossing := Scoring.evaluate(board, [])
	_check(crossing.groups.all(func(group): return group.boosts.size() == 1), "A crossing chain boosts both groups")

# 列車讓所在整條橫列的橫向牌型與整條直行的直向牌型分數 ×1.5，同一條線上多枚相加。
func _test_train() -> void:
	var bonus: float = Seals.SEALS.train.line_bonus
	var board := _row([8, 8], [0, 1])
	board[Vector2i(4, 0)] = Card.new(2, 0)
	board[Vector2i(4, 1)] = Card.new(2, 1)
	var plain := Scoring.evaluate(board, [])
	board[Vector2i(4, 0)].stamp("train")
	var trained := Scoring.evaluate(board, [])
	var pair: Dictionary = _group(trained, Vector2i.RIGHT)
	_check(is_equal_approx(pair.score, _group(plain, Vector2i.RIGHT).score * (1 + bonus)), "A train boosts horizontal groups across gaps in its row")
	_check(is_equal_approx(_group(trained, Vector2i.DOWN).score, _group(plain, Vector2i.DOWN).score * (1 + bonus)), "A train boosts vertical groups in its column")
	board[Vector2i(5, 0)] = Card.new(11, 2)
	board[Vector2i(5, 0)].stamp("train")
	_check(is_equal_approx(_group(Scoring.evaluate(board, []), Vector2i.RIGHT).score, _group(plain, Vector2i.RIGHT).score * (1 + 2 * bonus)), "Trains on one line add")

# 不同種的材質與印章倍率相乘。
func _test_mixed_boosts() -> void:
	var board := _row([8, 8], [0, 1])
	var plain: float = Scoring.evaluate(board, []).groups[0].score
	board[Vector2i.ZERO].material = "chain"
	board[Vector2i.RIGHT].stamp("train")
	var chain: float = 1 + Materials.MATERIALS.chain.group_bonus
	var train: float = 1 + Seals.SEALS.train.line_bonus
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, plain * chain * train), "Different marks multiply")

func _group(result: Dictionary, direction: Vector2i) -> Dictionary:
	return result.groups.filter(func(group): return group.direction == direction)[0]

func _kinds(board: Dictionary) -> Array:
	return Scoring.evaluate(board, []).groups.map(func(group): return group.kind)

func _row(ranks: Array, suits: Array) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, 0)] = Card.new(ranks[x], suits[x])
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
