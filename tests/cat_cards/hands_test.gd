extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Empty = preload("res://tests/support/empty_board.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
const Income = preload("res://src/service/cat_cards/cat_income.gd")
var failures := 0

func _init() -> void:
	_test_solo()
	_test_small()
	_test_selection()
	_test_dragon()
	_test_extended()
	_test_specialists()
	_test_set_specialists()
	_test_steadfast()
	_test_steadfast_held()
	_test_aging()
	_test_stray()
	_test_high_multiplier()
	_test_collector()
	_test_double_take()
	_test_nesting()
	_test_bounty()
	_test_bounty_draw()
	_test_regular()
	print("Hand cats: %d failures" % failures)
	quit(1 if failures else 0)

# 獨奏貓從 x4 起算，第二組得分牌型起每組減一，最低 x1；沒有牌型時維持完整倍率。
func _test_solo() -> void:
	var solo: Dictionary = Catalog.CARDS.solo
	for count in range(1, 6):
		var board := Boards.pairs(count, 9)
		var raw := Scoring.evaluate(board, [])
		var expected: float = maxf(solo.floor, solo.value - solo.fade * (count - 1))
		_check(is_equal_approx(Resolver.resolve(raw, board, ["solo"], {}).total, raw.total * expected), "Solo fades by scoring group count: %d" % count)
	var lone := {Vector2i.ZERO: Card.new(9, 0)}
	var high := Scoring.evaluate(lone, lone.values())
	_check(Resolver.resolve(high, lone, ["solo"], {}).total == high.total * solo.value, "High cards alone keep the full multiplier")
	var board := Boards.pairs(3, 9)
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["champion", "solo"], {})
	_check(result.total == raw.groups[0].score * Boards.value("champion") * solo.value, "Champion leaves one scoring group for solo")

# 小巧貓要求全部有效牌型不超過上限張數，且場上每張牌點數都大於門檻；只有高牌時同樣成立。
func _test_small() -> void:
	var small: Dictionary = Catalog.CARDS.small
	var aces := Boards.row([1, 1], [0, 1])
	var raw := Scoring.evaluate(aces, [])
	_check(Resolver.resolve(raw, aces, ["small"], {}).total == raw.total * small.value, "Aces count as high points")
	var low := aces.duplicate()
	low[Vector2i(5, 5)] = Card.new(small.points, 0)
	raw = Scoring.evaluate(low, [])
	_check(Resolver.resolve(raw, low, ["small"], {}).total == raw.total, "A card at the point threshold blocks the bonus")
	var scattered := Boards.row([9, 11], [0, 1])
	raw = Scoring.evaluate(scattered, scattered.values())
	_check(raw.groups.is_empty() and Resolver.resolve(raw, scattered, ["small"], {}).total == raw.total * small.value, "High cards without hands qualify")
	var four := Boards.row([9, 9, 9, 9], [0, 1, 2, 3])
	raw = Scoring.evaluate(four, [])
	_check(Resolver.resolve(raw, four, ["small"], {}).total == raw.total, "Hands longer than the limit block the bonus")

func _test_selection() -> void:
	var board := Boards.line([8, 8])
	board.merge(Boards.line([9, 9], 2))
	board[Vector2i(5, 5)] = Card.new(2, 0)
	var raw := Scoring.evaluate(board, [])
	var result := Boards.resolve(board, ["champion", "solo", "strays"])
	var expected: float = raw.groups[0].score * Boards.value("champion") * (1 + Boards.value("strays")) * Boards.value("solo")
	_check(result.total == expected, "Champion keeps solo at full strength; strays exclude all recognized cards")
	_check(result.combo == 1 and result.groups[1].score == 0 and not result.groups[1].scoring, "Suppressed groups award neither points nor combo")
	_check(result.groups.size() == raw.groups.size(), "Recognition and stable list indices survive selection")
	_check(result.events[0].kind == "selection" and result.events[0].group == 0, "Selection is visible before scoring")
	board = Boards.line([8, 8])
	board.merge(Boards.line([8, 8], 2, 2))
	result = Boards.resolve(board, ["champion"])
	_check(result.groups[0].scoring and not result.groups[1].scoring, "Original highest ties select the first group")

