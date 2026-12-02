extends SceneTree

const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Treats = preload("res://src/service/treats/treat_rules.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_catalog()
	_test_upgrade()
	_test_scoring()
	_test_tiers()
	_test_run()
	print("Treat upgrades: %d failures" % failures)
	quit(1 if failures else 0)

func _test_catalog() -> void:
	var kinds: Array = Catalog.TREATS.keys()
	kinds.sort()
	var hands: Array = Rules.HAND_ORDER.duplicate()
	hands.sort()
	_check(kinds == hands, "Every hand has exactly one treat")
	for id in Catalog.TREATS:
		_check(ResourceLoader.exists(Catalog.art(id)), "Treat art exists: %s" % id)

func _test_upgrade() -> void:
	for id in Catalog.TREATS:
		var upgraded := Treats.upgrade(Rules.HAND_BONUSES, id)
		for kind in Rules.HAND_BONUSES:
			var expected: int = Rules.HAND_BONUSES[kind] + (Catalog.TREATS[id].upgrade if kind == id else 0)
			_check(upgraded[kind] == expected, "Upgrades raise only their own hand: %s" % id)
		var twice := Treats.upgrade(upgraded, id)
		_check(twice[id] == Rules.HAND_BONUSES[id] + Catalog.TREATS[id].upgrade * 2, "Repeated treats stack")

# 升級後的達成分數就是新的基底，延伸加成以新基底計算。
func _test_scoring() -> void:
	var pair := _line([8, 8], [0, 1])
	var upgraded := Treats.upgrade(Rules.HAND_BONUSES, "pair")
	_check(_score(pair, upgraded) - _score(pair, Rules.HAND_BONUSES) == Catalog.TREATS.pair.upgrade, "Upgraded hands score from the new base")
	var straight := _line([2, 3, 4, 5, 6, 7], [0, 1, 0, 1, 0, 1])
	var longer := Treats.upgrade(Rules.HAND_BONUSES, "straight")
	var growth := 1 + (straight.size() - Rules.EXTENDED_MIN) * Rules.LENGTH_BONUS
	_check(_score(straight, longer) - _score(straight, Rules.HAND_BONUSES) == Catalog.TREATS.straight.upgrade * growth, "Length bonus grows from the new base")
	_check(_score(straight, upgraded) == _score(straight, Rules.HAND_BONUSES), "Other hands keep their base")

# 牌型辨識只依階級，低階牌型升級到高於高階牌型時採用的牌型維持不變。
func _test_tiers() -> void:
	var three := _line([8, 8, 8], [0, 1, 2])
	var bonuses: Dictionary = Rules.HAND_BONUSES
	while bonuses.pair <= bonuses.three:
		bonuses = Treats.upgrade(bonuses, "pair")
	var groups: Array = Scoring.evaluate(three, [], Rules.EXTENDED_MIN, bonuses).groups
	_check(groups.size() == 1 and groups[0].kind == "three", "Recognition follows hand tiers regardless of scores")

func _test_run() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_check(game.hand_bonuses == Rules.HAND_BONUSES and game.items.is_empty(), "A run starts from the base scores without items")
	game.hand = [Card.new(8, 0), Card.new(8, 1), Card.new(5, 2)]
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	var before: float = game.preview().base
	game.items = [{"kind": "treat", "id": "pair"}]
	_check(game.use_item(0), "Treats can be used during play")
	_check(game.preview().base - before == Catalog.TREATS.pair.upgrade, "Preview uses the upgraded base at once")
	var upgraded: Dictionary = game.hand_bonuses
	game.undo()
	_check(game.hand_bonuses == upgraded and game.items.is_empty(), "Undo leaves used treats consumed")
	game.score = game.target()
	game.settle()
	game.advance()
	Empty.clear(game)
	_check(game.level == 2 and game.hand_bonuses == upgraded, "Upgrades persist across levels")
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_check(game.hand_bonuses == Rules.HAND_BONUSES, "A new run resets upgrades")
	var chosen := [{"kind": "treat", "id": "pair"}, {"kind": "treat", "id": "pair"}]
	game.start(Rules.TEST_SEED, [], "test", chosen)
	Empty.clear(game)
	_check(game.items == chosen and game.hand_bonuses == Rules.HAND_BONUSES, "A test run starts with the chosen items unused")
	game.use_item(0)
	_check(game.items.size() == 1 and chosen.size() == 2, "Using items leaves the chosen list intact")
	_check(not is_same(game.items[0], chosen[1]), "Held items are independent copies")

func _score(board: Dictionary, bonuses: Dictionary) -> float:
	return Scoring.evaluate(board, [], Rules.EXTENDED_MIN, bonuses).base

func _line(ranks: Array, suits: Array) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, 0)] = Card.new(ranks[x], suits[x])
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
