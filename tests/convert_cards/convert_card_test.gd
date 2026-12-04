extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Shop = preload("res://src/configs/shop/shop_config.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0
var scratch := {"kind": "convert", "id": "scratch"}
var recycle := {"kind": "convert", "id": "recycle"}
var dynamite := {"kind": "convert", "id": "dynamite"}

func _init() -> void:
	_test_catalog()
	_test_persistent_deck()
	_test_scratch()
	_test_recycle()
	_test_recycle_income()
	_test_floor()
	_test_targets()
	_test_dynamite()
	_test_material_stamp()
	_test_seal_stamp()
	print("Convert cards: %d failures" % failures)
	quit(1 if failures else 0)

func _test_catalog() -> void:
	for material in Materials.MATERIALS:
		var item := {"kind": "convert", "id": Converts.material_id(material)}
		var price: int = Converts.RARITY_PRICES[Materials.MATERIALS[material].rarity] if Materials.MATERIALS[material].has("rarity") else Converts.MATERIAL_PRICE
		_check(ItemMarket.price(item) == price and Items.target(item) == "card", "Material cards follow their price: " + material)
	for seal in Seals.SEALS:
		var item := {"kind": "convert", "id": Converts.seal_id(seal)}
		_check(ItemMarket.price(item) == Converts.RARITY_PRICES[Seals.SEALS[seal].rarity], "Seal cards are priced by rarity: " + seal)
	for id in Converts.CARDS:
		var item := {"kind": "convert", "id": id}
		_check(ItemMarket.price(item) == Converts.CARDS[id].price and ItemMarket.sell_price(item) == Shop.ITEM_SELL_PRICES.convert, "Conversion cards use catalog prices: " + id)
		_check(not Items.target(item).is_empty(), "Conversion cards need a target: " + id)
	_check(Items.target({"kind": "treat", "id": "pair"}).is_empty(), "Treats apply without a target")

# 永久刪除跨關保留，新的一局重建標準牌庫。
func _test_persistent_deck() -> void:
	var game := _game([scratch])
	var deleted: Card = game.hand[0]
	game.apply_item(0, [deleted])
	_check(game.deck.cards.size() == Rules.DECK_SIZE - 1, "Deletion shrinks the run deck")
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.advance()
	Empty.clear(game)
	var held: Array = game.hand + game.deck.draw_pile
	_check(held.size() == Rules.DECK_SIZE - 1 and not held.has(deleted), "The next level shuffles the remaining deck")
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_check(game.deck.cards.size() == Rules.DECK_SIZE, "A new run rebuilds the standard deck")

# 貓抓板：永久刪除手牌並在原槽位補抽，無法撤銷，前面的放牌照常可以撤銷。
func _test_scratch() -> void:
	var game := _game([scratch])
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	var target: Card = game.hand[2]
	var next: Card = game.deck.draw_pile.back()
	_check(not game.can_apply_item(0, placed), "Scratch only targets hand cards")
	_check(game.apply_item(0, [target]), "Scratch deletes a hand card")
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
	var dug: Card = game.board[Vector2i.LEFT]
	game.dig(Vector2i.LEFT)
	var money: int = game.money
	_check(not game.can_apply_item(0, game.hand[0]), "Recycle only targets board cards")
	_check(game.apply_item(0, [first]), "Recycle removes a board card")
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
	_check(not game.can_target_item(0) and not game.apply_item(0, [game.hand[0]]), "Scratch is disabled at the floor")
	_check(not game.apply_item(1, [game.board[Vector2i.ZERO]]), "Recycle is disabled at the floor")
	_check(game.deck.cards.size() == Rules.DECK_FLOOR and game.items.size() == 2, "Rejected uses leave the deck and items unchanged")

# 選牌判定：挖牌與交換只作用於場上的牌；轉換牌只在操作階段可用，不能購買並使用。
func _test_targets() -> void:
	var game := _game([scratch])
	var placed: Card = game.hand[0]
	game.place(placed, Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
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

# 炸藥包放在空格，去除上下左右沒有上鎖的牌並放進棄牌堆；不算挖牌，先確認前面的操作。
func _test_dynamite() -> void:
	var game := _game([dynamite])
	for cell in [Vector2i.ZERO, Vector2i(1, -1), Vector2i(1, 1), Vector2i(2, 0)]:
		game.board[cell] = game.deck.draw_pile.pop_back()
	game.place(game.hand[0], Vector2i.LEFT)
	game.board[Vector2i(2, 0)].material = "chain"
	var target := Vector2i.RIGHT
	_check(not game.can_apply_item(0, Vector2i.ZERO) and not game.can_apply_item(0, Vector2i(5, 5)), "Dynamite needs an empty cell next to a removable card")
	var removed: Array = [game.board[Vector2i(1, -1)], game.board[Vector2i(1, 1)], game.board[Vector2i.ZERO]]
	_check(game.apply_item(0, [target]), "Dynamite blasts around an empty cell")
	_check(removed.all(func(card): return game.deck.discard_pile.has(card) and not game.board.values().has(card)), "Blasted cards move to the discard pile")
	_check(game.board.has(Vector2i(2, 0)) and game.digs_used == 0 and game.history.is_empty(), "Chains stay, digs stay unused and earlier operations are confirmed")

# 材質轉換牌可作用在手牌或場上的牌並取代原本的材質；相同材質的牌不能再蓋，場上滿格時紙箱不能換成計入容量的材質。
func _test_material_stamp() -> void:
	var chain := {"kind": "convert", "id": Converts.material_id("chain")}
	var box := {"kind": "convert", "id": Converts.material_id("box")}
	var game := _game([chain, box])
	var held: Card = game.hand[0]
	_check(game.apply_item(0, [held]) and held.material == "chain", "A material card marks a hand card")
	game.items.insert(0, chain.duplicate())
	_check(not game.can_apply_item(0, held), "The same material cannot be applied twice")
	game.items.remove_at(0)
	game.level = Rules.LEVEL_TARGETS.size()
	for i in Rules.BOARD_LIMIT:
		game.board[Vector2i(i, 0)] = game.deck.draw_pile.pop_back()
	var crate: Card = game.deck.draw_pile.pop_back()
	crate.material = "box"
	game.board[Vector2i(Rules.BOARD_LIMIT, 0)] = crate
	game.items.append(chain.duplicate())
	_check(not game.can_apply_item(1, crate), "A box on a full board keeps its uncounted material")
	_check(game.apply_item(0, [held]) and held.material == "box", "A box replaces the chain")

# 印章轉換牌取代原本的印章，換掉撲滿時清掉它的儲存；蓋上電池時次數從印章目錄開始。
func _test_seal_stamp() -> void:
	var piggy := {"kind": "convert", "id": Converts.seal_id("piggy")}
	var train := {"kind": "convert", "id": Converts.seal_id("train")}
	var battery := {"kind": "convert", "id": Converts.seal_id("battery")}
	var game := _game([piggy, train, battery])
	game.place(game.hand[0], Vector2i.ZERO)
	var card: Card = game.board[Vector2i.ZERO]
	_check(game.apply_item(0, [card]) and card.has_seal("piggy") and game.history.is_empty(), "A seal card marks a board card and confirms earlier operations")
	game.ledger.savings[card] = 10.0
	_check(game.apply_item(0, [card]) and card.has_seal("train") and not game.ledger.savings.has(card), "A new seal replaces the piggy and its savings")
	_check(game.apply_item(0, [card]) and card.charges.battery == Seals.SEALS.battery.charges, "A battery starts its countdown")

func _game(items: Array) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, [], "human", items)
	Empty.clear(game)
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
