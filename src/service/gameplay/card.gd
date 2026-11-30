extends RefCounted

# 一張遊戲牌。牌庫整局保留同一批物件，判定牌的身分時比較物件本身，id 為整局唯一的編號，供紀錄與匯出使用。
# bonus 為跨關保留的永久加分，計分時與點數一起加到這張牌參與的每一組牌型與高牌保底分。
const Config = preload("res://src/configs/gameplay/game_rules.gd")

var id: int
var rank: int
var suit: int
var bonus := 0

func _init(rank_value: int, suit_value: int, card_id := -1) -> void:
	rank = rank_value
	suit = suit_value
	id = card_id

# 牌面點數，A 為 14。
func points() -> int:
	return Config.RANK_POINTS[rank - 1]

# 這張牌提供給所在牌型與高牌保底的分數。
func score() -> int:
	return points() + bonus

func caption() -> String:
	return Config.SUIT_NAMES[suit] + Config.RANKS[rank - 1]

func is_red() -> bool:
	return Config.RED_SUITS.has(suit)

func record() -> Dictionary:
	return {"id": id, "rank": rank, "suit": suit, "bonus": bonus}
