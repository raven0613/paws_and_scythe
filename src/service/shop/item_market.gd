extends RefCounted

const Config = preload("res://src/configs/shop/shop_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const Marks = preload("res://src/service/shop/mark_pick.gd")

static func price(item: Dictionary) -> int:
	return Items.definition(item).price

static func sell_price(item: Dictionary) -> int:
	return Config.ITEM_SELL_PRICES[item.kind]

# 每格獨立抽出類別與品項，抽到沒有可上架品項的類別時該格為空字典。
static func roll(rng: RandomNumberGenerator, count: int) -> Array:
	var offers: Array = []
	for slot in count:
		offers.append(_pick(rng, offers))
	return offers

# 品項依權重抽出；屬於材質、印章或花色的轉換牌合成一項，權重為 FAMILY_WEIGHTS，抽中後再決定種類。同次商店的品項各異。
static func _pick(rng: RandomNumberGenerator, shown: Array) -> Dictionary:
	var kind := Weighted.pick(rng, Config.ITEM_WEIGHTS)
	var definitions := Items.definitions(kind)
	var shown_ids: Array = shown.filter(func(item: Dictionary): return item.get("kind") == kind).map(func(item: Dictionary): return item.id)
	var weights := {}
	for id in definitions:
		var family: String = definitions[id].get("family", "")
		if not family.is_empty():
			weights[family] = Converts.FAMILY_WEIGHTS[family]
		elif not shown_ids.has(id):
			weights[id] = definitions[id].weight
	if weights.is_empty():
		return {}
	var picked := Weighted.pick(rng, weights)
	var id := _member(rng, picked, definitions, shown_ids) if Converts.FAMILY_WEIGHTS.has(picked) else picked
	return {} if id.is_empty() else {"kind": kind, "id": id}

# 材質與印章依各自的抽選規則決定種類，其餘合成一項的轉換牌從還沒上架的品項中等機率選出；沒有可選的品項時回傳空字串。
static func _member(rng: RandomNumberGenerator, family: String, definitions: Dictionary, shown_ids: Array) -> String:
	if Marks.FAMILIES.has(family):
		return Marks.pick(rng, family, shown_ids)
	var members: Array = definitions.keys().filter(func(id: String): return definitions[id].get("family", "") == family and not shown_ids.has(id))
	return "" if members.is_empty() else members[rng.randi_range(0, members.size() - 1)]
