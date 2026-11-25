extends SceneTree

const Config = preload("res://src/configs/shop/shop_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Market = preload("res://src/service/shop/item_market.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const SAMPLES = 6000
const TOLERANCE = 0.025
var failures := 0

func _init() -> void:
	_test_catalog()
	_test_prices()
	_test_weighted_pick()
	_test_offers()
	_test_distribution()
	print("Item market tests: %d failures" % failures)
	quit(1 if failures else 0)

func _test_prices() -> void:
	for id in Catalog.TREATS:
		var item := {"kind": "treat", "id": id}
		_check(Market.price(item) == Catalog.TREATS[id].price, "Treats use their own price: %s" % id)
		_check(Market.sell_price(item) == Config.ITEM_SELL_PRICES.treat, "Sell price follows the item kind: %s" % id)
		_check(Market.sell_price(item) < Market.price(item), "Selling returns less than buying: %s" % id)

func _test_catalog() -> void:
	_check(Items.all().size() == Catalog.TREATS.size(), "Every treat is listed as an item")
	for item in Items.all():
		_check(Items.definition(item) == Catalog.TREATS[item.id], "Items resolve to their definition: %s" % item.id)
		_check(ResourceLoader.exists(Items.art(item)), "Items have art: %s" % item.id)
		_check(Items.summary(item).contains(str(Catalog.TREATS[item.id].upgrade)), "Summaries state the upgrade: %s" % item.id)

func _test_weighted_pick() -> void:
	var rng := _rng()
	for sample in Rules.TEST_SAMPLES:
		_check(Weighted.pick(rng, {"never": 0, "always": 1, "last": 0}) == "always", "Zero weights are never picked")

func _test_offers() -> void:
	var rng := _rng()
	for sample in SAMPLES:
		var offers := Market.roll(rng, Config.ITEM_SLOTS)
		_check(offers.size() == Config.ITEM_SLOTS, "Every slot gets a result")
		var stocked: Array = offers.filter(func(item): return not item.is_empty())
		for index in stocked.size():
			_check(Items.all().has(stocked[index]), "Only stocked items are offered")
			_check(stocked.find(stocked[index]) == index, "One visit offers different items")
	_check(Market.roll(_rng(), Config.ITEM_SLOTS) == Market.roll(_rng(), Config.ITEM_SLOTS), "Rolls are reproducible from the seed")

# 類別機率固定，尚無品項的類別留空，因此貓點心的出現率等於自己的類別權重。
func _test_distribution() -> void:
	var rng := _rng()
	var counts := {}
	var treats := 0
	for sample in SAMPLES:
		var item: Dictionary = Market.roll(rng, 1)[0]
		if not item.is_empty() and item.kind == "treat":
			treats += 1
			counts[item.id] = counts.get(item.id, 0) + 1
	_check(absf(treats / float(SAMPLES) - _share(Config.ITEM_WEIGHTS, "treat")) < TOLERANCE, "Treats appear at their own rate")
	var weights := {}
	for id in Catalog.TREATS:
		weights[id] = Catalog.TREATS[id].weight
	for id in weights:
		_check(absf(counts.get(id, 0) / float(treats) - _share(weights, id)) < TOLERANCE * 2, "Treats follow their weights: %s" % id)

func _share(weights: Dictionary, key: String) -> float:
	var total := 0
	for other in weights:
		total += weights[other]
	return weights[key] / float(total)

func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	return rng

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
