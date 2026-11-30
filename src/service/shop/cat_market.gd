extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Config = preload("res://src/configs/shop/shop_config.gd")
const Rarity = preload("res://src/service/shop/rarity_pick.gd")

static func price(id: String) -> int:
	return Config.CAT_PRICES[id]

static func sell_price(id: String) -> int:
	return Config.SELL_PRICES[Catalog.CARDS[id].rarity]

# 每格獨立抽稀有度，從尚未持有、也未在前面格子上架的貓牌中等機率選出；沒有可上架的貓牌時該格為空字串。
static func roll(rng: RandomNumberGenerator, owned: Array, count: int) -> Array:
	var rarities := {}
	for id in Catalog.CARDS:
		rarities[id] = Catalog.CARDS[id].rarity
	var offers: Array = []
	for slot in count:
		offers.append(Rarity.pick(rng, rarities, owned + offers))
	return offers
