extends SceneTree

const Config = preload("res://src/configs/shop/shop_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Market = preload("res://src/service/shop/item_market.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const Marks = preload("res://src/service/shop/mark_pick.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const SAMPLES = 6000
const TOLERANCE = 0.025
var failures := 0

func _init() -> void:
	_test_catalog()
	_test_prices()
	_test_weighted_pick()
	_test_offers()
	_test_distribution()
	_test_families()
	_test_suits()
	print("Item market tests: %d failures" % failures)
	quit(1 if failures else 0)

func _test_prices() -> void:
	for id in Catalog.TREATS:
		var item := {"kind": "treat", "id": id}
		_check(Market.price(item) == Catalog.TREATS[id].price, "Treats use their own price: %s" % id)
		_check(Market.sell_price(item) == Config.ITEM_SELL_PRICES.treat, "Sell price follows the item kind: %s" % id)
		_check(Market.sell_price(item) < Market.price(item), "Selling returns less than buying: %s" % id)

func _test_catalog() -> void:
	var listed := 0
	for kind in Items.CATALOGS:
		listed += Items.definitions(kind).size()
	_check(Items.all().size() == listed, "Every catalog entry is listed as an item")
	for item in Items.all():
		_check(Items.definition(item) == Items.CATALOGS[item.kind].definitions()[item.id], "Items resolve to their definition: %s" % item.id)
		_check(ResourceLoader.exists(Items.art(item)), "Items have art: %s" % item.id)
		_check(not Items.summary(item).is_empty(), "Items have a summary: %s" % item.id)
	for id in Catalog.TREATS:
		_check(Items.summary({"kind": "treat", "id": id}).contains(str(Catalog.upgrade(id))), "Treat summaries state the upgrade: %s" % id)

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

# 類別機率固定，抽中尚無品項的類別時留空，各類別的出現率等於自己的類別權重；
# 類別內依品項權重分配，材質與印章的轉換牌各合成一項，權重為 FAMILY_WEIGHTS。
func _test_distribution() -> void:
	var rng := _rng()
	var kinds := {}
	var counts := {}
	for sample in SAMPLES:
		var item: Dictionary = Market.roll(rng, 1)[0]
		if not item.is_empty():
			kinds[item.kind] = kinds.get(item.kind, 0) + 1
			counts[item.id] = counts.get(item.id, 0) + 1
	for kind in Config.ITEM_WEIGHTS:
		var definitions := Items.definitions(kind)
		var shown: int = kinds.get(kind, 0)
		var expected := _share(Config.ITEM_WEIGHTS, kind) if not definitions.is_empty() else 0.0
		_check(absf(shown / float(SAMPLES) - expected) < TOLERANCE, "Items appear at their category rate: %s" % kind)
		var weights := {}
		var picked := {}
		for id in definitions:
			var family: String = definitions[id].get("family", "")
			var entry: String = id if family.is_empty() else family
			weights[entry] = definitions[id].weight if family.is_empty() else Converts.FAMILY_WEIGHTS[family]
			picked[entry] = picked.get(entry, 0) + counts.get(id, 0)
		for entry in weights:
			_check(absf(picked[entry] / float(shown) - _share(weights, entry)) < TOLERANCE * 2, "Items follow their weights: %s" % entry)

# 抽中材質時，帶稀有度的材質依稀有度比例固定抽中，其餘依材質權重分配；抽中印章時依稀有度權重決定稀有度，再從該稀有度的印章中等機率選出。
func _test_families() -> void:
	var rng := _rng()
	var materials := {}
	var seals := {}
	for sample in SAMPLES:
		var material := Marks.pick(rng, "material", [])
		materials[material] = materials.get(material, 0) + 1
		var seal := Marks.pick(rng, "seal", [])
		seals[seal] = seals.get(seal, 0) + 1
	var material_weights := {}
	var rare_share := 0.0
	for material in Materials.MATERIALS:
		var entry: Dictionary = Materials.MATERIALS[material]
		if entry.has("rarity"):
			var share := _share(Config.RARITY_WEIGHTS, entry.rarity)
			rare_share += share
			_check(absf(materials.get(Converts.material_id(material), 0) / float(SAMPLES) - share) < TOLERANCE, "Rare materials follow their rarity: %s" % material)
		else:
			material_weights[Converts.material_id(material)] = entry.weight
	for id in material_weights:
		_check(absf(materials.get(id, 0) / float(SAMPLES) - _share(material_weights, id) * (1.0 - rare_share)) < TOLERANCE, "Materials follow their weights: %s" % id)
	for seal in Seals.SEALS:
		var rarity: String = Seals.SEALS[seal].rarity
		var peers: int = Seals.SEALS.values().filter(func(other): return other.rarity == rarity).size()
		var share := _share(Config.RARITY_WEIGHTS, rarity) / peers
		_check(absf(seals.get(Converts.seal_id(seal), 0) / float(SAMPLES) - share) < TOLERANCE, "Seals follow their rarity: %s" % seal)
	var shown := Converts.material_id(Materials.MATERIALS.keys()[0])
	_check(range(Rules.TEST_SAMPLES).all(func(_i): return Marks.pick(rng, "material", [shown]) != shown), "Shown materials are excluded")

# 抽中花色時四種花色等機率。
func _test_suits() -> void:
	var rng := _rng()
	var counts := {}
	var total := 0
	for sample in SAMPLES * 4:
		var item: Dictionary = Market.roll(rng, 1)[0]
		if not item.is_empty() and Items.definition(item).get("family", "") == "suit":
			counts[item.id] = counts.get(item.id, 0) + 1
			total += 1
	for suit in Rules.SUIT_NAMES.size():
		var share: float = counts.get(Converts.suit_id(suit), 0) / float(total)
		_check(absf(share - 1.0 / Rules.SUIT_NAMES.size()) < TOLERANCE * 2, "Suits share their family evenly: %d" % suit)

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
