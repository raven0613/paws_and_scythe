extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Shop = preload("res://src/configs/shop/shop_config.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
var failures := 0
var scratch := {"kind": "convert", "id": "scratch"}
var recycle := {"kind": "convert", "id": "recycle"}

func _init() -> void:
	_test_catalog()
	_test_persistent_deck()
	_test_scratch()
	_test_recycle()
	_test_recycle_income()
	_test_floor()
	_test_targets()
	print("Convert cards: %d failures" % failures)
	quit(1 if failures else 0)

func _test_catalog() -> void:
	for id in Converts.CARDS:
		var item := {"kind": "convert", "id": id}
		_check(ItemMarket.price(item) == Converts.CARDS[id].price and ItemMarket.sell_price(item) == Shop.ITEM_SELL_PRICES.convert, "Conversion cards use catalog prices: " + id)
		_check(not Items.target(item).is_empty(), "Conversion cards need a target: " + id)
	_check(Items.target({"kind": "treat", "id": "pair"}).is_empty(), "Treats apply without a target")

# 永久刪除跨關保留，新的一局重建標準牌庫。
func _test_persistent_deck() -> void:
	var game := _game([scratch])
	var deleted: Card = game.hand[0]
	game.apply_item(0, deleted)
	_check(game.deck.cards.size() == Rules.DECK_SIZE - 1, "Deletion shrinks the run deck")
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.advance()
	var held: Array = game.hand + game.deck.draw_pile
	_check(held.size() == Rules.DECK_SIZE - 1 and not held.has(deleted), "The next level shuffles the remaining deck")
	game.start(Rules.TEST_SEED)
	_check(game.deck.cards.size() == Rules.DECK_SIZE, "A new run rebuilds the standard deck")

# 貓抓板：永久刪除手牌並在原槽位補抽，無法撤銷，前面的放牌照常可以撤銷。
func _test_scratch() -> void:
	var game := _game([scratch])
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	var target: Card = game.hand[2]
	var next: Card = game.deck.draw_pile.back()
	_check(not game.can_apply_item(0, placed), "Scratch only targets hand cards")
	_check(game.apply_item(0, target), "Scratch deletes a hand card")
	_check(game.hand[2] == next and game.hand.size() == Rules.HAND_LIMIT - 1, "The replacement fills the same slot")
	_check(not game.deck.cards.has(target) and game.items.is_empty(), "The card leaves the deck and the item is spent")
	_check(game.last_draw.size() == 1 and game.last_draw[0].card == next, "The replacement is dealt")
	_check(game.undo() and game.hand[0] == placed and not game.hand.has(target), "Undo restores placements without the deleted card")
	_check(not game.undo(), "Using a conversion card leaves no undo record")

# 回收桶：先確認前面的操作，再去除並永久刪除場上的牌，依點數入帳。
func _test_recycle() -> void:
	var game := _game([recycle])
	var first: Card = game.hand[0]
	var second: Card = game.hand[1]
	game.place(first, Vector2i.ZERO)
	game.place(second, Vector2i.RIGHT)
	game.place(game.hand[0], Vector2i.LEFT)
	game.score = Rules.DIG_COST
	var dug: Card = game.board[Vector2i.LEFT]
	game.dig(Vector2i.LEFT)
	var money: int = game.money
	_check(not game.can_apply_item(0, game.hand[0]), "Recycle only targets board cards")
	_check(game.apply_item(0, first), "Recycle removes a board card")
	_check(not game.board.values().has(first) and not game.deck.cards.has(first), "The card leaves the board and the deck")
	_check(game.money == money + Converts.recycle_income(first.points()), "Recycle pays by card points")
	_check(game.history.is_empty() and not game.undo(), "Recycle confirms earlier operations")
	_check(game.deck.discard_pile.has(dug) and game.digs_used == 1, "Confirmed digs move to the discard pile and keep their quota")
	_check(game.played.has(second) and game.can_settle(), "Played cards stay counted for this settlement")

func _test_recycle_income() -> void:
	var cases := {1: 4, 13: 4, 11: 3, 9: 3, 8: 2, 5: 1, 4: 1, 2: 0}
	for rank_value in cases:
		_check(Converts.recycle_income(Card.new(rank_value, 0).points()) == cases[rank_value], "Recycle rounds down for rank %d" % rank_value)

# 牌庫達下限時，刪牌的轉換牌停用。
func _test_floor() -> void:
	var game := _game([scratch, recycle])
	game.place(game.hand[0], Vector2i.ZERO)
	while game.deck.cards.size() > Rules.DECK_FLOOR:
		game.deck.delete(game.deck.draw_pile.back())
	_check(game.blocked_by_floor(scratch) and game.blocked_by_floor(recycle), "Both deleting cards stop at the floor")
	_check(not game.can_target_item(0) and not game.apply_item(0, game.hand[0]), "Scratch is disabled at the floor")
	_check(not game.apply_item(1, game.board[Vector2i.ZERO]), "Recycle is disabled at the floor")
	_check(game.deck.cards.size() == Rules.DECK_FLOOR and game.items.size() == 2, "Rejected uses leave the deck and items unchanged")

# 選牌判定：挖牌與交換只作用於場上的牌；轉換牌只在操作階段可用，不能購買並使用。
func _test_targets() -> void:
	var game := _game([scratch])
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	game.score = Rules.SWAP_COSTS[0] + Rules.DIG_COST
	_check(game.can_dig_card(placed) and game.can_swap_card(placed), "Board cards can be dug and swapped")
	_check(not game.can_dig_card(game.hand[0]) and not game.can_swap_card(game.hand[0]), "Hand cards cannot be dug or swapped")
	_check(not game.can_use_item(0) and not game.use_item(0), "Conversion cards need a target")
	game.score = game.target()
	game.settle()
	_check(game.status == Run.Status.LEVEL_CLEARED and not game.can_target_item(0), "Conversion cards are unusable in the shop")
	_check(game.can_handle_item(0), "Conversion cards can still be sold in the shop")
	game.open_shop()
	game.shop.item_offers = [recycle.duplicate(), {}]
	game.money = ItemMarket.price(recycle)
	_check(not game.can_buy_item(0, true), "Conversion cards cannot be bought for immediate use")
	game.sell_item(0)
	_check(game.can_buy_item(0, false), "Conversion cards can be bought into the item area")

func _game(items: Array) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, [], "human", items)
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
