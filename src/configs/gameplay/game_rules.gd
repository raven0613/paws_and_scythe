extends RefCounted

const SUITS: Array[StringName] = [&"a", &"b", &"c", &"d"]
const SUIT_NAMES = ["黑桃", "紅心", "方塊", "梅花"]
const RED_SUITS = [1, 2]
const SUIT_COLORS = [Color("203047"), Color("b7384c"), Color("b7384c"), Color("203047")]
const RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const RANK_POINTS = [14, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]
const DECK_SIZE = 52
# 牌庫整局保留；永久刪除後至少保留 DECK_FLOOR 張，等於標準場上容量加開局手牌上限。
const DECK_FLOOR = 26
const STARTING_MONEY = 5
const HAND_LIMIT = 6
const MAX_HAND_LIMIT = 10
const MAX_PLAYS = 6
const SETTLEMENTS = 4
const DISCARDS = 4
const MAX_DISCARD = 5
const SWAPS = 2
const DIGS = 2
const BOARD_LIMIT = 20
const ITEM_LIMIT = 2
const COMBO_STEP = 0.5
const LENGTH_BONUS = 0.5
const EXTENDED_MIN = 5
# 同點數連排達 FOUR_SIZE 張成立四條；更長的四條每多一張，達成分數增加 FOUR_LENGTH_BONUS。
const FOUR_SIZE = 4
const FOUR_LENGTH_BONUS = 1.0
const HAND_BONUSES = {
	"pair": 15, "two_pair": 40, "three": 60,
	"straight": 100, "flush": 100, "full_house": 180, "four": 240, "straight_flush": 450,
}
const HAND_NAMES = {
	"high": "高牌", "pair": "對子", "two_pair": "兩對", "three": "三條",
	"straight": "順子", "flush": "同花", "full_house": "葫蘆", "four": "四條", "straight_flush": "同花順",
}
const HAND_ORDER = ["straight_flush", "four", "full_house", "flush", "straight", "three", "two_pair", "pair"]
# 手動設定，每列三關為一輪，對應一次 Boss 技能輪替；同輪的關卡依該輪的倍率成長，
# 依序約為 x1.83、x1.75、x1.65、x1.6、x1.8。tests/gameplay/curve_probe.gd 量測只買貓牌的模擬玩家產出供調整參考。
const LEVEL_TARGETS = [
	600, 1100, 2000,
	3600, 6300, 11000,
	18000, 30000, 50000,
	80000, 130000, 200000,
	360000, 650000, 1200000,
]
const TEST_SEED = 72603
const TEST_SAMPLES = 64
