extends RefCounted

# 一張遊戲牌。牌庫整局保留同一批物件，判定牌的身分時比較物件本身，id 為整局唯一的編號，供紀錄與匯出使用。
# bonus 為跨關保留的永久加分，計分時與點數一起加到這張牌參與的每一組牌型與高牌保底分。
# material 為材質的 ID，空字串表示沒有；seals 依蓋上的先後列出印章 ID，一般最多一枚，雙印章凹槽最多兩枚。
# 兩者跨關保留，效果欄位定義於各自的目錄。charges 依印章列出剩下的次數，電池為還能在場上結算的次數，
# 黑洞為還能吸收的次數，跨關保留。
const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

var id: int
var rank: int
var suit: int
var bonus := 0
var material := ""
var seals: Array[String] = []
var charges := {}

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

# 蓋上印章，次數從印章目錄的 charges 開始；印章已滿時取代最早蓋上的一枚。回傳被取代的印章。
func stamp(id_value: String) -> Array:
	seals.append(id_value)
	if Seals.SEALS[id_value].has("charges"):
		charges[id_value] = Seals.SEALS[id_value].charges
	return _trim_seals()

# 換上新的材質；印章超過新的上限時留下最晚蓋上的。回傳被取代的印章。
func set_material(id_value: String) -> Array:
	material = id_value
	return _trim_seals()

func unseal(id_value: String) -> void:
	seals.erase(id_value)
	charges.erase(id_value)

func has_seal(id_value: String) -> bool:
	return seals.has(id_value)

# 一般的牌可以蓋一枚印章，雙印章凹槽可以蓋兩枚。
func seal_slots() -> int:
	return 2 if material_rule("double_seal", false) else 1

func _trim_seals() -> Array:
	var dropped: Array = []
	while seals.size() > seal_slots():
		dropped.append(seals.pop_front())
		charges.erase(dropped.back())
	return dropped

# 次數用完、留在牌上的印章，即吸收過的黑洞。
func spent() -> bool:
	return charges.values().has(0)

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

# 合併牌上所有印章的欄位：數值相加、布林任一為真；沒有印章帶這個欄位時回傳 fallback。
func seal_rule(key: String, fallback: Variant) -> Variant:
	var value: Variant = null
	for id_value in seals:
		var field: Variant = Seals.SEALS[id_value].get(key)
		if field != null:
			value = field if value == null else (value or field if field is bool else value + field)
	return fallback if value == null else value

# 第一枚帶有 key 欄位的印章，沒有時為空字串。
func seal_with(key: String) -> String:
	for id_value in seals:
		if Seals.SEALS[id_value].has(key):
			return id_value
	return ""

func record() -> Dictionary:
	return {"id": id, "rank": rank, "suit": suit, "bonus": bonus, "material": material, "seals": seals, "charges": charges}
