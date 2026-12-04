extends Node

# 持有的貓牌或金錢改變時送出，讓貓牌區與貓牌說明依新的狀態刷新。
signal holdings_changed
signal busy_changed(busy: bool)
signal next_level_requested

const ViewConfig = preload("res://src/configs/shop/shop_view_config.gd")
const Market = preload("res://src/service/shop/cat_market.gd")

var shop_open := false
# 買賣、重骰、使用道具與離場演出期間為真，期間拒絕其他操作。
var busy := false
# 已入帳、金幣仍在飛向金錢的金額；畫面顯示的金錢為實際金額扣除此值。
var _incoming := 0
var _game: RefCounted
var _reward: Control
var _shop: Control
var _cats: Control
var _items: Control
var _money: Control
var _coins: Control
var _level: Control

func setup(game: RefCounted, reward: Control, shop: Control, cats: Control, items: Control, money: Control, coins: Control, level: Control) -> void:
	_game = game
	_reward = reward
	_shop = shop
	_cats = cats
	_items = items
	_money = money
	_coins = coins
	_level = level
	_reward.setup(money, coins)
	_reward.shop_requested.connect(_enter_shop)
	_shop.buy_requested.connect(_buy)
	_shop.reroll_requested.connect(_reroll)
	_shop.next_requested.connect(_leave_shop)
	_cats.sell_requested.connect(_sell)

# 新的一場從起始金錢開始，收起獎勵與商店畫面。
func reset() -> void:
	shop_open = false
	busy = false
	_incoming = 0
	_reward.hide()
	_shop.hide()
	_coins.clear()
	_raise(false)
	_money.set_money(_game.money)

# 頂部資訊列提升到遮罩上方，金錢從加入獎勵前的金額開始逐列入帳。
func present_reward() -> void:
	_money.z_index = ViewConfig.FRONT_LAYER
	var held: int = _game.money - _game.reward.total
	_money.set_money(held)
	_reward.play(_game.level, _game.score, _game.target(), _game.reward, held)

func _enter_shop() -> void:
	_game.open_shop()
	shop_open = true
	_raise(true)
	_shop.open(_game)
	busy_changed.emit(false)

# 付款金幣從金錢飛進商品格，同時卡片飛向貓牌區的新位置，落地後彈出。
func _buy(slot: int) -> void:
	if busy or not _game.can_buy(slot):
		return
	var id: String = _game.shop.offers[slot]
	set_busy(true)
	_game.buy(slot)
	pay(_shop.cat_slot(slot).good_rect().get_center(), Market.price(id))
	holdings_changed.emit()
	var card: Control = _cats.get_card(id)
	card.hide_for_arrival()
	await _shop.play_buy(_shop.cat_slot(slot), card.get_global_rect())
	card.play_arrival()
	_shop.refresh(_game)
	set_busy(false)

func _reroll() -> void:
	var cost: int = _game.shop.reroll_cost()
	if busy or not _game.reroll():
		return
	set_busy(true)
	pay(_shop.reroll_center(), cost)
	holdings_changed.emit()
	await _shop.play_reroll(_game)
	set_busy(false)

# 賣出的貓牌彈起消失並噴出金幣，每枚抵達讓金錢推進一段，其餘貓牌接著滑到新位置。
func _sell(id: String) -> void:
	if busy or not _game.can_sell(id):
		return
	set_busy(true)
	var previous: Array = _game.cats.ids.duplicate()
	collect(_cats.get_card(id).get_global_rect().get_center(), Market.sell_price(id))
	_game.sell(id)
	await _cats.play_vanish(id)
	holdings_changed.emit()
	_cats.slide_from(previous)
	if shop_open:
		_shop.refresh(_game)
	set_busy(false)

func _leave_shop() -> void:
	if busy:
		return
	set_busy(true)
	await _shop.close()
	shop_open = false
	busy = false
	_raise(false)
	next_level_requested.emit()

# 金錢更新為付款後的金額，金幣從金錢飛進 target。
func pay(target: Vector2, amount: int) -> void:
	show_money()
	_coins.launch(_money.money_target(), target, amount, _ignore_coin)

# 金幣從 source 飛進金錢，每枚抵達讓金錢推進一段。
func collect(source: Vector2, amount: int) -> void:
	_incoming += amount
	_coins.launch(source, _money.money_target(), amount, _land.bind(amount))

# 金幣從 source 飛到 target，金錢維持原值；每枚抵達時呼叫 landed(index, count)。
func toss(source: Vector2, target: Vector2, amount: int, landed: Callable) -> void:
	_coins.launch(source, target, amount, landed)

# 金幣從牌的中心飛向金錢，amount 為 0 時不播放。
func collect_from(card: Control, amount: int) -> void:
	if amount > 0:
		collect(card.get_global_transform_with_canvas() * (card.size / 2), amount)

func _land(index: int, count: int, amount: int) -> void:
	_incoming -= amount * (index + 1) / count - amount * index / count
	show_money()

# 金錢跳到實際金額扣除飛行中金幣的數字，例如撤銷去除時退回金礦兌現的金錢。
func show_money() -> void:
	_money.animate_money(_game.money - _incoming)

func _ignore_coin(_index: int, _count: int) -> void:
	pass

func set_busy(value: bool) -> void:
	busy = value
	busy_changed.emit(value)

# 商店期間貓牌區、轉換牌區、頂部資訊列與關卡面板顯示在遮罩上方，可以賣牌、使用道具、查看金錢與開啟等級資訊。
func _raise(front: bool) -> void:
	for node in [_cats, _items, _money, _level]:
		node.z_index = ViewConfig.FRONT_LAYER if front else 0
