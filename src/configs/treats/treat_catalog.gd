extends RefCounted

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
# 貓點心以牌型 ID 為 key，使用後該牌型的達成分數在本輪提高 upgrade，成為新的基底。
# price 為買價，weight 為商店抽中貓點心類別後的品項權重。
const TREATS = {
	"pair": {"name": "小魚干", "upgrade": 15, "price": 3, "weight": 20},
	"two_pair": {"name": "木天蓼棒", "upgrade": 30, "price": 3, "weight": 18},
	"three": {"name": "貓餅乾", "upgrade": 45, "price": 3, "weight": 16},
	"straight": {"name": "肉泥條", "upgrade": 70, "price": 4, "weight": 13},
	"flush": {"name": "化毛膏", "upgrade": 70, "price": 4, "weight": 13},
	"full_house": {"name": "凍乾", "upgrade": 110, "price": 4, "weight": 10},
	"four": {"name": "貓牛奶", "upgrade": 160, "price": 4, "weight": 7},
	"straight_flush": {"name": "貓罐頭", "upgrade": 300, "price": 4, "weight": 3},
}
const ART_PATH = "res://src/assets/treats/treats_%s.png"
const GAIN_PREFIX = "{hand} +"
const DESCRIPTION = "使用後，本輪{hand}的達成分數 +{upgrade}\n{current} -> {next}"

static func definitions() -> Dictionary:
	return TREATS

static func art(id: String) -> String:
	return ART_PATH % id

static func gain_prefix(id: String) -> String:
	return GAIN_PREFIX.format({"hand": Rules.HAND_NAMES[id]})

static func summary(id: String) -> String:
	return gain_prefix(id) + str(TREATS[id].upgrade)
