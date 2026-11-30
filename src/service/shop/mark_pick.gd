extends RefCounted

const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const Rarity = preload("res://src/service/shop/rarity_pick.gd")

# 從材質或印章中抽出一種，回傳對應轉換牌的 ID；excluded 為不可再抽中的轉換牌 ID。
# 材質依各自的權重，印章依稀有度權重再從該稀有度中等機率選出；沒有可抽的種類時回傳空字串。
static func pick(rng: RandomNumberGenerator, family: String, excluded: Array) -> String:
	if family == "material":
		var weights := {}
		for material in Materials.MATERIALS:
			if not excluded.has(Converts.material_id(material)):
				weights[material] = Materials.MATERIALS[material].weight
		return "" if weights.is_empty() else Converts.material_id(Weighted.pick(rng, weights))
	var rarities := {}
	for seal in Seals.SEALS:
		if not excluded.has(Converts.seal_id(seal)):
			rarities[seal] = Seals.SEALS[seal].rarity
	var seal := Rarity.pick(rng, rarities, [])
	return "" if seal.is_empty() else Converts.seal_id(seal)
