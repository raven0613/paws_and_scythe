extends RefCounted

# 完成盤面探針：明確比較構築產出，抽牌與形成速度由實際試玩量測。高牌保底分只在持有流浪貓時計入，此時場上的牌都可以觸發。
# lines 為連續的一列或一行，direction 預設橫向；點數 0 表示該格是由其他列放好的交叉牌。marks 依格子指定材質與印章；
# state 為貓牌讀取的局面數值，例如整副牌少掉的張數 missing_cards、本關已結算的次數 settlements 與守成貓成立的次數 intact_settlements；
# streak 為每組牌型在原位連續得分的結算次數；high_triggers 為孤傲貓累積的高牌保底觸發次數。
const CASES = {
	"six_card_flush": {
		"cats": ["suited", "long", "solo", "copy", "single_length"],
		"lines": [{"ranks": [2, 4, 6, 8, 10, 12], "suits": [0, 0, 0, 0, 0, 0], "origin": Vector2i.ZERO}],
	},
	"eight_card_flush": {
		"cats": ["suited", "long", "solo", "copy", "single_length"],
		"lines": [{"ranks": [2, 4, 6, 8, 10, 11, 12, 13], "suits": [0, 0, 0, 0, 0, 0, 0, 0], "origin": Vector2i.ZERO}],
	},
	"two_straights": {
		"cats": ["straights", "alternating", "compact", "sixfold", "combo"],
		"lines": [
			{"ranks": [2, 3, 4, 5, 6, 7], "suits": [0, 1, 0, 1, 0, 1], "origin": Vector2i.ZERO},
			{"ranks": [8, 9, 10, 11, 12, 13], "suits": [0, 1, 0, 1, 0, 1], "origin": Vector2i(0, 1)},
		],
	},
	"hollow_houses": {
		"cats": ["houses", "alternating", "compact", "combo", "hollow"],
		"lines": [
			{"ranks": [8, 8, 8, 10, 10], "suits": [0, 1, 3, 1, 0], "origin": Vector2i.ZERO},
			{"ranks": [9, 9, 9, 11, 11], "suits": [0, 1, 3, 1, 0], "origin": Vector2i(0, 2)},
			{"ranks": [2, 3], "suits": [0, 0], "origin": Vector2i(0, 1)},
			{"ranks": [4, 5], "suits": [0, 0], "origin": Vector2i(3, 1)},
		],
	},
	"consecutive_houses": {
		"cats": ["consecutive", "houses", "alternating", "compact", "hollow"],
		"lines": [
			{"ranks": [8, 8, 8, 10, 10], "suits": [0, 1, 3, 1, 0], "origin": Vector2i.ZERO},
			{"ranks": [9, 9, 9, 11, 11], "suits": [0, 1, 3, 1, 0], "origin": Vector2i(0, 2)},
			{"ranks": [2, 3], "suits": [0, 0], "origin": Vector2i(0, 1)},
			{"ranks": [4, 5], "suits": [0, 0], "origin": Vector2i(3, 1)},
		],
	},
	"three_quad_islands": {
		"cats": ["consecutive", "matching", "quads", "compact", "islands"],
		"lines": [
			{"ranks": [8, 8, 8, 8], "suits": [0, 1, 2, 3], "origin": Vector2i.ZERO},
			{"ranks": [9, 9, 9, 9], "suits": [0, 1, 2, 3], "origin": Vector2i(0, 2)},
			{"ranks": [10, 10, 10, 10], "suits": [0, 1, 2, 3], "origin": Vector2i(0, 4)},
		],
	},
	"keystone_tictactoe": {
		"cats": ["alternating", "crossing", "straights", "hollow", "combo"],
		"lines": [
			{"ranks": [5, 6, 7, 8, 9], "suits": [0, 1, 3, 2, 0], "origin": Vector2i(0, 1)},
			{"ranks": [9, 8, 7, 6, 5], "suits": [3, 1, 0, 2, 3], "origin": Vector2i(0, 3)},
			{"ranks": [5, 0, 7, 0, 9], "suits": [3, 0, 0, 0, 3], "origin": Vector2i(1, 0), "direction": Vector2i.DOWN},
			{"ranks": [9, 0, 7, 0, 5], "suits": [0, 0, 3, 0, 0], "origin": Vector2i(3, 0), "direction": Vector2i.DOWN},
		],
		"marks": {Vector2i(1, 1): {"seal": "train"}, Vector2i(3, 1): {"seal": "train"},
			Vector2i(1, 3): {"seal": "train"}, Vector2i(3, 3): {"seal": "train"}},
	},
	"chained_king": {
		"cats": ["champion", "solo", "single_length", "long", "strays"],
		"lines": [
			{"ranks": [2, 4, 6, 8, 10, 11, 12, 13], "suits": [0, 0, 0, 0, 0, 0, 0, 0], "origin": Vector2i.ZERO},
			{"ranks": [3, 9, 5, 12, 7, 2], "suits": [1, 2, 3, 1, 2, 3], "origin": Vector2i(0, 2)},
		],
		"marks": {Vector2i(3, 0): {"material": "chain"}, Vector2i(4, 0): {"material": "chain"}},
	},
	"phalanx": {
		"cats": ["crossing", "quads", "matching", "straight_flushes", "combo"],
		"lines": [
			{"ranks": [9, 10, 11, 12, 13], "suits": [0, 0, 0, 0, 0], "origin": Vector2i.ZERO},
			{"ranks": [9, 10, 11, 12, 13], "suits": [1, 1, 1, 1, 1], "origin": Vector2i(0, 1)},
			{"ranks": [9, 10, 11, 12, 13], "suits": [2, 2, 2, 2, 2], "origin": Vector2i(0, 2)},
			{"ranks": [9, 10, 11, 12, 13], "suits": [3, 3, 3, 3, 3], "origin": Vector2i(0, 3)},
		],
		"marks": {Vector2i.ZERO: {"seal": "battery"}},
	},
	"lone_quad_islands": {
		"cats": ["island_lord", "matching", "quads", "compact", "islands"],
		"lines": [
			{"ranks": [8, 8, 8, 8], "suits": [0, 1, 2, 3], "origin": Vector2i.ZERO},
			{"ranks": [9, 9, 9, 9], "suits": [0, 1, 2, 3], "origin": Vector2i(0, 2)},
			{"ranks": [10, 10, 10, 10], "suits": [0, 1, 2, 3], "origin": Vector2i(0, 4)},
		],
	},
	"framed_web": {
		"cats": ["pairs", "crossing", "small", "matching", "slim"],
		"state": {"missing_cards": 24},
		"lines": [
			{"ranks": [13, 13, 11, 12, 12, 10, 1, 1], "suits": [0, 1, 0, 0, 1, 0, 0, 1], "origin": Vector2i.ZERO},
			{"ranks": [13, 13, 9, 12, 12, 11, 1, 1], "suits": [2, 3, 0, 2, 3, 1, 2, 3], "origin": Vector2i(0, 1)},
		],
		"marks": {Vector2i(0, 0): {"material": "frame"}, Vector2i(1, 0): {"material": "frame"},
			Vector2i(0, 1): {"material": "frame"}, Vector2i(1, 1): {"material": "frame"}},
	},
	"old_grove": {
		"cats": ["old_tree", "steadfast", "rooted", "locksmith", "late_bloomer"],
		"state": {"settlements": 5, "intact_settlements": 5},
		"streak": 5,
		"lines": [
			{"ranks": [2, 5, 8, 11, 13], "suits": [0, 0, 0, 0, 0], "origin": Vector2i.ZERO},
			{"ranks": [9, 9, 9, 9], "suits": [0, 1, 2, 3], "origin": Vector2i(0, 2)},
		],
		"marks": {Vector2i(1, 0): {"material": "chain"}, Vector2i(3, 0): {"material": "chain"},
			Vector2i(1, 2): {"material": "chain"}},
	},
	"scattered_highs": {
		"cats": ["stray", "aloof", "scattered", "small", "solo"],
		"state": {"high_triggers": 60},
		"lines": [
			{"ranks": [9, 11, 12, 9, 11, 12], "suits": [0, 0, 0, 1, 1, 1], "origin": Vector2i.ZERO},
			{"ranks": [11, 12, 9, 11, 12, 9], "suits": [2, 2, 2, 3, 3, 3], "origin": Vector2i(0, 1)},
		],
	},
}