# 一條龍讓最長的一組乘以張數的固定比例；同長時取原始分數最高、同分在清單前的一組。
func _test_dragon() -> void:
	var rate: float = Boards.value("single_length")
	var board := Boards.line([2, 3, 4, 5, 6, 7])
	board.merge(Boards.line([9, 9], 2))
	var raw := Scoring.evaluate(board, [])
	var result := Boards.resolve(board, ["single_length"])
	var straight: Dictionary = raw.groups.filter(func(g): return g.kind == "straight")[0]
	var expected: float = (raw.base + straight.score * (rate * straight.cells.size() - 1)) * raw.multiplier
	_check(is_equal_approx(result.total, expected), "The longest hand multiplies by half its length")
	board = Boards.line([2, 3, 4, 5, 6])
	board.merge(Boards.line([9, 10, 11, 12, 13], 2))
	raw = Scoring.evaluate(board, [])
	result = Boards.resolve(board, ["single_length"])
	var dragon: Array = result.events.filter(func(e): return e.source == "single_length")
	_check(dragon.size() == 1 and dragon[0].group == 0 and raw.groups[0].score > raw.groups[1].score, "Equal lengths choose the highest original score")
	board = Boards.line([8, 8])
	board.merge(Boards.line([9, 9], 2))
	_check(Boards.resolve(board, ["single_length"]).total == Scoring.evaluate(board, []).total, "Two-card hands multiply by one")

func _test_extended() -> void:
	var minimum: int = Catalog.CARDS.sixfold.rules.extended_min
	var board := Boards.line([2, 3, 4, 5, 6], 0, 0, true)
	_check(Boards.resolve(board, ["sixfold"]).groups.is_empty(), "Five-card straight flush fails modified recognition")
	board = Boards.line([2, 3, 4, 5, 6, 7])
	var raw := Scoring.evaluate(board, [])
	var result := Boards.resolve(board, ["sixfold"])
	_check(result.groups[0].original_score == raw.groups[0].score, "Long bonus remains anchored to the original minimum")
	_check(is_equal_approx(result.total, raw.total * (1 + Boards.value("sixfold"))), "One qualifying group raises the total multiplier once")
	_check(result.groups[0].cells.size() == minimum, "Six-card group qualifies")
	for ranks in [[2, 3, 4, 5, 6, 7], [2, 4, 6, 8, 10, 12]]:
		board = Boards.line(ranks, 0, 0, true)
		raw = Scoring.evaluate(board, [])
		result = Boards.resolve(board, ["sixfold"])
		_check(is_equal_approx(result.total, raw.total * (1 + Boards.value("sixfold"))), "Six-card flush and straight flush raise the total multiplier")
		board.erase(Vector2i(minimum - 1, 0))
		_check(Boards.resolve(board, ["sixfold"]).groups.is_empty(), "Five-card suited hands fail the modified threshold")
	board = Boards.line([2, 3, 4, 5, 6, 7])
	board.merge(Boards.line([2, 4, 6, 8, 10, 12], 2, 0, true))
	board.merge(Boards.line([9, 9], 4))
	raw = Scoring.evaluate(board, [], minimum)
	result = Boards.resolve(board, ["sixfold"])
	var events: Array = result.events.filter(func(e): return e.source == "sixfold")
	_check(is_equal_approx(result.total, raw.total * (1 + 2 * Boards.value("sixfold"))), "Every qualifying group adds to one total multiplier; the pair adds nothing")
	_check(events.size() == 1 and events[0].target == "total", "Qualifying groups combine into one final-stage activation")
	board = Boards.line([2, 2, 3, 4, 5, 6])
	result = Boards.resolve(board, ["sixfold"])
	_check(result.groups.size() == 1 and result.groups[0].kind == "pair", "Recognition threshold applies before priority selection")

