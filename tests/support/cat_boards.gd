extends RefCounted

# 貓牌測試共用的盤面與結算：純計算的牌列與對子，以及從空盤開局、指定點數放牌的整局狀態。
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Empty = preload("res://tests/support/empty_board.gd")
# 整局狀態的測試放下的牌一律改成這個點數，湊成同點數的牌型。
const FIXTURE_RANK = 8

# 第 y 列由左到右的牌；same_suit 為真時全部是 suit_offset 的花色，否則花色依位置輪替。
static func line(ranks: Array, y := 0, suit_offset := 0, same_suit := false) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, y)] = Card.new(ranks[x], suit_offset if same_suit else (x + suit_offset) % Rules.SUITS.size())
	return board

# 第一列依序指定點數與花色。
static func row(ranks: Array, suits: Array) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, 0)] = Card.new(ranks[x], suits[x])
	return board

# 各對子放在不同列並以空列隔開，點數從 first_rank 起各不相同。
static func pairs(count: int, first_rank := 2) -> Dictionary:
	var board := {}
	for index in count:
		board[Vector2i(0, index * 2)] = Card.new(index + first_rank, 0)
		board[Vector2i(1, index * 2)] = Card.new(index + first_rank, 1)
	return board

static func value(id: String) -> float:
	return Catalog.CARDS[id].value

# 依持有貓牌的辨識修正辨識牌型再結算。
static func resolve(board: Dictionary, ids: Array, state: Dictionary = {}) -> Dictionary:
	return Resolver.resolve(Scoring.evaluate(board, [], Modifiers.extended_min(ids)), board, ids, state)

static func total(board: Dictionary, ids: Array, state: Dictionary = {}) -> float:
	return resolve(board, ids, state).total

# 固定種子從空盤開始的最終關，結算達標時整場結束，方便只觀察一關之內的狀態。
static func game(cats: Array) -> RefCounted:
	var run = Run.new()
	run.start(Rules.TEST_SEED, cats)
	Empty.clear(run)
	run.level = Rules.LEVEL_TARGETS.size()
	return run

static func place(run: RefCounted, cells: Array) -> void:
	for cell in cells:
		run.place(run.hand[0], cell)
	for cell in cells:
		run.board[cell].rank = FIXTURE_RANK

# 放下一張手牌並改成指定點數。
static func stray(run: RefCounted, cell: Vector2i, rank_value: int) -> void:
	run.place(run.hand[0], cell)
	run.board[cell].rank = rank_value

# 把分數補到目標後結算，讓這次結算過關。
static func clear(run: RefCounted) -> void:
	run.score = run.target()
	run.settle()
