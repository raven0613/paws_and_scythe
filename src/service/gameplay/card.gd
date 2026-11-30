extends RefCounted

# 一張遊戲牌。牌庫整局保留同一批物件，判定牌的身分時比較物件本身，id 為整局唯一的編號，供紀錄與匯出使用。
# bonus 為跨關保留的永久加分，計分時與點數一起加到這張牌參與的每一組牌型與高牌保底分。
# material 與 seal 為材質與印章的 ID，空字串表示沒有；兩者跨關保留，效果欄位定義於各自的目錄。
# charges 為印章剩下的次數，電池為還能在場上結算的次數，黑洞為還能吸收的次數，跨關保留。
const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

var id: int
var rank: int
var suit: int
var bonus := 0
var material := ""
var seal := ""
var charges := 0

func _init(rank_value: int, suit_value: int, card_id := -1) -> void:
	rank = rank_value
	suit = suit_value
	id = card_id

# 牌面點數，A 為 14。
func points() -> int:
	return Config.RANK_POINTS[rank - 1]

# 這張牌的分數：點數加上永久加分。
func score() -> int:
	return points() + bonus

func caption() -> String:
	return Config.SUIT_NAMES[suit] + Config.RANKS[rank - 1]

func is_red() -> bool:
	return Config.RED_SUITS.has(suit)

# 蓋上印章，次數從印章目錄的 charges 開始。
func set_seal(id_value: String) -> void:
	seal = id_value
	charges = seal_rule("charges", 0)

# 次數用完、留在牌上的印章，即吸收過的黑洞。
func spent() -> bool:
	return seal_rule("charges", 0) > 0 and charges == 0

# 判定牌型時可視為的點數，依環狀順序 A 與 K 相鄰。
func rank_options() -> Array:
	var spread: int = material_rule("rank_spread", 0)
	var options: Array = []
	for offset in range(-spread, spread + 1):
		options.append(posmod(rank - 1 + offset, Config.RANKS.size()) + 1)
	return options

func wild_suit() -> bool:
	return material_rule("wild_suit", false)

func locked() -> bool:
	return material_rule("locked", false)

func uncounted() -> bool:
	return material_rule("uncounted", false)

func free_operation() -> bool:
	return material_rule("free_operation", false)

func material_rule(key: String, fallback: Variant) -> Variant:
	return Materials.MATERIALS[material].get(key, fallback) if not material.is_empty() else fallback

func seal_rule(key: String, fallback: Variant) -> Variant:
	return Seals.SEALS[seal].get(key, fallback) if not seal.is_empty() else fallback

func record() -> Dictionary:
	return {"id": id, "rank": rank, "suit": suit, "bonus": bonus, "material": material, "seal": seal, "charges": charges}
