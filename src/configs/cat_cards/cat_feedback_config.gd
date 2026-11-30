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
const CURRENT_AMOUNT_TEXT = "目前為 +%s"
const CURRENT_AMOUNT_MEASURES = ["settlements", "operations", "level_operations", "discards_used", "discards_left"]
# 維持原樣的 Copy Cat 在說明最後列出依目前順序下一關會變成的貓牌。
const NEXT_FORM_TEXT = "下一關將變成：%s"
# 效益倍數大於 1 時在效果說明後方接 BOOST_TAG，小於 1 時接 REDUCE_TAG，各自以淺色字顯示；倍數為 1 時不標示。
const BOOST_TAG = "（加倍）"
const REDUCE_TAG = "（減半）"
const BOOST_TAG_COLOR = Color("9ee6a0")
const REDUCE_TAG_COLOR = Color("ff9e94")
const SELECTION_FLOW = "%s / 最高分牌型保留得分與 Combo"
const EXCLUSION_TEXT = "%s：此組得分與 Combo 為零"
