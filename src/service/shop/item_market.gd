extends RefCounted

const Config = preload("res://src/configs/shop/shop_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")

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

static func _pick(rng: RandomNumberGenerator, shown: Array) -> Dictionary:
	var kind := Weighted.pick(rng, Config.ITEM_WEIGHTS)
	var definitions := Items.definitions(kind)
	var weights := {}
	for id in definitions:
		if not shown.has({"kind": kind, "id": id}):
			weights[id] = definitions[id].weight
	return {} if weights.is_empty() else {"kind": kind, "id": Weighted.pick(rng, weights)}
