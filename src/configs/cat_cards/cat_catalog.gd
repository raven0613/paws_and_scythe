extends RefCounted

const MAX_EQUIPPED = 5
# 每關指定項目的貓牌，例如懸賞貓的牌型與鍍金貓的材質，排除前 PICK_MEMORY 關抽過的項目。
const PICK_MEMORY = 2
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
# stage 為 high 的貓牌在高牌保底分計入後、各組入帳前調整高牌保底分；stage 為 closing 的貓牌在總分階段之後，於本次結算的最後加分。
# compound 為真的乘法以 value 的計量次方連乘。
const NUMERIC_STAGES = ["original", "high", "group", "settlement", "final", "closing"]
# Copy Cat 變身後，整局累積的計量改讀從開始變成這張貓牌起的累積：連續幾關變成同一張時接著計算，變成別張時從零開始。
const COPY_MEASURES = {"deletions": "copied_deletions", "razed_score": "copied_razed_score", "clean_levels": "copied_clean_levels",
	"double_takes": "copied_double_takes", "kinds_reached": "copied_kinds_reached", "treats_eaten": "copied_treats_eaten",
	"treat_kinds": "copied_treat_kinds"}
# 卡池依 game_ideas 的類別分檔存放在 pools/，合併後依類別順序與各類別內的順序排列；商店上架與測試入口沿用這個順序。
const POOLS = [
	preload("res://src/configs/cat_cards/pools/combo.gd"),
	preload("res://src/configs/cat_cards/pools/hands.gd"),
	preload("res://src/configs/cat_cards/pools/shop.gd"),
	preload("res://src/configs/cat_cards/pools/suits.gd"),
	preload("res://src/configs/cat_cards/pools/ranks.gd"),
	preload("res://src/configs/cat_cards/pools/board.gd"),
	preload("res://src/configs/cat_cards/pools/operations.gd"),
	preload("res://src/configs/cat_cards/pools/score.gd"),
	preload("res://src/configs/cat_cards/pools/cat_links.gd"),
	preload("res://src/configs/cat_cards/pools/items.gd"),
	preload("res://src/configs/cat_cards/pools/generation.gd"),
]
static var CARDS: Dictionary = _merge()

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

static func _merge() -> Dictionary:
	var cards := {}
	for pool in POOLS:
		cards.merge(pool.CARDS)
	return cards
