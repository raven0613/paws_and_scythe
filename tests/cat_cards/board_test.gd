extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Income = preload("res://src/service/cat_cards/cat_income.gd")
var failures := 0

func _init() -> void:
	_test_geometry()
	_test_island_lord()
	_test_streaks()
	_test_crossroad()
	_test_strays_high()
	_test_blank_space()
	_test_ready_made()
	_test_stretch()
	_test_weaver()
	_test_outlier()
	_test_sprawl()
	print("Board cats: %d failures" % failures)
	quit(1 if failures else 0)

func _test_geometry() -> void:
	var board := Boards.line([8, 8])
	board[Vector2i(0, 2)] = Card.new(2, 0)
	board[Vector2i(-1, 1)] = Card.new(3, 0)
	board[Vector2i(1, 1)] = Card.new(4, 0)
	var raw := Scoring.evaluate(board, [])
	_check(Boards.resolve(board, ["hollow"]).total == raw.total * Boards.value("hollow"), "Four orthogonal neighbors enclose an empty cell")
	board.erase(Vector2i(-1, 1))
	_check(Boards.resolve(board, ["hollow"]).total == Scoring.evaluate(board, []).total, "Three neighbors leave the cell open")
	board[Vector2i(-1, 1)] = Card.new(3, 0)
	board[Vector2i(0, 1)] = Card.new(5, 0)
	_check(Boards.resolve(board, ["hollow"]).total == Scoring.evaluate(board, []).total, "Occupied center is not a hole")
	board = Boards.line([8, 8])
	board.merge(Boards.line([9, 9], 2))
	_check(Boards.resolve(board, ["islands"]).total == Scoring.evaluate(board, []).total, "Two islands are below the strict threshold")
	board.merge(Boards.line([10, 10], 4))
	raw = Scoring.evaluate(board, [])
	_check(Boards.resolve(board, ["islands"]).total == raw.total * Boards.value("islands"), "Three scoring islands activate")
	_check(Boards.resolve(board, ["islands", "champion"]).total == Boards.resolve(board, ["champion"]).total, "Every island needs an eligible scoring group")
	board[Vector2i(0, 6)] = Card.new(2, 0)
	_check(Boards.resolve(board, ["islands"]).total == Scoring.evaluate(board, []).total, "Singleton island prevents activation")

# 島主貓：每座恰好有一組得分牌型的孤島讓總分倍率增加，有兩組的孤島與沒有牌型的孤島不算。
func _test_island_lord() -> void:
	var board := Boards.pairs(2)
	board[Vector2i(0, 4)] = Card.new(9, 0)
	board[Vector2i(1, 4)] = Card.new(9, 1)
	board[Vector2i(0, 5)] = Card.new(9, 2)
	board[Vector2i(4, 0)] = Card.new(5, 0)
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["island_lord"], {})
	_check(is_equal_approx(result.total, raw.total * (1 + Catalog.CARDS.island_lord.value * 2)), "Only islands with a single group count")

