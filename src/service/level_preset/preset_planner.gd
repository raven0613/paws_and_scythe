extends RefCounted

# 開局半成品：依本關形狀從抽牌堆挑出預放牌。半成品依權重排出嘗試順序，第一種湊得出來的就採用；
# 全部湊不出來時放散牌，散牌也湊不出來時隨機放牌。條件只看預放牌彼此，和錨牌一起形成的牌型照常成立。
const Catalog = preload("res://src/configs/level_preset/preset_recipe_catalog.gd")
const Shapes = preload("res://src/service/level_preset/preset_shapes.gd")
const Fill = preload("res://src/service/level_preset/preset_fill.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")

# shape 為本關形狀的格子；錨牌佔住的格子不放牌，其餘格子依形狀順序放到 count 張為止。
# 回傳 {"recipe": 半成品 ID, "cards": {格子: 牌}}，沒有格子可放時 recipe 為空字串。
static func plan(shape: Array[Vector2i], board: Dictionary, pile: Array, count: int, rng: RandomNumberGenerator, extended_min: int) -> Dictionary:
	var cells: Array[Vector2i] = []
	for cell in shape:
		if not board.has(cell) and cells.size() < count:
			cells.append(cell)
	if cells.is_empty():
		return {"recipe": "", "cards": {}}
	var pool := _pool(pile, cells.size())
	var lines := Shapes.lines(shape)
	for id in _order(rng):
		var conditions := Fill.checks(Catalog.RECIPES[id], lines, shape, cells)
		if conditions.is_empty():
			continue
		var cards := Fill.fill(cells, conditions, pool, extended_min)
		if not cards.is_empty():
			return {"recipe": id, "cards": cards}
	var scatter := Fill.fill(cells, [], pool, extended_min)
	if not scatter.is_empty():
		return {"recipe": Catalog.SCATTER, "cards": scatter}
	return {"recipe": Catalog.RANDOM, "cards": Fill.fill(cells, [], pool, extended_min, false)}

# 依權重排出半成品的嘗試順序。
static func _order(rng: RandomNumberGenerator) -> Array:
	var weights := {}
	for id in Catalog.RECIPES:
		weights[id] = Catalog.RECIPES[id].weight
	var order: Array = []
	while not weights.is_empty():
		var id := Weighted.pick(rng, weights)
		order.append(id)
		weights.erase(id)
	return order

# 抽牌堆裡其他牌足夠時，排除從手上打出才發揮作用的牌。
static func _pool(pile: Array, needed: int) -> Array:
	var others := pile.filter(func(card: RefCounted): return not hand_play(card))
	return others if others.size() >= needed else pile

static func hand_play(card: RefCounted) -> bool:
	return Catalog.HAND_PLAY_MATERIALS.any(func(key: String): return card.material_rule(key, false)) \
		or Catalog.HAND_PLAY_SEALS.any(func(key: String): return card.seal_rule(key, null) != null)
