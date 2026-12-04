extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0
var climb := {"kind": "convert", "id": "climb"}
var jump := {"kind": "convert", "id": "jump"}

func _init() -> void:
	_test_catalog()
	_test_suits()
	_test_climb()
	_test_jump_targets()
	_test_jump()
	print("Face and jump cards: %d failures" % failures)
	quit(1 if failures else 0)

# 四種花色各一張，作用於最多 SUIT_LIMIT 張手牌或場上的牌；貓爬架與貓跳台依卡表的張數、範圍與價格。
func _test_catalog() -> void:
	for suit in Rules.SUIT_NAMES.size():
		var item := {"kind": "convert", "id": Converts.suit_id(suit)}
		var definition := Items.definition(item)
		_check(definition.name == Rules.SUIT_NAMES[suit] and definition.limit == Converts.SUIT_LIMIT and Items.target(item) == "card", "Suit cards are named after their suit")
		_check(ItemMarket.price(item) == Converts.SUIT_PRICE, "Suit cards use the suit price")
	_check(Items.target(climb) == "card" and Items.target(jump) == "move", "Climb marks cards and jump moves one")

# 換花色：一至 SUIT_LIMIT 張互不重複的牌，已是該花色的牌不能選；手牌與場上的牌可以混選，作用到場上時先確認前面的操作。
func _test_suits() -> void:
	var game = _game([{"kind": "convert", "id": Converts.suit_id(0)}])
	for card in game.hand:
		card.suit = 1
	var spade: Card = game.hand.back()
	spade.suit = 0
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	var picks: Array = [placed] + game.hand.slice(0, Converts.SUIT_LIMIT - 1)
	_check(game.can_apply_item_to(0, picks), "Hand and board cards convert together up to the limit")
	_check(not game.can_apply_item_to(0, [placed] + game.hand.slice(0, Converts.SUIT_LIMIT)), "More cards than the limit are rejected")
	_check(not game.can_apply_item_to(0, [placed, placed]), "A card counts once")
	_check(not game.can_apply_item_to(0, [spade]), "A card already in the suit cannot be picked")
	_check(game.apply_item(0, picks) and picks.all(func(card: Card): return card.suit == 0), "Every picked card turns into the suit")
	_check(game.history.is_empty() and game.items.is_empty(), "A board target confirms earlier operations and spends the card")

# 貓爬架：最多兩張的點數 +1，K 接 A；只換手牌時前面的放牌照常可以撤銷。
func _test_climb() -> void:
	var game = _game([climb])
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	var low: Card = game.hand[0]
	var king: Card = game.hand[1]
	low.rank = 1
	king.rank = Rules.RANKS.size()
	_check(not game.can_apply_item_to(0, game.hand.slice(0, Items.definition(climb).limit + 1)), "Climb accepts at most its limit")
	_check(game.apply_item(0, [low, king]) and low.rank == 2 and king.rank == 1, "Ranks rise by one and the king wraps to the ace")
	_check(game.undo() and game.hand.has(placed), "Hand-only conversions keep earlier placements undoable")

# 貓跳台：要移動的牌在場上、沒有上鎖；先選再按時只選這一張，落點接著點選。
func _test_jump_targets() -> void:
	var game = _game([jump])
	game.place(game.hand[0], Vector2i.ZERO)
	var card: Card = game.board[Vector2i.ZERO]
	_check(game.can_apply_item(0, card) and game.can_apply_item_to(0, [card]), "A board card can be picked to jump")
	_check(not game.can_apply_item(0, game.hand[0]), "Hand cards cannot jump")
	_check(not game.apply_item(0, [card]), "Jumping needs a landing cell")
	card.material = "chain"
	_check(not game.can_apply_item(0, card), "Chained cards cannot jump")

# 落點為場上的牌外圍 rings 圈以內的空格與其他幽靈；移動不消耗次數，原格的幽靈浮上來，落在幽靈上時把它壓住。
func _test_jump() -> void:
	var game = _game([jump, jump.duplicate()])
	game.place(game.hand[0], Vector2i.ZERO)
	var card: Card = game.board[Vector2i.ZERO]
	var rings: int = Items.definition(jump).rings
	var cells: Array = game.jump_cells(0, card)
	_check(cells.has(Vector2i(rings, rings)) and not cells.has(Vector2i(rings + 1, 0)) and not cells.has(Vector2i.ZERO), "Landing cells reach the rings around the board")
	var ghost: Card = game.deck.draw_pile.pop_back()
	ghost.material = "ghost"
	game.board[Vector2i(rings, 0)] = ghost
	_check(game.jump_cells(0, card).has(Vector2i(rings, 0)) and not game.jump_cells(0, ghost).has(Vector2i(rings, 0)), "Other uncovered ghosts can be covered")
	_check(not game.apply_item(0, [card, Vector2i(rings * 3, 0)]), "Cells outside the rings are rejected")
	_check(game.apply_item(0, [card, Vector2i(rings, 0)]), "The card jumps onto the ghost")
	_check(game.board[Vector2i(rings, 0)] == card and game.buried[Vector2i(rings, 0)] == ghost and not game.board.has(Vector2i.ZERO), "The jumping card covers the ghost and leaves its cell")
	_check(game.swaps_used == 0 and game.digs_used == 0 and game.history.is_empty(), "Jumping spends no quota and confirms earlier operations")
	_check(game.apply_item(0, [card, Vector2i.ZERO]), "The card jumps away again")
	_check(game.board[Vector2i(rings, 0)] == ghost and not game.buried.has(Vector2i(rings, 0)), "The ghost surfaces when the card leaves")

func _game(items: Array) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, [], "human", items)
	Empty.clear(game)
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