# 兩對、三條與同花順的專精貓與既有專精貓相同：第一組起每組都讓同種牌型的倍率增加。
func _test_specialists() -> void:
	var fixtures := {
		"straights": [2, 3, 4, 5, 6], "flushes": [2, 4, 6, 8, 10],
		"houses": [8, 8, 8, 9, 9], "quads": [8, 8, 8, 8],
	}
	for id in fixtures:
		var board := Boards.line(fixtures[id], 0, 0, id == "flushes")
		var second_ranks: Array = fixtures[id].map(func(rank_value): return rank_value + 2)
		board.merge(Boards.line(second_ranks, 2, 1, id == "flushes"))
		var raw := Scoring.evaluate(board, [])
		var result := Boards.resolve(board, [id])
		_check(result.total == raw.total * (1 + raw.combo * Boards.value(id)), "Specialist accumulates every group including the first: " + id)
	var straight_flush := Boards.line([2, 3, 4, 5, 6], 0, 0, true)
	_check(Boards.resolve(straight_flush, ["straights", "flushes"]).total == Scoring.evaluate(straight_flush, []).total, "Formal straight-flush name triggers neither specialist")

# 兩對、三條與同花順的專精貓與既有專精貓相同：第一組起每組都讓同種牌型的倍率增加。
func _test_set_specialists() -> void:
	var fixtures := {"two_pairs": [8, 8, 9, 9], "trips": [8, 8, 8], "straight_flushes": [2, 3, 4, 5, 6]}
	for id in fixtures:
		var suited: bool = id == "straight_flushes"
		var board := Boards.line(fixtures[id], 0, 0, suited)
		board.merge(Boards.line(fixtures[id].map(func(rank_value): return rank_value + 2), 2, 1, suited))
		var raw := Scoring.evaluate(board, [])
		var result := Resolver.resolve(raw, board, [id], {})
		_check(is_equal_approx(result.total, raw.total * (1 + raw.combo * Catalog.CARDS[id].value)), "Specialist counts every group including the first: " + id)
	var four := Boards.line([8, 8, 8, 8])
	_check(Resolver.resolve(Scoring.evaluate(four, []), four, ["trips"], {}).total == Scoring.evaluate(four, []).total, "A four is not a three")
	var house := Boards.line([8, 8, 8, 9, 9])
	_check(Resolver.resolve(Scoring.evaluate(house, []), house, ["two_pairs"], {}).total == Scoring.evaluate(house, []).total, "A full house is not two pair")

