extends RefCounted

const CARD_SIZE = Vector2(73, 92)
# 貓牌 Hover：大小與位置維持原樣，依滑鼠位置透視傾斜，滑鼠所在的一側往後壓。
# HOVER_TILT 為滑鼠在牌緣時左右（x）與上下（y）的最大傾斜弧度，HOVER_PERSPECTIVE 為鏡頭到卡面的距離（像素），越小透視越強；
# 傾斜以每秒 HOVER_TILT_FOLLOW 的速率平滑跟隨，離開時在 HOVER_RELEASE_DURATION 內以 Quad Out 回正。
const HOVER_TILT = Vector2(0.3, 0.3)
const HOVER_PERSPECTIVE = 260.0
const HOVER_TILT_FOLLOW = 14.0
const HOVER_RELEASE_DURATION = 0.16
const TARGET_NAMES = {"group": "牌型分數", "subtotal": "總分", "multiplier": "Combo 倍率", "total": "總分"}
# 讀取累積計量的貓牌在說明最後列出目前的加成：加分與 Combo 倍率加成顯示 +N，倍率顯示 xN。
# RUN_AMOUNT_MEASURES 為整局累積或依牌庫與金錢計算的計量，隨時列出；LEVEL_AMOUNT_MEASURES 為本關的計量，
# 過關後到下一關開始前不列出。
const CURRENT_AMOUNT_TEXT = "目前為 +%s"
const CURRENT_MULTIPLIER_TEXT = "目前為 x%s"
const RUN_AMOUNT_MEASURES = ["deletions", "copied_deletions", "missing_cards", "razed_score", "copied_razed_score",
	"clean_levels", "copied_clean_levels", "cleared_levels", "kinds_reached", "copied_kinds_reached",
	"double_takes", "copied_double_takes", "treats_eaten", "copied_treats_eaten", "treat_kinds", "copied_treat_kinds", "savings"]
const LEVEL_AMOUNT_MEASURES = ["settlements", "discards_used", "discards_left", "steady_digs", "turns_after", "recorded_score"]
# 有次數的貓牌依 charge_use 在說明最後列出 CHARGE_TEXTS；結算後扣耐久時標籤顯示 CHARGE_BADGES，扣命數時只更新說明。
# 次數用完而變回原樣的 Copy Cat 顯示 REVERT_BADGE。
const CHARGE_TEXTS = {"settlement": "剩餘 %d 條命", "bag": "剩餘耐久 %d"}
const CHARGE_BADGES = {"bag": "耐久 %d"}
const REVERT_BADGE = "變回原樣"
# 懸賞貓在說明最後列出本關的牌型，挖寶貓列出待兌現的錢袋；挖牌得到錢袋時標籤顯示 BAG_BADGE，貓牌給錢時顯示 INCOME_BADGE。
# 本關的牌型、鍍金貓的材質、廚師貓目前最多的牌型與編織貓目前的交錯牌數 WEAVE_TEXT 屬於本關，過關後到下一關開始前不列出。
const BOUNTY_TEXT = "本關：%s"
const BAGS_TEXT = "待兌現錢袋 %d 個"
const BAG_BADGE = "錢袋 +1"
const INCOME_BADGE = "+$%d"
# 鍍金貓在說明最後列出本關的材質，廚師貓列出本關目前得分最多的牌型。
const GILD_TEXT = "本關：%s"
const FAVORITE_TEXT = "目前最多：%s"
const WEAVE_TEXT = "目前 %d 張"
# 每關開始時發動的貓牌依發動種類顯示 OPENING_BADGES；違建貓收費時顯示 FEE_BADGE，拆除時顯示 DEMOLISH_BADGE；
# 過關時鍍金貓顯示 GILD_BADGE，廚師貓產生點心時顯示 TREAT_BADGE，直接吃掉時顯示 EATEN_BADGE。
const OPENING_BADGES = {"placed": "印章牌 +1", "blocked": "被擋住了", "crafted": "材質牌 +1", "drawn": "先抽 %d 張"}
const FEE_BADGE = "-$%d"
const DEMOLISH_BADGE = "拆除 %d 張"
const GILD_BADGE = "鍍上%s"
const TREAT_BADGE = "%s +1"
const EATEN_BADGE = "吃掉%s"
# 變身中的 Copy Cat 在對象的名稱後方接上 FORM_NAME_TEXT。
const FORM_NAME_TEXT = "%s（%s）"
# 維持原樣的 Copy Cat 在說明最後列出依目前順序下一關的形態：與上一關變成的貓牌相同時為 SAME_FORM_TEXT，
# 其餘為 NEXT_FORM_TEXT，排在第一位時以 NO_FORM_TEXT 作為名稱。
const NEXT_FORM_TEXT = "下一關變成：%s"
const SAME_FORM_TEXT = "下一關維持：%s"
const NO_FORM_TEXT = "無"
# 效益倍數大於 1 時在效果說明後方接 BOOST_TAG，小於 1 時接 REDUCE_TAG，各自以淺色字顯示；倍數為 1 時不標示。
const BOOST_TAG = "（加倍）"
const REDUCE_TAG = "（減半）"
const BOOST_TAG_COLOR = Color("9ee6a0")
const REDUCE_TAG_COLOR = Color("ff9e94")
const SELECTION_FLOW = "%s / 最高分牌型保留得分與 Combo"
const EXCLUSION_TEXT = "%s：此組得分與 Combo 為零"
# Combo 明細的分數拆解：牌點、牌型達成與材質和印章的加分相加；有材質、印章或老樹貓的倍率時先列合計，再列各倍率與原始分數。
# 老樹貓的倍率標出連續得分的次數。
const SUM_TEXT = "牌點 %s + 牌型達成 %s"
const MARK_ADD_TEXT = " + 材質與印章 %s"
const TOTAL_TEXT = " = %s"
const ORIGINAL_TEXT = " = 原始分數 %s"
const BOOST_TEXT = "%s ×%s"
const AGING_TEXT = "%s ×%s（連續得分 %d 次）"
const BOOSTED_TEXT = "%s → 原始分數 %s"
