extends RefCounted

# 測試入口的選擇畫面：上方選道具，下方選貓牌，以所選內容從 Lv 1 重新開始。
const PANEL_SIZE = Vector2(1010, 596)
const TITLE = "測試入口"
const DESCRIPTION = "以所選的道具與貓牌從 Lv 1 重新開始"
const ITEMS_TITLE = "轉換牌區 {count} / {limit}　點擊增加一個，滿了再點歸零"
const CATS_TITLE = "貓牌 {count} / {limit}　複選，同名限一張"
const START_TEXT = "開始"
const CANCEL_TEXT = "取消"
const TITLE_FONT_SIZE = 24
const SECTION_FONT_SIZE = 14
const NAME_FONT_SIZE = 14
const DETAIL_FONT_SIZE = 12
const COUNT_FONT_SIZE = 18
const ACTIVE_COLOR = Color("ffe6a0")

# 道具說明超出格寬時以刪節號收尾，完整說明顯示於提示文字。
const ITEM_COLUMNS = 6
const ITEM_SIZE = Vector2(158, 52)
const ITEM_ART_WIDTH = 40.0
const COUNT_TEXT = "x%d"
# 選取道具時圖片放大抖動。
const ITEM_POP_SCALE = 1.35
const ITEM_POP = {"rise": 0.08, "settle": 0.36, "shake": 0.3, "tilt": 0.2, "cycles": 4.0, "decay": 1.6}

const CAT_COLUMNS = 3
const CAT_SIZE = Vector2(312, 78)
