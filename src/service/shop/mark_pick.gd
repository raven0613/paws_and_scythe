extends RefCounted

const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const Rarity = preload("res://src/service/shop/rarity_pick.gd")
const Shop = preload("res://src/configs/shop/shop_config.gd")

# 這裡負責抽選的轉換牌家族。
const FAMILIES = ["material", "seal"]

# 從材質或印章中抽出一種，回傳對應轉換牌的 ID；excluded 為不可再抽中的轉換牌 ID。
# 帶稀有度的材質以商店 RARITY_WEIGHTS 中該稀有度的比例固定抽中，其餘材質依各自的權重分配剩下的機率；
# 印章依稀有度權重再從該稀有度中等機率選出；沒有可抽的種類時回傳空字串。
static func pick(rng: RandomNumberGenerator, family: String, excluded: Array) -> String:
	if family == "material":
		var weights := {}
		var roll := rng.randf()
		for material in Materials.MATERIALS:
			var entry: Dictionary = Materials.MATERIALS[material]
			if excluded.has(Converts.material_id(material)):
				continue
			if entry.has("rarity"):
				var share: float = Shop.RARITY_WEIGHTS[entry.rarity] / float(Shop.RARITY_WEIGHTS.values().reduce(func(a, b): return a + b))
				if roll < share:
					return Converts.material_id(material)
				roll -= share
			else:
				weights[material] = entry.weight
		return "" if weights.is_empty() else Converts.material_id(Weighted.pick(rng, weights))
	var rarities := {}
	for seal in Seals.SEALS:
		if not excluded.has(Converts.seal_id(seal)):
			rarities[seal] = Seals.SEALS[seal].rarity
	var seal := Rarity.pick(rng, rarities, [])
	return "" if seal.is_empty() else Converts.seal_id(seal)
