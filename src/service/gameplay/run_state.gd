extends "res://src/service/gameplay/cat_run_state.gd"

# 整局流程：開局、每關開始的半成品預放、結算與結算後的材質與印章效果、過關與下一關，以及商店與抽卡機。
# 一關之內的盤面與操作見 board_state.gd 與 level_state.gd，持有的道具與轉換牌的效果見 item_state.gd，貓牌的狀態與觸發見 cat_run_state.gd。
const Aftermath = preload("res://src/service/card_marks/seal_aftermath.gd")
const CatResolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const LevelReward = preload("res://src/service/level_reward/level_reward.gd")
const Shop = preload("res://src/service/shop/shop_state.gd")
const ShopRules = preload("res://src/configs/shop/shop_config.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const PiggyBank = preload("res://src/service/card_marks/piggy_bank.gd")
const PresetShapes = preload("res://src/service/level_preset/preset_shapes.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Presets = preload("res://src/service/level_preset/preset_planner.gd")

var shop = Shop.new()
# 本關與之後 LOOKAHEAD 關的開局形狀，第一項為本關，每項為 {"shape", "cells"}；preset_recipe 為本關預放的半成品。
var layouts: Array = []
var preset_recipe := ""
# 最近一次過關的獎勵明細，過關時立即入帳，進入下一關時清空。
var reward: Dictionary = {}
var level := 1

func start(seed_value: int = -1, selected_cats: Array = [], mode: String = "human", selected_items: Array = []) -> void:
	transaction_started.emit("start", {"mode": mode})
	var valid := cats.select(selected_cats)
	assert(valid, "Invalid cat selection")
	for rng in [deck.rng, shop.rng, cats.rng]:
		if seed_value < 0:
			rng.randomize()
		else:
			rng.seed = seed_value
	level = 1
	money = Config.STARTING_MONEY
	items = selected_items.map(func(item: Dictionary): return item.duplicate())
	hand_bonuses = Config.HAND_BONUSES
	eaten = {}
	hand_counts = {}
	board.clear()
	deck.build()
	layouts.clear()
	for index in mini(ShapeCatalog.LOOKAHEAD + 1, Config.LEVEL_TARGETS.size()):
		layouts.append(PresetShapes.roll(deck.rng))
	_begin_level()
	transaction_completed.emit()

# 每關開始：貓牌變身並抽出本關的項目，清空盤面後把整副牌洗成抽牌堆，貓牌的開局發動之後預放半成品，再補滿手牌。
func _begin_level() -> void:
	_begin_cats()
	_reset_level()
	deck.shuffle_all(board.values())
	last_draw.clear()
	hand = []
	_open_level()
	_lay_presets()
	hand.append_array(_draw(maxi(0, hand_limit - hand.size())))
	reward = {}

# 開局半成品從抽牌堆挑牌放上本關形狀，依序記入 last_draw 供發牌演出，cell 為放上的格子。
# 張數不超過場上剩餘容量，並保留補滿手牌需要的張數。
func _lay_presets() -> void:
	var count := mini(board_limit() - board_count(), deck.draw_pile.size() - (hand_limit - hand.size()))
	var plan := Presets.plan(layouts[0].cells, board, deck.draw_pile, maxi(count, 0), deck.rng, CatRules.extended_min(cats.ids, cats.forms))
	preset_recipe = plan.recipe
	for cell in plan.cards:
		var card: Card = plan.cards[cell]
		deck.draw_pile.erase(card)
		board[cell] = card
		presets.append(card)
		last_draw.append({"card": card, "remaining": deck.draw_pile.size(), "cell": cell})

func target() -> int:
	return Config.LEVEL_TARGETS[level - 1]

func preview() -> Dictionary:
	return PiggyBank.credit(CatResolver.resolve(_evaluate(board), board, cats.ids, cat_state()), ledger.releases)

# 結算入帳後套用貓牌的結算觸發，場上的撲滿依扣除撲滿釋放後的本次得分儲存，確認本次的操作，記下這次的牌型，
# 套用結算後的材質與印章效果，再收違建貓的費用。
func settle(snapshot: Dictionary = {}) -> Dictionary:
	if not can_settle():
		return {}
	last_draw.clear()
	var result := preview() if snapshot.is_empty() else snapshot
	transaction_started.emit("settle", {"result": result})
	score += result.total
	turns_left -= 1
	_settle_cats(result)
	ledger.save(board.values(), result.total - PiggyBank.released(result))
	ledger.releases.clear()
	_confirm_history()
	memory.record(result, board)
	_apply_aftermath(result)
	_charge_sprawl()
	_clear_turn()
	if score >= target():
		_clear_level(result)
	elif turns_left == 0:
		_lose("結算次數已用完")
	else:
		hand.append_array(_draw(hand_limit - hand.size()))
		if hand.is_empty():
			_lose("牌庫耗盡，已無可出的手牌")
		# 每次結算至少要出一張牌；手牌都放不下又無法挖牌時無法再結算。
		elif not hand.any(has_spot) and not can_dig():
			_lose("場上已滿且無法挖牌")
	transaction_completed.emit()
	return result

# 結算後的材質與印章效果：年輪成長、金礦累積、電池倒數，歸零時永久刪除本牌，牌庫達下限時只燒掉印章；最後傳送帶移動牌。
# aftermath 的格式見 seal_aftermath.gd，套用後 burned 與 sealed 改為列出牌，payouts 為燒毀的金礦兌現的金錢。
func _apply_aftermath(result: Dictionary) -> void:
	aftermath = Aftermath.plan(board, result, deletion_room(), ledger.nuggets)
	for entry in aftermath.growth:
		entry.card.bonus += entry.amount
	ledger.mine(aftermath.mining)
	for card in aftermath.countdown:
		card.charges[card.seal_with("burns")] -= 1
	aftermath.sealed = aftermath.sealed.map(func(cell: Vector2i): return board[cell])
	for card in aftermath.sealed:
		card.unseal(card.seal_with("burns"))
	aftermath.payouts = {}
	var burned: Array = []
	for cell in aftermath.burned:
		var held := money
		var card := _remove(cell)
		burned.append(card)
		deck.delete(card)
		if money > held:
			aftermath.payouts[card] = money - held
	aftermath.burned = burned
	for move in aftermath.moves:
		board.erase(move.from)
	for move in aftermath.moves:
		board[move.to] = move.card
	for cell in buried.keys():
		_surface(cell)

# 過關時先依結算後的盤面套用貓牌成長；最終關達標結束整場，其餘關卡套用貓牌的贈與，
# 以過關當下的持有金錢、剩餘結算次數與貓牌給的錢計算獎勵並立即入帳。result 為過關那次結算。
func _clear_level(result: Dictionary) -> void:
	_grow_cats()
	if level == Config.LEVEL_TARGETS.size():
		status = Status.WON
		return
	status = Status.LEVEL_CLEARED
	reward = LevelReward.compute(money, turns_left, _clear_cats(result))
	money += reward.total

func advance() -> bool:
	if status != Status.LEVEL_CLEARED:
		return false
	transaction_started.emit("advance", {})
	level += 1
	layouts.pop_front()
	if level + ShapeCatalog.LOOKAHEAD <= Config.LEVEL_TARGETS.size():
		layouts.append(PresetShapes.roll(deck.rng))
	_begin_level()
	transaction_completed.emit()
	return true

func open_shop() -> void:
	transaction_started.emit("shop_open", {})
	shop.open(cats.ids)
	transaction_completed.emit()

func can_buy(slot: int) -> bool:
	var id: String = shop.offers[slot]
	return status == Status.LEVEL_CLEARED and not id.is_empty() and not cats.is_full() and money >= Market.price(id)

func buy(slot: int) -> bool:
	if not can_buy(slot):
		return false
	transaction_started.emit("buy", {"slot": slot, "cat": shop.offers[slot], "cost": Market.price(shop.offers[slot])})
	money -= Market.price(shop.offers[slot])
	cats.add(shop.take(slot))
	transaction_completed.emit()
	return true

func can_reroll() -> bool:
	return status == Status.LEVEL_CLEARED and money >= shop.reroll_cost()

func reroll() -> bool:
	if not can_reroll():
		return false
	transaction_started.emit("reroll", {"cost": shop.reroll_cost()})
	money -= shop.reroll_cost()
	shop.reroll(cats.ids)
	transaction_completed.emit()
	return true

# 抽卡機以固定價格抽出一張材質或印章的轉換牌，放進轉換牌區。
func can_draw_mark() -> bool:
	return status == Status.LEVEL_CLEARED and not items_full() and money >= ShopRules.GACHA_PRICE

func draw_mark(family: String) -> bool:
	if not can_draw_mark():
		return false
	var item := {"kind": "convert", "id": Marks.pick(shop.rng, family, [])}
	transaction_started.emit("gacha", {"family": family, "item": item, "cost": ShopRules.GACHA_PRICE})
	money -= ShopRules.GACHA_PRICE
	items.append(item)
	transaction_completed.emit()
	return true

# 操作階段與商店期間都可賣出貓牌；效果隨持有清單即時移除。
func can_sell(id: String) -> bool:
	return status in [Status.PLAYING, Status.LEVEL_CLEARED] and cats.ids.has(id)

func sell(id: String) -> bool:
	if not can_sell(id):
		return false
	transaction_started.emit("sell", {"cat": id, "income": Market.sell_price(id)})
	cats.remove(id)
	money += Market.sell_price(id)
	transaction_completed.emit()
	return true

func reorder_cats(ids: Array) -> bool:
	if ids == cats.ids or not cats.can_reorder(ids):
		return false
	transaction_started.emit("reorder", {"cats": ids})
	cats.reorder(ids)
	transaction_completed.emit()
	return true

# 購買並使用只限按下即生效的道具，轉換牌區已滿時也能購買。
func can_buy_item(slot: int, use_now: bool) -> bool:
	var item: Dictionary = shop.item_offers[slot]
	if status != Status.LEVEL_CLEARED or item.is_empty() or money < ItemMarket.price(item):
		return false
	return Items.target(item).is_empty() if use_now else not items_full()

func buy_item(slot: int, use_now: bool) -> bool:
	if not can_buy_item(slot, use_now):
		return false
	var cost := ItemMarket.price(shop.item_offers[slot])
	transaction_started.emit("buy_item", {"slot": slot, "item": shop.item_offers[slot], "cost": cost, "used": use_now})
	money -= cost
	var item: Dictionary = shop.take_item(slot)
	if use_now:
		_eat(item)
	else:
		items.append(item)
	transaction_completed.emit()
	return true
