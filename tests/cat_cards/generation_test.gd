extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const BoardRules = preload("res://src/service/board/board_rules.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
var failures := 0

func _init() -> void:
	_test_gatekeeper()
	_test_gate_blocked()
	_test_artisan()
	_test_gilder()
	_test_chef()
	print("Generation cats: %d failures" % failures)
	quit(1 if failures else 0)

# 門神貓：每關開始在起始格放一張新的印章牌，算開局預放的牌並永久加入整副牌；Copy Cat 再放一次時起始格已被佔住。
func _test_gatekeeper() -> void:
	var game := _run(["gatekeeper", "copy"])
	var card: Card = game.board.get(BoardConfig.INITIAL_CELL)
	_check(card != null and card.seals.size() == 1 and card.material.is_empty() and game.presets.has(card), "The gate card is a sealed preset")
	_check(game.deck.cards.has(card) and game.deck.cards.size() == Rules.DECK_SIZE + 1, "The gate card joins the deck")
	_check(game.cat_openings.map(func(opening: Dictionary): return opening.kind) == ["placed", "blocked"], "Copy Cat finds the start cell taken")

# 起始格有錨牌時門神貓無法放下，也不產生新的牌。
func _test_gate_blocked() -> void:
	var game := _run(["gatekeeper"])
	game.board[BoardConfig.INITIAL_CELL].stamp("anchor")
	_clear(game)
	game.advance()
	_check(game.cat_openings == [{"id": "gatekeeper", "kind": "blocked", "cell": BoardConfig.INITIAL_CELL}], "An anchor blocks the gate")
	_check(game.deck.cards.size() == Rules.DECK_SIZE + 1, "A blocked gate creates no card")

# 工匠貓：每關開始在手牌加入一張新的材質牌，算在手牌上限內並永久加入整副牌。
func _test_artisan() -> void:
	var game := _run(["artisan"])
	var crafted: Array = game.hand.filter(func(card: Card): return card.id >= Rules.DECK_SIZE)
	_check(crafted.size() == 1 and not crafted[0].material.is_empty() and crafted[0].seals.is_empty(), "A new material card joins the hand")
	_check(game.hand.size() == game.hand_limit and game.deck.cards.has(crafted[0]), "It counts toward the hand and the deck")

# 鍍金貓：過關時為一張沒有材質的單張孤島牌加上本關的材質；本關的材質排除前兩關抽過的。
func _test_gilder() -> void:
	var game := _run(["gilder"])
	Boards.Empty.clear(game)
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	var lone: Card = game.board[Vector2i.ZERO]
	var material: String = game.cats.picks.material
	_clear(game)
	_check(lone.material == material and game.cat_gifts == [{"id": "gilder", "kind": "gild", "card": lone, "material": material}], "The lone card takes this level's material")
	var recent: Array = [game.cats.picks.material]
	for draw in Rules.TEST_SAMPLES:
		game.cats.draw("material", game._pick_material)
		_check(not recent.has(game.cats.picks.material), "A material is not drawn again within %d levels" % Catalog.PICK_MEMORY)
		recent = (recent + [game.cats.picks.material]).slice(-Catalog.PICK_MEMORY)

# 廚師貓：過關時產生本關得分次數最多的牌型的貓點心，轉換牌區已滿時直接吃掉。
func _test_chef() -> void:
	for full in [false, true]:
		var game := _run(["chef"])
		Boards.Empty.clear(game)
		if full:
			for index in Rules.ITEM_LIMIT:
				game.items.append({"kind": "treat", "id": "three"})
		Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
		var bonus: int = game.hand_bonuses.pair
		_clear(game)
		var gift: Dictionary = game.cat_gifts[0]
		_check(gift.item == {"kind": "treat", "id": "pair"} and gift.eaten == full, "The favorite hand becomes a treat")
		_check(game.items.has(gift.item) != full and (game.hand_bonuses.pair > bonus) == full, "A full item area eats the treat at once")

# 第 1 關開局，持有指定的貓牌。
func _run(cats: Array) -> RefCounted:
	var game = Boards.Run.new()
	game.start(Rules.TEST_SEED, cats)
	return game

func _clear(game: RefCounted) -> void:
	if game.played.is_empty():
		Boards.stray(game, _spot(game), Boards.FIXTURE_RANK)
	game.score = game.target()
	game.settle()

func _spot(game: RefCounted) -> Vector2i:
	var cells: Array[Vector2i] = []
	cells.assign(game.board.keys())
	return BoardRules.get_placements(cells, 0, game.start_open()).front()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
