extends RefCounted

const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

# 轉換牌以 ID 為 key。target 為作用對象：hand 指定一張手牌、board 指定一張場上的牌、card 指定手牌或場上的牌、
# cell 指定場上一個空格。deletes 為真的轉換牌會永久刪除目標，牌庫達到 DECK_FLOOR 時停用。
# price 為買價，weight 為商店抽中轉換牌類別後的品項權重。
const CARDS = {
	"scratch": {"name": "貓抓板", "text": "從手牌永久刪除一張牌，並在原位置補抽一張。",
		"target": "hand", "deletes": true, "price": 3, "weight": 1},
	"recycle": {"name": "回收桶", "text": "永久移除場上一張牌，獲得該牌點數除以 {divisor} 的金錢，無條件捨去。",
		"target": "board", "deletes": true, "price": 3, "weight": 1},
	"dynamite": {"name": "炸藥包", "text": "放在場上一個空格，立即去除上下左右相鄰的牌；鎖鏈牌不受影響。",
		"target": "cell", "price": 3, "weight": 1},
}
# 每種材質與印章各有一張轉換牌，作用於手牌或場上的牌並取代原本的材質或印章。商店抽中轉換牌類別時，
# 材質與印章各算一項，權重為 FAMILY_WEIGHTS，抽中後材質依各自的權重、印章依稀有度權重決定種類。
# 材質牌的買價為 MATERIAL_PRICE，印章牌與帶稀有度的材質牌依 RARITY_PRICES。
const FAMILY_WEIGHTS = {"material": 2, "seal": 2}
const MATERIAL_PRICE = 3
const RARITY_PRICES = {"R": 3, "SR": 5, "SSR": 7}
const MATERIAL_TEXT = "將一張牌的材質換成{name}：{effect}"
const SEAL_TEXT = "在一張牌蓋上{name}印章：{effect}"
# 回收桶的收入為牌面點數除以 RECYCLE_DIVISOR 後無條件捨去，A 為 14 點。
const RECYCLE_DIVISOR = 3
# 正式卡面完成前，轉換牌使用空白牌底並在卡面顯示名稱。
const PLACEHOLDER_ART = "res://src/assets/card/card_bg.png"
const FLOOR_TEXT = "牌庫已達下限"

static var DEFINITIONS: Dictionary = _definitions()

static func definitions() -> Dictionary:
	return DEFINITIONS

static func material_id(material: String) -> String:
	return "material_" + material

static func seal_id(seal: String) -> String:
	return "seal_" + seal

static func art(_id: String) -> String:
	return PLACEHOLDER_ART

static func summary(id: String) -> String:
	var definition: Dictionary = DEFINITIONS[id]
	if definition.has("material"):
		return MATERIAL_TEXT.format({"name": definition.name, "effect": Materials.summary(definition.material)})
	if definition.has("seal"):
		return SEAL_TEXT.format({"name": definition.name, "effect": Seals.summary(definition.seal)})
	return definition.text.format({"divisor": RECYCLE_DIVISOR})

static func recycle_income(points: int) -> int:
	return floori(float(points) / RECYCLE_DIVISOR)

static func _definitions() -> Dictionary:
	var result: Dictionary = CARDS.duplicate(true)
	for material in Materials.MATERIALS:
		var entry: Dictionary = Materials.MATERIALS[material]
		result[material_id(material)] = {"name": entry.name, "target": "card", "family": "material",
			"material": material, "price": RARITY_PRICES[entry.rarity] if entry.has("rarity") else MATERIAL_PRICE, "weight": entry.weight}
	for seal in Seals.SEALS:
		var entry: Dictionary = Seals.SEALS[seal]
		result[seal_id(seal)] = {"name": entry.name, "target": "card", "family": "seal",
			"seal": seal, "rarity": entry.rarity, "price": RARITY_PRICES[entry.rarity]}
	return result
