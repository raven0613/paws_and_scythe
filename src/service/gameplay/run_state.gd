extends "res://src/service/gameplay/level_state.gd"

# 整局流程：開局、每關開始的半成品預放、結算、過關與下一關，以及貓牌、商店、抽卡機與道具。一關之內的盤面與操作見 level_state.gd。
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const CatLoadout = preload("res://src/service/cat_cards/cat_loadout.gd")
const CatRules = preload("res://src/service/cat_cards/rule_modifiers.gd")
const CatResolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const ClearGrowth = preload("res://src/service/cat_cards/clear_growth.gd")
const LevelReward = preload("res://src/service/level_reward/level_reward.gd")
const Shop = preload("res://src/service/shop/shop_state.gd")
const ShopRules = preload("res://src/configs/shop/shop_config.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Marks = preload("res://src/service/shop/mark_pick.gd")
const PiggyBank = preload("res://src/service/card_marks/piggy_bank.gd")
const TreatRules = preload("res://src/service/treats/treat_rules.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const PresetShapes = preload("res://src/service/level_preset/preset_shapes.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Presets = preload("res://src/service/level_preset/preset_planner.gd")

var cats = CatLoadout.new()
var shop = Shop.new()
# 轉換牌區持有的道具依取得順序排列，各牌型目前的達成分數由貓點心提高；兩者跨關保留，重新開始時重置。
var items: Array = []
var hand_bonuses: Dictionary = Config.HAND_BONUSES
# 整局各牌型的達成次數：每次結算每一組得分牌型加一次，重新開始時歸零。
var hand_counts: Dictionary = {}
# 本關與之後 LOOKAHEAD 關的開局形狀，第一項為本關，每項為 {"shape", "cells"}；preset_recipe 為本關預放的半成品。
var layouts: Array = []
var preset_recipe := ""
# 最近一次過關的獎勵明細，過關時立即入帳，進入下一關時清空。
var reward: Dictionary = {}
# 本關過關時的貓牌成長，格式見 clear_growth.gd，進入下一關時清空。
var clear_growth: Dictionary = {}
var level := 1

func start(seed_value: int = -1, selected_cats: Array = [], mode: String = "human", selected_items: Array = []) -> void:
	transaction_started.emit("start", {"mode": mode})
	var valid := cats.select(selected_cats)
	assert(valid, "Invalid cat selection")
	if seed_value < 0:
		deck.rng.randomize()
		shop.rng.randomize()
	else:
		deck.rng.seed = seed_value
		shop.rng.seed = seed_value
	level = 1
	money = Config.STARTING_MONEY
	items = selected_items.map(func(item: Dictionary): return item.duplicate())
	hand_bonuses = Config.HAND_BONUSES
	hand_counts = {}
	board.clear()
	deck.build()
	layouts.clear()
	for index in mini(ShapeCatalog.LOOKAHEAD + 1, Config.LEVEL_TARGETS.size()):
		layouts.append(PresetShapes.roll(deck.rng))
	_begin_level()
	transaction_completed.emit()

func _begin_level() -> void:
	cats.begin_level(Config.DECK_SIZE - deck.cards.size())
	_reset_level()
	deck.shuffle_all(board.values())
	last_draw.clear()
	_lay_presets()
	hand = _draw(hand_limit)
	reward = {}
	clear_growth = {}

# 開局半成品從抽牌堆挑牌放上本關形狀，依序記入 last_draw 供發牌演出，cell 為放上的格子。
# 張數不超過場上剩餘容量，並保留補滿手牌需要的張數。
func _lay_presets() -> void:
	var count := mini(board_limit() - board_count(), deck.draw_pile.size() - hand_limit)
	var plan := Presets.plan(layouts[0].cells, board, deck.draw_pile, maxi(count, 0), deck.rng, CatRules.extended_min(cats.ids, cats.forms))
	preset_recipe = plan.recipe
	for cell in plan.cards:
		var card: Card = plan.cards[cell]
		deck.draw_pile.erase(card)
		board[cell] = card
		presets.append(cell)
		last_draw.append({"card": card, "remaining": deck.draw_pile.size(), "cell": cell})

func target() -> int:
	return Config.LEVEL_TARGETS[level - 1]

func board_limit() -> int:
	return CatRules.board_limit(cats.ids, cats.forms)

# 待確認的操作、累積計量與永久刪除也計入；整副牌只會因永久刪除而減少，因此本局的永久刪除數等於整副牌比標準牌庫少的張數。
# steady_digs 為巧手貓本次計入的挖牌次數；整局累積的計量見 cat_loadout.gd。
func cat_state() -> Dictionary:
	var remaining: int = deck.cards.size() - pending_deletions()
	var state := {
		"hand_count": hand.size(), "settlements": cats.settlements,
		"swaps": operation_count("swap"), "digs": operation_count("dig"), "steady_digs": turn_gains.steady_digs,
		"discards_used": Config.DISCARDS - discards_left, "discards_left": discards_left,
		"deletions": Config.DECK_SIZE - remaining, "copied_deletions": Config.DECK_SIZE - remaining - cats.form_starts.deletions,
		"missing_cards": Config.DECK_SIZE - remaining,
		"forms": cats.forms.duplicate(),
	}
	state.merge(cats.measures({"razed_score": turn_gains.razed_score}))
	return state

# 淘汰貓：每關第一次挖牌時，確認後永久刪除挖掉的牌；牌庫達下限時照常進入棄牌堆。
func dig_deletes() -> bool:
	return CatRules.has_rule(cats.ids, cats.forms, "first_dig_deletes") and deletion_room() > 0 \
		and level_digs == 0 and not history.any(func(action: Dictionary): return action.kind == "dig")

# 挖牌前後比較有效牌型：挖掉的牌屬於結算過的得分牌型、挖完後組數沒有減少時 steady 為真；
# 結算過的牌型因這次挖牌失效時，依失效前的原始分數記入 razed，參與過已獎勵牌型的牌不再獎勵。
func _dig_outcome(cell: Vector2i) -> Dictionary:
	var rest := board.duplicate()
	rest.erase(cell)
	var before: Array = _evaluate(board).groups
	var after: Array = _evaluate(rest).groups
	var kept := {}
	for group in after:
		kept[Memory.lineage(group, rest)] = true
	var razed: Array = []
	for group in before:
		var cards: Array = group.cells.map(func(spot: Vector2i): return board[spot])
		if group.streak > 0 and not kept.has(Memory.lineage(group, board)) and not cards.any(func(card: Card): return razed_cards.has(card)):
			razed.append({"amount": group.score, "cards": cards})
	var settled: bool = before.any(func(group: Dictionary): return group.streak > 0 and group.cells.has(cell))
	return {"steady": settled and after.size() >= before.size(), "razed": razed}

# 依目前的貓牌規則與牌型記憶辨識 layout 上的牌型；流浪貓讓場上所有的牌都可以觸發高牌保底分。
func _evaluate(layout: Dictionary) -> Dictionary:
	return Scoring.evaluate(layout, CatRules.high_sources(cats.ids, cats.forms, layout, played), CatRules.extended_min(cats.ids, cats.forms), hand_bonuses, memory, CatRules.aging(cats.ids, cats.forms))

func preview() -> Dictionary:
	return PiggyBank.credit(CatResolver.resolve(_evaluate(board), board, cats.ids, cat_state()), ledger.releases)

# 結算入帳後確認本次的拆遷累積，累計各得分牌型的達成次數，場上的撲滿依扣除撲滿釋放後的本次得分儲存，確認本次的操作，
# 記下這次的牌型，再套用結算後的材質與印章效果。
func settle(snapshot: Dictionary = {}) -> Dictionary:
	if not can_settle():
		return {}
	last_draw.clear()
	var result := preview() if snapshot.is_empty() else snapshot
	transaction_started.emit("settle", {"result": result})
	cats.commit({"razed_score": turn_gains.razed_score})
	score += result.total
	for group in result.groups:
		if group.scoring:
			hand_counts[group.kind] = hand_counts.get(group.kind, 0) + 1
	turns_left -= 1
	ledger.save(board.values(), result.total - PiggyBank.released(result))
	ledger.releases.clear()
	_confirm_history()
	memory.record(result, board)
	_apply_aftermath(result)
	_clear_turn()
	if score >= target():
		_clear_level()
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

# 過關時先依結算後的盤面套用貓牌成長；最終關達標結束整場，其餘關卡以過關當下的持有金錢與剩餘結算次數計算獎勵並立即入帳。
# 過關後 Copy Cat 變回原樣，下一關開始時依當時順序重新變身。
func _clear_level() -> void:
	var clean: bool = memory.clean()
	if clean:
		cats.accrue({ClearGrowth.CLEAN_MEASURE: 1})
	clear_growth = ClearGrowth.plan(cats.ids, cats.forms, board, swapped, memory.scored, clean)
	for entry in clear_growth.cards:
		entry.card.bonus += entry.amount
	if level == Config.LEVEL_TARGETS.size():
		status = Status.WON
		return
	status = Status.LEVEL_CLEARED
	cats.finish_level()
	reward = LevelReward.compute(money, turns_left)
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

func items_full() -> bool:
	return items.size() >= Config.ITEM_LIMIT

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

# 操作階段與商店期間都可賣出持有的道具。
func can_handle_item(index: int) -> bool:
	return status in [Status.PLAYING, Status.LEVEL_CLEARED] and index >= 0 and index < items.size()

func sell_item(index: int) -> bool:
	if not can_handle_item(index):
		return false
	var income := ItemMarket.sell_price(items[index])
	transaction_started.emit("sell_item", {"index": index, "item": items[index], "income": income})
	items.remove_at(index)
	money += income
	transaction_completed.emit()
	return true

# 沒有作用對象的道具在操作階段與商店期間按下使用即生效，並保留至本輪結束。
func can_use_item(index: int) -> bool:
	return can_handle_item(index) and Items.target(items[index]).is_empty()

func use_item(index: int) -> bool:
	if not can_use_item(index):
		return false
	transaction_started.emit("use_item", {"index": index, "item": items[index]})
	_eat(items.pop_at(index))
	transaction_completed.emit()
	return true

func _eat(item: Dictionary) -> void:
	hand_bonuses = TreatRules.upgrade(hand_bonuses, item.id)

# 有作用對象的轉換牌只在操作階段使用；會永久刪除牌的轉換牌在牌庫達下限時停用。
func can_target_item(index: int) -> bool:
	return status == Status.PLAYING and can_handle_item(index) and not Items.target(items[index]).is_empty() \
		and not blocked_by_floor(items[index])

func blocked_by_floor(item: Dictionary) -> bool:
	return Items.definition(item).get("deletes", false) and not deck.can_delete()

# target 為作用的牌，cell 類的轉換牌為場上的空格。
func can_apply_item(index: int, target: Variant) -> bool:
	if not can_target_item(index):
		return false
	var definition := Items.definition(items[index])
	match definition.target:
		"hand":
			return target is Card and hand.has(target)
		"board":
			return target is Card and board.values().has(target)
		"card":
			return target is Card and (hand.has(target) or board.values().has(target)) and _can_mark(definition, target)
		"cell":
			return target is Vector2i and not board.has(target) and not blast_cells(target).is_empty()
	return false

# 已有相同材質或印章的牌不能再蓋；場上的紙箱換成計入容量的材質時，場上需要有空位。
func _can_mark(definition: Dictionary, card: Card) -> bool:
	if definition.has("seal"):
		return not card.has_seal(definition.seal)
	if card.material == definition.material:
		return false
	var counted: bool = not Materials.MATERIALS[definition.material].get("uncounted", false)
	return not (board.values().has(card) and card.uncounted() and counted and is_board_full())

# 炸藥包放在空格時去除的牌：上下左右相鄰、沒有上鎖的牌。
func blast_cells(cell: Vector2i) -> Array:
	var cells: Array = []
	for direction in NEIGHBORS:
		var neighbor: Vector2i = cell + direction
		if board.has(neighbor) and not board[neighbor].locked():
			cells.append(neighbor)
	return cells

# 轉換牌用掉後無法撤銷；作用到場上時先確認前面的放牌、交換與挖牌。
func apply_item(index: int, target: Variant) -> bool:
	if not can_apply_item(index, target):
		return false
	var item: Dictionary = items[index]
	var definition := Items.definition(item)
	var detail := {"index": index, "item": item, "target": target}
	if item.id == "recycle":
		detail.income = Converts.recycle_income(target.points())
	if definition.target == "cell":
		detail.removed = blast_cells(target).map(func(cell: Vector2i): return board[cell])
	transaction_started.emit("use_item", detail)
	items.remove_at(index)
	last_draw.clear()
	if definition.target == "board" or definition.target == "cell" or board.values().has(target):
		_confirm_history()
	if definition.has("material"):
		ledger.drop_material(target)
		ledger.drop_seals(target, target.set_material(definition.material))
	elif definition.has("seal"):
		ledger.drop_seals(target, target.stamp(definition.seal))
	else:
		match item.id:
			"scratch": _scratch(target)
			"recycle":
				deck.delete(_remove(board.find_key(target)))
				money += detail.income
			"dynamite":
				for cell in blast_cells(target):
					_discard_removed(_remove(cell))
	transaction_completed.emit()
	return true

# 貓抓板：永久刪除手牌，並在原槽位補抽一張。
func _scratch(card: Card) -> void:
	var index := hand.find(card)
	deck.delete(card)
	var drawn := _draw(1)
	if drawn.is_empty():
		hand.remove_at(index)
	else:
		hand[index] = drawn[0]
