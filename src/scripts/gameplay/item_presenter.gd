extends Node

# 串接商店、抽卡機與轉換牌區的道具購買、使用與賣出；忙碌鎖定與金錢演出由 economy_presenter 提供。
# 有作用對象的轉換牌按下使用後交給 gameplay，作用在選好的牌上或進入選牌模式；按下即生效的道具開始生效前送出 instant_use_started。
signal items_changed
signal hands_upgraded
signal target_requested(index: int)
signal instant_use_started

const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const ShopRules = preload("res://src/configs/shop/shop_config.gd")

# 由 gameplay 提供，回傳目前選取的手牌與場上的牌。
var picked: Callable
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
	_shop.gacha_requested.connect(_draw_mark)
	_area.use_requested.connect(_use)
	_area.sell_requested.connect(_sell)
	_area.use_entry = _use_entry

# 按下即生效的道具在操作階段與商店期間可用；轉換牌只在操作階段可用，牌庫達下限時停用刪牌的轉換牌並顯示原因。
# 有選取時，選取要符合這張轉換牌才能按；沒有選取時按下進入選牌模式。
func _use_entry(index: int) -> Dictionary:
	var item: Dictionary = _game.items[index]
	if Items.target(item).is_empty():
		return {"disabled": not _game.can_use_item(index)}
	if _game.blocked_by_floor(item):
		return {"disabled": true, "text": Converts.FLOOR_TEXT, "warning": true}
	var cards: Array = picked.call()
	if cards.is_empty():
		return {"disabled": not _game.can_target_item(index)}
	return {"disabled": not _game.can_apply_item_to(index, cards)}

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

# 付款金幣飛進抽卡按鈕，抽到的轉換牌在抽卡機彈出後飛向轉換牌區，落地後彈出。
func _draw_mark(family: String) -> void:
	if _economy.busy or not _game.can_draw_mark():
		return
	_economy.set_busy(true)
	_game.draw_mark(family)
	_economy.pay(_shop.gacha_center(family), ShopRules.GACHA_PRICE)
	items_changed.emit()
	var view: Control = _area.get_view(_game.items.size() - 1)
	view.hide_for_arrival()
	await _shop.play_gacha(_game.items.back(), view.art_rect())
	view.play_arrival()
	_finish()

func _use(index: int) -> void:
	if _economy.busy:
		return
	if _game.can_target_item(index):
		target_requested.emit(index)
		return
	if not _game.can_use_item(index):
		return
	instant_use_started.emit()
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
