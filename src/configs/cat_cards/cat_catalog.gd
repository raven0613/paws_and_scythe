extends RefCounted

const MAX_EQUIPPED = 5
const ART_PATHS = [
	"res://src/assets/cat_card/cat_card_match.png",
	"res://src/assets/cat_card/cat_card_fault.png",
	"res://src/assets/cat_card/cat_card_xray.png",
]
# 階段與操作由結算器解讀；條件與計量由 effect_rules 負責。
# 逐組貓牌發動一次並讓所有符合的組同時套用。
# badge_unit 為 true 的貓牌各組加成不同，發動標籤顯示卡面的單位數值 value；其餘標籤顯示本次實際加成。
# NUMERIC_STAGES 的貓牌提供加分與倍率，效益可由上下舖等規則調整；stage 為 rule 的貓牌只以 rules 修改規則。
# stage 為 original 的貓牌在辨識牌型時乘進原始分數，例如老樹貓依連續得分次數相乘；
# stage 為 high 的貓牌在高牌保底分計入後、各組入帳前調整高牌保底分。
const NUMERIC_STAGES = ["original", "high", "group", "settlement", "final"]
# Copy Cat 變身後，整局累積的計量改讀從開始變成這張貓牌起的累積：連續幾關變成同一張時接著計算，變成別張時從零開始。
const COPY_MEASURES = {"operations": "copied_operations", "deletions": "copied_deletions",
	"steady_digs": "copied_steady_digs", "razed_score": "copied_razed_score", "intact_settlements": "copied_intact_settlements",
	"high_triggers": "copied_high_triggers"}
const FIRST_BATCH = preload("res://src/configs/cat_cards/pools/first_batch.gd")
const SECOND_BATCH = preload("res://src/configs/cat_cards/pools/second_batch.gd")
const THIRD_BATCH = preload("res://src/configs/cat_cards/pools/third_batch.gd")
const FOURTH_BATCH = preload("res://src/configs/cat_cards/pools/fourth_batch.gd")
const FIFTH_BATCH = preload("res://src/configs/cat_cards/pools/fifth_batch.gd")
const SIXTH_BATCH = preload("res://src/configs/cat_cards/pools/sixth_batch.gd")
const SEVENTH_BATCH = preload("res://src/configs/cat_cards/pools/seventh_batch.gd")
# 卡池依批次存放在 pools/，合併後依批次與各批內的順序排列；商店上架與測試入口沿用這個順序。
static var CARDS: Dictionary = FIRST_BATCH.CARDS.merged(SECOND_BATCH.CARDS).merged(THIRD_BATCH.CARDS) \
	.merged(FOURTH_BATCH.CARDS).merged(FIFTH_BATCH.CARDS).merged(SIXTH_BATCH.CARDS) \
	.merged(SEVENTH_BATCH.CARDS)

# overrides 取代卡池欄位後再填入說明，例如效益調整後的 value。
static func description(id: String, overrides: Dictionary = {}) -> String:
	var fields: Dictionary = CARDS[id].duplicate()
	fields.merge(fields.get("rules", {}))
	fields.merge(overrides, true)
	for key in fields:
		if fields[key] is float and is_equal_approx(fields[key], round(fields[key])):
			fields[key] = int(fields[key])
	return CARDS[id].text.format(fields)

static func art(id: String) -> String:
	return ART_PATHS[CARDS.keys().find(id) % ART_PATHS.size()]

static func valid_selection(ids: Array) -> bool:
	if ids.size() > MAX_EQUIPPED:
		return false
	var seen := {}
	for id in ids:
		if not CARDS.has(id) or seen.has(id):
			return false
		seen[id] = true
	return true