# 同一組牌型的連續次數：得分一次加一；紮根貓依同一位置的連續次數加分，換位置時歸零。
func _test_streaks() -> void:
	var game := Boards.game(["rooted"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	Boards.stray(game, Vector2i.LEFT, 13)
	var group: Dictionary = game.preview().groups[0]
	_check(group.streak == 1 and group.stood == 1, "A settled pair keeps its streaks")
	_check(is_equal_approx(group.score, group.original_score + Catalog.CARDS.rooted.value), "The rooted bonus follows the position streak")
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	group = game.preview().groups[0]
	_check(group.streak == 1 and group.stood == 0 and group.score == group.original_score, "Swapping within the pair resets only the position streak")

# 路口貓：同時參與橫向與直向得分牌型的每張交錯牌，總分倍率加一次。
func _test_crossroad() -> void:
	var board := Boards.row([8, 8], [0, 1])
	board[Vector2i(0, 1)] = Card.new(8, 2)
	board[Vector2i(0, 2)] = Card.new(8, 3)
	var raw := Scoring.evaluate(board, [])
	_check(is_equal_approx(Boards.total(board, ["crossroad"]), raw.total * (1 + Boards.value("crossroad"))), "One crossing card raises the total multiplier once")

# 拾荒貓把未參與牌型的牌的分數乘上 value 加進高牌保底分，散兵貓與隱士貓接著放大高牌保底分。
func _test_strays_high() -> void:
	var board := Boards.pairs(1)
	board[Vector2i(5, 5)] = Card.new(2, 0)
	board[Vector2i(7, 7)] = Card.new(13, 1)
	var raw := Scoring.evaluate(board, [])
	var high: float = Boards.value("scavenger") * (board[Vector2i(5, 5)].score() + board[Vector2i(7, 7)].score())
	_check(is_equal_approx(Boards.total(board, ["scavenger"]), (raw.base + high) * raw.multiplier), "Strays add their scaled points to the high floor")
	var scattered: float = 1 + 2 * Boards.value("scattered")
	_check(is_equal_approx(Boards.total(board, ["scattered", "scavenger"]), (raw.base + high * scattered) * raw.multiplier), "Scattered multiplies the scavenged floor")
	var hermit: float = pow(Boards.value("hermit"), 2)
	_check(is_equal_approx(Boards.total(board, ["hermit", "scavenger"]), (raw.base + high * hermit) * raw.multiplier), "Each single-card island compounds the floor")

# 留白貓：場上沒有未參與牌型的牌時，每個剩餘空位讓總分倍率加一次。
func _test_blank_space() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	var slots := Rules.BOARD_LIMIT - board.size()
	_check(is_equal_approx(Boards.total(board, ["blank_space"], {"free_slots": slots}), raw.total * (1 + slots * Boards.value("blank_space"))), "Every free slot counts")
	board[Vector2i(5, 5)] = Card.new(2, 0)
	raw = Scoring.evaluate(board, [])
	_check(Boards.total(board, ["blank_space"], {"free_slots": slots}) == raw.total, "A stray card blocks the bonus")

# 現成貓：含有開局預放牌的牌型 x value。
func _test_ready_made() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	_check(is_equal_approx(Boards.total(board, ["ready_made"], {"presets": [board[Vector2i.ZERO]]}), raw.total * Boards.value("ready_made")), "A hand with a preset card scales")
	_check(Boards.total(board, ["ready_made"], {"presets": []}) == raw.total, "Hands without presets stay")
	var game := Boards.game(["ready_made"])
	_check(game.cat_state().presets == game.presets, "The run reports this level's preset cards")

# 伸展貓：結算時牌陣的寬或高達到門檻就立即給錢。
func _test_stretch() -> void:
	var span: int = Catalog.CARDS.stretch.rules.span
	var result := {"groups": []}
	var board := Boards.line(range(2, 2 + span))
	_check(Income.settlement(["stretch"], {}, result, board, "") == [{"id": "stretch", "amount": Catalog.CARDS.stretch.rules.stretch}], "A wide board pays")
	board.erase(Vector2i(span - 1, 0))
	_check(Income.settlement(["stretch"], {}, result, board, "").is_empty(), "A narrower board pays nothing")

# 編織貓：過關時每 pair 張同時參與橫向與直向得分牌型的交錯牌給一次錢。
func _test_weaver() -> void:
	var rules: Dictionary = Catalog.CARDS.weaver.rules
	var across := {"scoring": true, "kind": "pair", "cells": [Vector2i.ZERO, Vector2i.RIGHT]}
	var down := {"scoring": true, "kind": "pair", "cells": [Vector2i.ZERO, Vector2i.DOWN]}
	var other := {"scoring": true, "kind": "pair", "cells": [Vector2i.RIGHT, Vector2i.ONE]}
	_check(Income.clear(["weaver"], {}, {"groups": [across, down]}, {}, {}, 0, {}, 1).is_empty(), "One crossing card is not enough")
	_check(Income.clear(["weaver"], {}, {"groups": [across, down, other]}, {}, {}, 0, {}, 1) == [{"id": "weaver", "amount": rules.weaver}], "Two crossing cards pay once")

# 離島貓：只有一張牌的孤島不計入容量；在它旁邊放牌時兩張一起計入，超過上限的放牌被拒絕。
func _test_outlier() -> void:
	var game := Boards.game(["outlier"])
	game.board = Boards.line(range(Rules.BOARD_LIMIT - 1).map(func(index: int): return index % 13 + 1))
	game.board[Vector2i(0, 5)] = Card.new(2, 0)
	var card: Card = game.hand[0]
	_check(game.board_count() == Rules.BOARD_LIMIT - 1, "A single-card island stays uncounted")
	_check(game.fits(card, Vector2i(Rules.BOARD_LIMIT - 1, 0)), "Extending the counted row fills the last slot")
	_check(not game.fits(card, Vector2i(0, 4)), "Joining the island counts both cards and overflows")

# 違建貓：放牌不受容量上限；結算後超出的張數每張收 fee 元，錢不夠時改為隨機拆除超出的張數。
func _test_sprawl() -> void:
	var fee: int = Catalog.CARDS.sprawl.rules.fee
	for broke in [false, true]:
		var game := Boards.game(["sprawl"])
		game.board = Boards.line(range(Rules.BOARD_LIMIT + 1).map(func(index: int): return index % 13 + 1))
		_check(game.fits(game.hand[0], Vector2i(-1, 0)), "Capacity no longer limits placement")
		game.place(game.hand[0], Vector2i(-1, 0))
		var excess: int = game.board_count() - game.board_limit()
		game.money = 0 if broke else excess * fee
		game.settle()
		var charged: Dictionary = game.sprawl_fees[0]
		if broke:
			_check(charged.paid == 0 and charged.removed.size() == excess and game.board_count() == game.board_limit(), "Without money the excess cards are demolished")
		else:
			_check(charged.paid == excess * fee and game.money == 0, "The excess cards are paid for")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
