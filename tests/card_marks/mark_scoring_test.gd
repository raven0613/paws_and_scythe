extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const PAIR = Rules.HAND_BONUSES.pair
var failures := 0

func _init() -> void:
	_test_frame()
	_test_neighbors()
	_test_shadow()
	_test_battery()
	_test_neon()
	_test_bridge()
	print("Mark scoring: %d failures" % failures)
	quit(1 if failures else 0)

# 外框在本牌參與的每組牌型與高牌保底分加分，交叉時兩組各加一次。
func _test_frame() -> void:
	var add: int = Materials.MATERIALS.frame.card_add
	var board := _line([8, 8])
	board[Vector2i.ZERO].material = "frame"
	var raw := Scoring.evaluate(board, [])
	_check(raw.groups[0].score == PAIR + 16 + add and raw.groups[0].mark_add == add, "A frame adds to its pair")
	board[Vector2i.DOWN] = Card.new(8, 2)
	raw = Scoring.evaluate(board, [])
	_check(raw.groups.all(func(group): return group.mark_add == add), "A crossing frame adds to both groups")
	var lone := {Vector2i.ZERO: Card.new(9, 0)}
	lone[Vector2i.ZERO].material = "frame"
	_check(Scoring.evaluate(lone, lone.values()).high == 9 + add, "A frame adds to the high card")

# 天秤讓左右相鄰的牌加分，沙漏讓上下相鄰的牌加分；本牌不加。
func _test_neighbors() -> void:
	var side: int = Seals.SEALS.balance.side_bonus
	var board := _line([8, 8, 8])
	board[Vector2i.RIGHT].set_seal("balance")
	_check(Scoring.evaluate(board, []).groups[0].mark_add == side * 2, "A balance boosts both side neighbors")
	board[Vector2i.RIGHT].set_seal("hourglass")
	_check(Scoring.evaluate(board, []).groups[0].mark_add == 0, "An hourglass skips side neighbors")
	board[Vector2i(1, -1)] = Card.new(8, 3)
	var raw := Scoring.evaluate(board, [])
	var vertical: Dictionary = raw.groups.filter(func(group): return group.direction == Vector2i.DOWN)[0]
	_check(vertical.mark_add == side, "An hourglass boosts the card above it")

# 影子讓本牌在每組再計分一次，連同收到的加分與本牌材質的倍率；高牌保底分同樣兩次。
func _test_shadow() -> void:
	var board := _line([8, 8])
	board[Vector2i.ZERO].set_seal("shadow")
	_check(Scoring.evaluate(board, []).groups[0].score == PAIR + 8 * 3, "A shadow card scores twice")
	board[Vector2i.ZERO].material = "chain"
	var bonus: float = Materials.MATERIALS.chain.group_bonus
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, (PAIR + 8 * 3) * (1 + bonus * 2)), "A shadow repeats its chain bonus")
	var lone := {Vector2i.ZERO: Card.new(9, 0)}
	lone[Vector2i.ZERO].set_seal("shadow")
	lone[Vector2i.ZERO].material = "frame"
	_check(Scoring.evaluate(lone, lone.values()).high == (9 + Materials.MATERIALS.frame.card_add) * 2, "A shadow repeats its high card with the frame")

# 電池讓所在牌型的分數相乘，同組兩顆相加；高牌時只乘本牌的高牌分，不同種的倍率相乘。
func _test_battery() -> void:
	var bonus: float = Seals.SEALS.battery.group_bonus
	var board := _line([8, 8])
	board[Vector2i.ZERO].set_seal("battery")
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, (PAIR + 16) * (1 + bonus)), "A battery multiplies its group")
	board[Vector2i.RIGHT].set_seal("battery")
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, (PAIR + 16) * (1 + bonus * 2)), "Two batteries add their bonuses")
	board[Vector2i.RIGHT].material = "chain"
	var chain: float = Materials.MATERIALS.chain.group_bonus
	_check(is_equal_approx(Scoring.evaluate(board, []).groups[0].score, (PAIR + 16) * (1 + bonus * 2) * (1 + chain)), "Battery and chain multiply")
	var scattered := {Vector2i.ZERO: Card.new(9, 0), Vector2i.RIGHT: Card.new(4, 1)}
	scattered[Vector2i.ZERO].set_seal("battery")
	var high: int = Scoring.evaluate(scattered, scattered.values()).high
	_check(high == roundi(9 * (1 + Seals.SEALS.battery.high_bonus)) + 4, "A battery multiplies only its own high card")

