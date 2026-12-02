extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Shop = preload("res://src/configs/shop/shop_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Recorder = preload("res://src/service/run_records/run_recorder.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_draws()
	_test_records()
	print("Gacha: %d failures" % failures)
	quit(1 if failures else 0)

# 抽卡機只在商店期間使用，固定價格，抽到的轉換牌放進轉換牌區，轉換牌區已滿時停用。
func _test_draws() -> void:
	var game := _shop_game()
	_check(game.can_draw_mark(), "The machine works in the shop")
	for family in Shop.GACHA_FAMILIES:
		var money: int = game.money
		_check(game.draw_mark(family), "Drawing succeeds: " + family)
		var item: Dictionary = game.items.back()
		_check(game.money == money - Shop.GACHA_PRICE and Items.definition(item).family == family, "Each draw pays the fixed price and yields its family: " + family)
	_check(game.items_full() and not game.can_draw_mark(), "A full item area stops the machine")
	game.items.clear()
	game.money = Shop.GACHA_PRICE - 1
	_check(not game.draw_mark(Shop.GACHA_FAMILIES[0]), "The machine needs enough money")
	var playing = Run.new()
	playing.start(Rules.TEST_SEED)
	Empty.clear(playing)
	playing.money = Shop.GACHA_PRICE
	_check(not playing.can_draw_mark(), "The machine is closed during play")

# 抽卡記為購買支出，並計入該品項的購買次數。
func _test_records() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.open_shop()
	game.money = Shop.GACHA_PRICE
	game.draw_mark(Shop.GACHA_FAMILIES[0])
	var doc: Dictionary = log.document()
	var item: Dictionary = game.items.back()
	_check(doc.events.back().kind == "gacha" and doc.summary.money.purchase == Shop.GACHA_PRICE, "Draws count as purchases")
	_check(doc.summary.items[item.kind][item.id].bought == 1, "Draws count toward the item")

func _shop_game() -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.open_shop()
	game.money = Shop.GACHA_PRICE * Rules.ITEM_LIMIT
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
