extends RefCounted

const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

# 等級資訊彈窗：點左上角關卡面板開啟，列出各牌型目前的達成分數、整局達成次數與之後兩關的預放位置。
const LAYER = 120
const TITLE_TEXT = "Lv %d"
const HEADERS = ["牌型", "達成分數", "達成次數"]
const CLOSE_TEXT = "關閉"
const TITLE_SIZE = 18
const HEADER_SIZE = 12
const TEXT_SIZE = 14
const COLUMN_GAP = 28
const ROW_GAP = 4
const PANEL_MARGIN = 18
const SECTION_GAP = 12
const BUTTON_SIZE = 14

# 預放位置預覽：畫出形狀與起始格的外框再往外 PREVIEW_MARGIN 格，格子依預覽大小縮放，最大 PREVIEW_CELL_MAX；
# 預放格、錨牌與起始格依下列顏色標示，錨牌只畫在範圍內的格子。最終關之後沒有預放時顯示 FINAL_TEXT。
const PREVIEW_TITLE = "Lv %d 預放"
const FINAL_TEXT = "最終關"
const PREVIEW_SIZE = Vector2(160, 88)
const PREVIEW_TITLE_SIZE = 12
const PREVIEW_TITLE_HEIGHT = 18
const PREVIEW_MARGIN = 1
const PREVIEW_CELL_MAX = 16.0
const PREVIEW_CELL_GAP = 1.0
const PREVIEW_START_WIDTH = 2.0
const EMPTY_COLOR = Color("22324d")
const PRESET_COLOR = Color("d8e5fa")
const ANCHOR_COLOR = Seals.SEALS.anchor.color
const START_COLOR = Color("ffe6a0")
# 圖例：預放格、錨牌、起始格。
const LEGEND = [["預放格", PRESET_COLOR], ["錨牌", ANCHOR_COLOR], ["起始格", START_COLOR]]
const LEGEND_SIZE = 11
const LEGEND_SWATCH = 9.0
const LEGEND_GAP = 4
