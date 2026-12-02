extends SceneTree

const Config = preload("res://src/configs/shop/shop_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Market = preload("res://src/service/shop/item_market.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const RICH = 1000
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_stock()
	_test_buy()
	_test_capacity()
	_test_use()
	_test_sell()
	print("Item flow tests: %d failures" % failures)
	quit(1 if failures else 0)

func _test_stock() -> void:
	var game := _shopping_run()
	_check(game.shop.item_offers.size() == Config.ITEM_SLOTS, "Opening the shop rolls every item slot")
	var offers: Array = game.shop.item_offers.duplicate(true)
	game.reroll()
	_check(game.shop.item_offers == offers, "Rerolling refreshes only the cats")

func _test_buy() -> void:
	var game := _shopping_run()
	var item := _stock(game, 0)
	_check(game.buy_item(0, false), "Affordable items can be bought")
	_check(game.money == RICH - Market.price(item) and game.items == [item], "Buying pays the price and keeps the item")
	_check(game.hand_bonuses == Rules.HAND_BONUSES, "Held treats wait until used")
	_check(not game.buy_item(0, false) and not game.buy_item(0, true), "Sold slots cannot be bought again")
	_stock(game, 1)
	game.money = Market.price(game.shop.item_offers[1]) - 1
	_check(not game.buy_item(1, false) and not game.buy_item(1, true), "Buying needs enough money")
	var playing = Run.new()
	playing.start(Rules.TEST_SEED)
	Empty.clear(playing)
	playing.money = RICH
	playing.open_shop()
	_stock(playing, 0)
	_check(not playing.buy_item(0, false) and not playing.buy_item(0, true), "The shop only sells after clearing a level")

func _test_capacity() -> void:
	var game := _shopping_run()
	for index in Rules.ITEM_LIMIT:
		_stock(game, 0)
		_check(game.buy_item(0, false), "Items fit up to the limit")
	var item := _stock(game, 0)
	_check(game.items_full() and not game.buy_item(0, false), "A full area blocks keeping another item")
	var held: Array = game.items.duplicate()
	_check(game.buy_item(0, true) and game.items == held, "A full area still allows buying for immediate use")
	_check(game.hand_bonuses[item.id] == Rules.HAND_BONUSES[item.id] + Catalog.TREATS[item.id].upgrade, "Immediate use upgrades the hand")

func _test_use() -> void:
	var game := _shopping_run()
	var first := _stock(game, 0)
	game.buy_item(0, false)
	var second := _stock(game, 1, 1)
	game.buy_item(1, false)
	_check(game.use_item(0) and game.items == [second], "Using consumes only the chosen item")
	_check(game.hand_bonuses[first.id] == Rules.HAND_BONUSES[first.id] + Catalog.TREATS[first.id].upgrade, "Using in the shop upgrades the hand")
	_check(not game.use_item(1), "Missing items cannot be used")
	game.status = Run.Status.LOST
	_check(not game.use_item(0) and not game.sell_item(0), "Finished runs cannot use or sell items")

func _test_sell() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	var item := {"kind": "treat", "id": Catalog.TREATS.keys()[0]}
	game.items = [item]
	var before: int = game.money
	_check(game.sell_item(0) and game.items.is_empty(), "Items can be sold during play")
	_check(game.money == before + Market.sell_price(item) and game.hand_bonuses == Rules.HAND_BONUSES, "Selling pays without upgrading")
	_check(not game.sell_item(0), "Sold items are gone")

func _stock(game: RefCounted, slot: int, index: int = 0) -> Dictionary:
	var item := {"kind": "treat", "id": Catalog.TREATS.keys()[index]}
	game.shop.item_offers[slot] = item
	return item

func _shopping_run() -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.money = RICH
	game.open_shop()
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
