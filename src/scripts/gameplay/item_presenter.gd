extends Node

# 串接商店與轉換牌區的道具購買、使用與賣出；忙碌鎖定與金錢演出由 economy_presenter 提供。
signal items_changed
signal hands_upgraded

const ItemMarket = preload("res://src/service/shop/item_market.gd")

var _game: RefCounted
var _economy: Node
var _shop: Control
var _area: Control

func setup(game: RefCounted, economy: Node, shop: Control, area: Control) -> void:
	_game = game
	_economy = economy
	_shop = shop
	_area = area
	_shop.item_buy_requested.connect(_buy)
	_shop.item_use_requested.connect(_buy_and_use)
	_area.use_requested.connect(_use)
	_area.sell_requested.connect(_sell)

# 付款金幣飛進商品格，同時道具飛向轉換牌區的新位置，落地後彈出。
func _buy(slot: int) -> void:
	if _economy.busy or not _game.can_buy_item(slot, false):
		return
	_economy.set_busy(true)
	_pay(slot, false)
	items_changed.emit()
	var view: Control = _area.get_view(_game.items.size() - 1)
	view.hide_for_arrival()
	await _shop.play_buy(_shop.item_slot(slot), view.art_rect())
	view.play_arrival()
	_finish()

# 付款後道具直接在商品格被吃掉，格子接著換成已售出。
func _buy_and_use(slot: int) -> void:
	if _economy.busy or not _game.can_buy_item(slot, true):
		return
	_economy.set_busy(true)
	_pay(slot, true)
	await _shop.item_slot(slot).play_eat()
	_shop.play_sold(_shop.item_slot(slot))
	hands_upgraded.emit()
	_finish()

func _use(index: int) -> void:
	if _economy.busy or not _game.can_handle_item(index):
		return
	_economy.set_busy(true)
	_game.use_item(index)
	await _area.get_view(index).play_eat()
	hands_upgraded.emit()
	_finish()

# 賣出的道具彈起消失並噴出金幣，其餘道具接著滑到新位置。
func _sell(index: int) -> void:
	if _economy.busy or not _game.can_handle_item(index):
		return
	_economy.set_busy(true)
	var view: Control = _area.get_view(index)
	_economy.collect(view.art_rect().get_center(), ItemMarket.sell_price(view.item))
	_game.sell_item(index)
	await view.play_vanish().finished
	items_changed.emit()
	_finish()

func _pay(slot: int, use_now: bool) -> void:
	var cost := ItemMarket.price(_game.shop.item_offers[slot])
	_game.buy_item(slot, use_now)
	_economy.pay(_shop.item_slot(slot).good_rect().get_center(), cost)

func _finish() -> void:
	if _economy.shop_open:
		_shop.refresh(_game)
	_economy.set_busy(false)
