extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
var failures := 0

func _init() -> void:
	_test_deck_size_cats()
	_test_sacrifice_copy()
	_test_island_lord()
	_test_culling()
	print("Fifth cat batch: %d failures" % failures)
	quit(1 if failures else 0)

# 精兵貓在整副牌少於標準牌庫時總分加倍；瘦身貓依少掉的張數讓每組得分牌型加分；獻祭貓依本局的永久刪除數加 Combo 倍率。
func _test_deck_size_cats() -> void:
	var board := _pairs(2)
	var raw := Scoring.evaluate(board, [])
	var full := {"missing_cards": 0, "deletions": 0}
	var thin := {"missing_cards": 3, "deletions": 3}
	_check(Resolver.resolve(raw, board, ["elite"], full).total == raw.total, "A full deck keeps the total")
	_check(is_equal_approx(Resolver.resolve(raw, board, ["elite"], thin).total, raw.total * Catalog.CARDS.elite.value), "A thinner deck doubles the total")
	var slim: float = Catalog.CARDS.slim.value * thin.missing_cards
	_check(is_equal_approx(Resolver.resolve(raw, board, ["slim"], thin).total, (raw.base + slim * raw.combo) * raw.multiplier), "Each scoring group gains per missing card")
	var sacrifice: float = Catalog.CARDS.sacrifice.value * thin.deletions
	_check(is_equal_approx(Resolver.resolve(raw, board, ["sacrifice"], thin).total, raw.base * (raw.multiplier + sacrifice)), "Deletions raise the combo multiplier")

# Copy Cat 連續變成獻祭貓時，永久刪除從第一次變成它的那一關接著計算。
func _test_sacrifice_copy() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["sacrifice", "copy"])
	game.deck.delete(game.deck.draw_pile.back())
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.advance()
	game.deck.delete(game.deck.draw_pile.back())
	var state: Dictionary = game.cat_state()
	_check(state.deletions == 2 and state.copied_deletions == 2, "A Copy Cat that stays the same keeps counting deletions")

# 島主貓：每座恰好有一組得分牌型的孤島讓總分倍率增加，有兩組的孤島與沒有牌型的孤島不算。
func _test_island_lord() -> void:
	var board := _pairs(2)
	board[Vector2i(0, 4)] = Card.new(9, 0)
	board[Vector2i(1, 4)] = Card.new(9, 1)
	board[Vector2i(0, 5)] = Card.new(9, 2)
	board[Vector2i(4, 0)] = Card.new(5, 0)
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["island_lord"], {})
	_check(is_equal_approx(result.total, raw.total * (1 + Catalog.CARDS.island_lord.value * 2)), "Only islands with a single group count")

# 淘汰貓：每關第一次挖牌在確認後永久刪除挖掉的牌，撤銷時資格還原；第二次挖牌照常進入棄牌堆。
func _test_culling() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["culling"])
	game.level = Rules.LEVEL_TARGETS.size()
	for x in 3:
		game.place(game.hand[0], Vector2i(x, 0))
	game.score = Rules.DIG_COST * Rules.DIGS * 2
	var first: Card = game.board[Vector2i.ZERO]
	_check(game.dig_deletes() and game.dig(Vector2i.ZERO) and not game.dig_deletes(), "Only the first dig deletes")
	_check(game.undo() and game.dig_deletes(), "Undo returns the first dig")
	game.dig(Vector2i.ZERO)
	var second: Card = game.board[Vector2i.RIGHT]
	game.dig(Vector2i.RIGHT)
	game.settle()
	_check(not game.deck.cards.has(first) and game.deck.discard_pile.has(second), "The first dug card leaves the deck")
	_check(not game.dig_deletes(), "Later digs in the level keep the card")

# 各對子放在不同列並以空列隔開，點數各不相同。
func _pairs(count: int) -> Dictionary:
	var board := {}
	for index in count:
		board[Vector2i(0, index * 2)] = Card.new(index + 2, 0)
		board[Vector2i(1, index * 2)] = Card.new(index + 2, 1)
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
