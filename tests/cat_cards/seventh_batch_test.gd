extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_stray()
	_test_high_multipliers()
	_test_aloof_growth()
	print("Seventh cat batch: %d failures" % failures)
	quit(1 if failures else 0)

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
	_check(game.cat_state().high_triggers == game.cats.totals.high_triggers + 1, "High card triggers are counted for this settlement")

# 孤傲貓與散兵貓在高牌保底分計入後各自調整高牌保底分的倍率，各組牌型不受影響。
func _test_high_multipliers() -> void:
	var board := {Vector2i.ZERO: Card.new(9, 0), Vector2i.RIGHT: Card.new(12, 1), Vector2i(3, 0): Card.new(5, 2), Vector2i(4, 0): Card.new(5, 3)}
	var raw := Scoring.evaluate(board, board.values())
	var aloof: float = Catalog.CARDS.aloof.value
	var scattered: float = Catalog.CARDS.scattered.value
	var state := {"high_triggers": 10}
	var result := Resolver.resolve(raw, board, ["aloof", "scattered"], state)
	var high: float = raw.high * (1 + aloof * 10) * (1 + scattered * 2)
	_check(is_equal_approx(result.total, (high + raw.base) * raw.multiplier), "High card multipliers apply before the groups")
	var empty := {Vector2i.ZERO: Card.new(5, 0), Vector2i.RIGHT: Card.new(5, 1)}
	var paired := Scoring.evaluate(empty, empty.values())
	_check(Resolver.resolve(paired, empty, ["aloof", "scattered"], state).total == paired.total, "Without high cards the multipliers stay idle")

# 孤傲貓的計數整局累積，結算時提交。
func _test_aloof_growth() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["aloof"])
	Empty.clear(game)
	game.level = Rules.LEVEL_TARGETS.size()
	game.place(game.hand[0], Vector2i.ZERO)
	var triggers: int = game.preview().high_cards.size()
	game.settle()
	_check(game.cats.totals.high_triggers == triggers, "Settling commits the high card triggers")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
