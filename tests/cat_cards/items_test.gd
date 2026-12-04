extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
const Income = preload("res://src/service/cat_cards/cat_income.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
var failures := 0

func _init() -> void:
	_test_stamper()
	_test_treats()
	_test_copied_treats()
	_test_miner()
	print("Item cats: %d failures" % failures)
	quit(1 if failures else 0)

# 蓋章貓：場上每張蓋有印章的牌讓總分倍率加一次，雙印章的牌算一張。
func _test_stamper() -> void:
	var board := Boards.pairs(1)
	board[Vector2i.ZERO].material = "double"
	board[Vector2i.ZERO].stamp("train")
	board[Vector2i.ZERO].stamp("hourglass")
	var raw := Scoring.evaluate(board, [])
	_check(is_equal_approx(Boards.total(board, ["stamper"]), raw.total * (1 + Boards.value("stamper"))), "A double-sealed card counts once")

# 嘗鮮貓依吃過的點心種類加 Combo 倍率，貪吃貓依吃過的點心個數加總分倍率，買下前吃的也算。
func _test_treats() -> void:
	var game := Boards.game(["taster", "glutton"])
	game.items = [{"kind": "treat", "id": "pair"}, {"kind": "treat", "id": "pair"}, {"kind": "treat", "id": "three"}]
	for index in game.items.size():
		game.use_item(0)
	var state: Dictionary = game.cat_state()
	_check(state.treats_eaten == 3 and state.treat_kinds == 2, "The run counts treats and their kinds")
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	var expected: float = raw.base * (raw.multiplier + 2 * Boards.value("taster")) * (1 + 3 * Boards.value("glutton"))
	_check(is_equal_approx(Boards.total(board, ["taster", "glutton"], state), expected), "Treat cats read the run counts")

# Copy Cat 變成點心類貓牌時，只算變身之後吃的點心。
func _test_copied_treats() -> void:
	var game = Boards.Run.new()
	game.start(Rules.TEST_SEED, ["glutton"], "human", [{"kind": "treat", "id": "pair"}, {"kind": "treat", "id": "pair"}])
	Boards.Empty.clear(game)
	game.use_item(0)
	game.cats.add("copy")
	game.score = game.target()
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	game.settle()
	game.advance()
	game.use_item(0)
	var state: Dictionary = game.cat_state()
	_check(game.cats.forms.copy == "glutton" and state.treats_eaten == 2 and state.copied_treats_eaten == 1, "Copy Cat counts treats from its transformation")

# 礦工貓：金礦兌現的金錢乘上 mine_rate，Copy Cat 再乘一次；撤銷時退回；過關時場上的金礦自動兌現。
func _test_miner() -> void:
	var rate: int = Catalog.CARDS.miner.rules.mine_rate
	_check(Modifiers.mine_rate(["miner"]) == rate and Modifiers.mine_rate(["miner", "copy"], {"copy": "miner"}) == rate * rate, "Mine rates multiply")
	var game := Boards.game(["miner"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var mine: RefCounted = game.board[Vector2i.RIGHT]
	game.ledger.nuggets[mine] = 3
	var money: int = game.money
	game.dig(Vector2i.RIGHT)
	_check(game.money == money + 3 * rate and game.history.back().paid == 3 * rate, "A dug mine pays at the rate")
	game.undo()
	_check(game.money == money and game.ledger.nuggets[mine] == 3, "Undo returns the payout to the mine")
	var claimed := Income.clear(["miner"], {}, {"groups": []}, game.board, {}, 0, game.ledger.nuggets, rate)
	_check(claimed == [{"id": "miner", "amount": 3 * rate}], "Clearing claims the mines left on the board")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