# 守成貓：本關有牌型得分、每次結算都保留或升階上次結算的牌型時，過關後總分永久增加，之後的結算都加上；
# 拆散過結算的牌型或整關沒有得分牌型時不成立。
func _test_steadfast() -> void:
	var value: float = Catalog.CARDS.steadfast.value
	var game := Boards.game(["steadfast"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	Boards.stray(game, Vector2i(2, 0), Boards.FIXTURE_RANK)
	game.settle()
	_check(game.memory.clean(), "Upgrading a settled pair to three keeps the level clean")
	Boards.stray(game, Vector2i(3, 0), Boards.FIXTURE_RANK + 5)
	_check(not game.preview().events.any(func(e): return e.source == "steadfast"), "The clearing settlement comes before the growth")
	Boards.clear(game)
	_check(game.cat_state().clean_levels == 1 and game.clear_growth.cats == [{"id": "steadfast", "amount": value}], "A clean level grows once")
	_check(game.preview().events.any(func(e): return e.source == "steadfast" and e.amount == value), "Later settlements add the growth")
	game = Boards.game(["steadfast"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	game.dig(Vector2i.RIGHT)
	Boards.stray(game, Vector2i.RIGHT, Boards.FIXTURE_RANK + 5)
	game.settle()
	Boards.stray(game, Vector2i(2, 0), Boards.FIXTURE_RANK + 3)
	Boards.clear(game)
	_check(game.memory.broken and game.cat_state().clean_levels == 0 and game.clear_growth.cats.is_empty(), "Breaking a settled pair spoils the level")
	game = Boards.game(["steadfast"])
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	Boards.stray(game, Vector2i.RIGHT, Boards.FIXTURE_RANK + 5)
	Boards.clear(game)
	_check(game.cat_state().clean_levels == 0, "A level without scoring groups gives nothing")

# 守成貓只計算取得之後的過關：取得前的乾淨關卡照樣記入整局累積，但不算進守成貓；賣掉再取得時重新起算。
func _test_steadfast_held() -> void:
	var game := Boards.game([])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	Boards.clear(game)
	_check(game.cats.totals.clean_levels == 1 and game.clear_growth.cats.is_empty(), "Clean levels count without the cat")
	game.cats.add("steadfast")
	_check(game.cat_state().clean_levels == 0, "Levels before taking the cat do not count")
	game.cats.accrue({"clean_levels": 2})
	game.cats.remove("steadfast")
	game.cats.add("steadfast")
	_check(game.cat_state().clean_levels == 0, "Taking the cat again starts over")

# 老樹貓：得分牌型每連續得分一次，原始分數 x1.5，上下舖依排別調整倍數；牌型被破壞後從頭計算。
func _test_aging() -> void:
	var game := Boards.game(["old_tree"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var base: float = game.preview().groups[0].original_score
	game.settle()
	Boards.stray(game, Vector2i.LEFT, 13)
	game.settle()
	var aging: float = Catalog.CARDS.old_tree.value
	_check(is_equal_approx(game.preview().groups[0].original_score, base * aging * aging), "Two settlements compound the score")
	game.dig(Vector2i.RIGHT)
	Boards.stray(game, Vector2i.RIGHT, Boards.FIXTURE_RANK)
	_check(game.preview().groups.all(func(g): return g.aging == 1.0), "A broken group starts over")
	var rows: Dictionary = Catalog.CARDS.bunk.rules.row_potency
	_check(is_equal_approx(Modifiers.aging(["old_tree", "bunk"]), Effects.boost("multiply", aging, rows.upper)), "The upper row raises the aging step")
	_check(is_equal_approx(Modifiers.aging(["bunk", "old_tree"]), Effects.boost("multiply", aging, rows.lower)), "The lower row lowers the aging step")

# 流浪貓：場上未參與牌型的牌每次結算都觸發高牌保底分，參與牌型的牌照常只算牌型。
func _test_stray() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["stray"])
	Empty.clear(game)
	game.level = Rules.LEVEL_TARGETS.size()
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	game.board[Vector2i.ZERO].rank = 9
	game.board[Vector2i.RIGHT].rank = 12
	game.settle()
	game.place(game.hand[0], Vector2i(2, 0))
	game.board[Vector2i(2, 0)].rank = 12
	var preview: Dictionary = game.preview()
	_check(preview.high_cards.size() == 1 and preview.high_cards[0].cell == Vector2i.ZERO, "An old stray card triggers the high card again")

# 散兵貓在高牌保底分計入後調整高牌保底分的倍率，各組牌型不受影響。
func _test_high_multiplier() -> void:
	var board := {Vector2i.ZERO: Card.new(9, 0), Vector2i.RIGHT: Card.new(12, 1), Vector2i(3, 0): Card.new(5, 2), Vector2i(4, 0): Card.new(5, 3)}
	var raw := Scoring.evaluate(board, board.values())
	var result := Resolver.resolve(raw, board, ["scattered"], {})
	var high: float = raw.high * (1 + Catalog.CARDS.scattered.value * 2)
	_check(is_equal_approx(result.total, (high + raw.base) * raw.multiplier), "The high card multiplier applies before the groups")
	var empty := {Vector2i.ZERO: Card.new(5, 0), Vector2i.RIGHT: Card.new(5, 1)}
	var paired := Scoring.evaluate(empty, empty.values())
	_check(Resolver.resolve(paired, empty, ["scattered"], {}).total == paired.total, "Without high cards the multiplier stays idle")

# 集郵貓：整局達成過的牌型種類連同本次得分的種類一起計算；Copy Cat 只算變身後第一次達成的種類。
func _test_collector() -> void:
	var board := Boards.line([8, 8])
	board.merge(Boards.line([9, 9, 9], 2))
	var raw := Scoring.evaluate(board, [])
	var state := {"reached_kinds": ["pair", "flush"], "kinds_start": 1}
	var reached := 3
	_check(is_equal_approx(Boards.total(board, ["collector"], state), raw.total * (1 + reached * Boards.value("collector"))), "Past and current kinds count once each")
	var copied := Boards.total(board, ["collector", "copy"], state.merged({"forms": {"copy": "collector"}}))
	_check(is_equal_approx(copied, raw.total * (1 + reached * Boards.value("collector")) * (1 + (reached - state.kinds_start) * Boards.value("collector"))), "Copy Cat counts kinds reached after transforming")

# 雙響貓：本關第一次有新出的牌同時參與兩組不同種類的得分牌型時，這次結算就加上，結算後永久保留；同一關不再累加。
func _test_double_take() -> void:
	var board := Boards.row([8, 8], [0, 1])
	board[Vector2i(0, 1)] = Card.new(8, 2)
	board[Vector2i(0, 2)] = Card.new(8, 3)
	var raw := Scoring.evaluate(board, [])
	var fresh := Boards.resolve(board, ["double_take"], {"played": [board[Vector2i.ZERO]], "double_done": false})
	_check(fresh.double_take and is_equal_approx(fresh.total, raw.total * (1 + Boards.value("double_take"))), "A new crossing card of two kinds counts at once")
	_check(not Boards.resolve(board, ["double_take"], {"played": [board[Vector2i.ZERO]], "double_done": true}).double_take, "Each level counts once")
	_check(not Boards.resolve(board, ["double_take"], {"played": [board[Vector2i.RIGHT]], "double_done": false}).double_take, "The new card must join both groups")
	var game := Boards.game(["double_take"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(0, 2)])
	game.settle()
	_check(game.cats.measures({}).double_takes == 1 and game.level_records.double_done, "Settling keeps the bonus and closes the level")

# 套娃貓：組內連續排列的牌能組成的其他牌型，每種讓該組倍率加一次。
func _test_nesting() -> void:
	var cases := [[[8, 8, 8, 9, 9], false, 3], [[8, 8, 8, 8], false, 2], [[7, 7, 9, 9, 13], true, 2], [[7, 9, 7, 13, 2], true, 0]]
	for case in cases:
		var board := Boards.line(case[0], 0, 0, case[1])
		var raw := Scoring.evaluate(board, [])
		_check(is_equal_approx(Boards.total(board, ["nesting"]), raw.total * (1 + case[2] * Boards.value("nesting"))), "Contiguous runs hold other hands: %s" % str(case[0]))

# 懸賞貓：本關指定的牌型新成立並得分時，這次結算立即給錢；同一組在原位再結算時不再給。
func _test_bounty() -> void:
	var game := Boards.game(["bounty", "copy"])
	game.cats.picks.kind = "pair"
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var money: int = game.money
	game.settle()
	var amount: int = Catalog.CARDS.bounty.rules.bounty
	_check(game.cat_income == [{"id": "bounty", "amount": amount}, {"id": "copy", "amount": amount}] and game.money == money + amount * 2, "A new pair pays the bounty for both holders")
	game.place(game.hand[0], Vector2i(2, 0))
	game.board[Vector2i(2, 0)].rank = 13
	game.settle()
	_check(game.cat_income.is_empty(), "A pair that already stood pays nothing")

# 每關指定的牌型平均抽出，排除前兩關抽過的。
func _test_bounty_draw() -> void:
	var game := Boards.game([])
	var recent: Array = [game.cats.picks.kind]
	for draw in Rules.TEST_SAMPLES:
		game.cats.draw("kind", game._pick_kind)
		_check(not recent.has(game.cats.picks.kind), "A kind is not drawn again within %d levels" % Catalog.PICK_MEMORY)
		recent = (recent + [game.cats.picks.kind]).slice(-Catalog.PICK_MEMORY)

# 老主顧貓：過關時場上有本局得分次數最多的牌型就給錢，同樣多的種類都算。
func _test_regular() -> void:
	var counts := {"pair": 3, "three": 3, "flush": 1}
	var amount: int = Catalog.CARDS.regular.rules.regular
	for case in [["pair", [{"id": "regular", "amount": amount}]], ["three", [{"id": "regular", "amount": amount}]], ["flush", []]]:
		var result := {"groups": [{"scoring": true, "kind": case[0], "cells": [Vector2i.ZERO]}]}
		_check(Income.clear(["regular"], {}, result, {}, counts, 0, {}, 1) == case[1], "Most used kinds pay: %s" % case[0])

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
