extends RefCounted

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
# 貓點心以牌型 ID 為 key，使用後該牌型的達成分數在本輪提高一份開局達成分數，成為新的基底。
# price 為買價，weight 為商店抽中貓點心類別後的品項權重。
const TREATS = {
	"pair": {"name": "小魚干", "price": 3, "weight": 1},
	"two_pair": {"name": "木天蓼棒", "price": 3, "weight": 1},
	"three": {"name": "貓餅乾", "price": 3, "weight": 1},
	"straight": {"name": "肉泥條", "price": 4, "weight": 1},
	"flush": {"name": "化毛膏", "price": 4, "weight": 1},
	"full_house": {"name": "凍乾", "price": 4, "weight": 1},
	"four": {"name": "貓牛奶", "price": 4, "weight": 1},
	"straight_flush": {"name": "貓罐頭", "price": 4, "weight": 1},
}
const ART_PATH = "res://src/assets/treats/treats_%s.png"
const GAIN_PREFIX = "{hand} +"
const DESCRIPTION = "使用後，本輪{hand}的達成分數 +{upgrade}\n{current} -> {next}"

static func definitions() -> Dictionary:
	return TREATS

# 每個貓點心提高的分數等於該牌型的開局達成分數。
static func upgrade(id: String) -> int:
	return Rules.HAND_BONUSES[id]

static func art(id: String) -> String:
	return ART_PATH % id

static func gain_prefix(id: String) -> String:
	return GAIN_PREFIX.format({"hand": Rules.HAND_NAMES[id]})

static func summary(id: String) -> String:
	return gain_prefix(id) + str(upgrade(id))