# 霓虹框在本牌參與得分時讓 Combo 倍率增加，每張每次結算一次，影子再加一次；王牌貓不計分的組不算。
func _test_neon() -> void:
	var combo: float = Materials.MATERIALS.neon.combo_add
	var board := _line([8, 8])
	board[Vector2i.DOWN] = Card.new(8, 2)
	board[Vector2i.ZERO].material = "neon"
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, [], {})
	_check(is_equal_approx(result.multiplier, raw.multiplier + combo), "A crossing neon card adds once")
	_check(result.events.filter(func(event): return event.kind == "mark").size() == 1, "The neon boost is one mark event")
	board[Vector2i.ZERO].set_seal("shadow")
	result = Resolver.resolve(Scoring.evaluate(board, []), board, [], {})
	_check(is_equal_approx(result.multiplier, raw.multiplier + combo * 2), "A shadow repeats the neon boost")
	var lone := {Vector2i.ZERO: Card.new(9, 0)}
	lone[Vector2i.ZERO].material = "neon"
	var high := Scoring.evaluate(lone, lone.values())
	_check(is_equal_approx(Resolver.resolve(high, lone, [], {}).total, high.high * (1 + combo)), "A neon high card boosts the combo")
	var split := _line([8, 8])
	split[Vector2i(3, 0)] = Card.new(13, 0)
	split[Vector2i(4, 0)] = Card.new(13, 1)
	split[Vector2i.ZERO].material = "neon"
	var kept := Resolver.resolve(Scoring.evaluate(split, []), split, ["champion"], {})
	_check(kept.events.all(func(event): return event.kind != "mark"), "Groups dropped by the champion give no neon boost")

# 橋樑可以參與或透明：取階級較高的牌型，透明時不算張數與點數；同種牌型時讓橋樑參與。區段兩端的橋樑一律參與。
func _test_bridge() -> void:
	var flush := _line([2, 3, 4, 5, 6, 7], 0, [0, 0, 1, 0, 0, 0])
	flush[Vector2i(2, 0)].set_seal("bridge")
	var group: Dictionary = Scoring.evaluate(flush, []).groups[0]
	_check(group.kind == "flush" and group.cells.size() == 5 and group.span.size() == 6, "A transparent bridge lets the flush pass")
	_check(group.points == 2 + 3 + 5 + 6 + 7, "A transparent bridge adds no points")
	var straight := _line([2, 3, 4, 8, 5, 6])
	straight[Vector2i(3, 0)].set_seal("bridge")
	_check(Scoring.evaluate(straight, []).groups[0].kind == "straight", "A bridge joins the straight across it")
	var four := _line([13, 13, 13, 13])
	four[Vector2i(2, 0)].set_seal("bridge")
	var kept: Dictionary = Scoring.evaluate(four, []).groups[0]
	_check(kept.kind == "four" and kept.cells.size() == 4, "A fitting bridge takes part")
	var edge := _line([8, 8, 9])
	edge[Vector2i(2, 0)].set_seal("bridge")
	_check(Scoring.evaluate(edge, []).groups.size() == 1 and Scoring.evaluate(edge, []).groups[0].kind == "pair", "A bridge at the end joins nothing")
	var cross := _line([8, 4, 8])
	cross[Vector2i.RIGHT].set_seal("bridge")
	cross[Vector2i(1, 1)] = Card.new(4, 2)
	var kinds: Array = Scoring.evaluate(cross, []).groups.map(func(g): return [g.kind, g.direction])
	_check(kinds.has(["pair", Vector2i.RIGHT]) and kinds.has(["pair", Vector2i.DOWN]), "A bridge is transparent across and takes part along the other line")

func _line(ranks: Array, y := 0, suits: Array = []) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, y)] = Card.new(ranks[x], suits[x] if not suits.is_empty() else x % Rules.SUITS.size())
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
