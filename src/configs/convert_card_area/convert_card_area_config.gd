extends RefCounted

# 每個道具占用的槽位尺寸與標準間距；整排超過區域寬度時縮小間距並重疊。
const SLOT_SIZE = Vector2(73, 92)
const ITEM_GAP = 4.0
# 編輯器預覽的道具數。
const MIN_PREVIEW_COUNT: int = 0
const DEFAULT_PREVIEW_COUNT: int = 2
const MAX_PREVIEW_COUNT: int = 4
# 點擊道具彈出的按鈕；按鈕組下緣壓在槽位上緣下方 MENU_OVERLAP。
const USE_TEXT = "使用"
const SELL_TEXT = "賣出 $%d"
const MENU_OVERLAP = 18.0
