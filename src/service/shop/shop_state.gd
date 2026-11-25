extends RefCounted

const Config = preload("res://src/configs/shop/shop_config.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")

var rng := RandomNumberGenerator.new()
# 每格為上架的貓牌 ID，已買走的格子為空字串並維持到重骰。
var offers: Array = []
# 每格為上架的道具，空格與已買走的格子為空字典。
var item_offers: Array = []
var rerolls := 0

# 每次進入商店重置重骰費用並重新上架貓牌與道具。
func open(owned: Array) -> void:
	rerolls = 0
	offers = Market.roll(rng, owned, Config.CAT_SLOTS)
	item_offers = ItemMarket.roll(rng, Config.ITEM_SLOTS)

func reroll_cost() -> int:
	return Config.REROLL_BASE + rerolls * Config.REROLL_STEP

# 重骰只重新上架貓牌。
func reroll(owned: Array) -> void:
	rerolls += 1
	offers = Market.roll(rng, owned, Config.CAT_SLOTS)

func take(slot: int) -> String:
	var id: String = offers[slot]
	offers[slot] = ""
	return id

func take_item(slot: int) -> Dictionary:
	var item: Dictionary = item_offers[slot]
	item_offers[slot] = {}
	return item
