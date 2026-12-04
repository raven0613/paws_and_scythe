@tool
extends RefCounted

const INITIAL_CELL = Vector2i.ZERO
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const CARD_SIZE = Vector2(73, 92)
const CARD_GAP = Vector2(4, 4)
# 被壓住的幽靈相對格子的位移，從上方的牌後面露出一角。
const BURIED_OFFSET = Vector2(-6, -6)
const CELL_STEP = CARD_SIZE + CARD_GAP
const VIEW_PADDING = 12.0
const DEFAULT_ZOOM = 1.0
const FIT_DURATION = 0.18
const MIN_ZOOM = 0.12
const MAX_ZOOM = 2.0
const ZOOM_STEP = 1.12
const BUTTON_ZOOM_DURATION = 0.18
const TRACKPAD_ZOOM_SENSITIVITY = 0.08
# 按下與放開的距離不超過 TAP_DISTANCE 像素視為點按，觸控與滑鼠左鍵共用。
const TAP_DISTANCE = 12.0
const GROUP_HOVER_SCALE = 1.07
const GROUP_HOVER_DURATION = 0.14
# 點選場上的牌：以 Back Out 衝到 SELECT_PEAK，再以 Elastic 落在 SELECTED_SCALE 並旋轉抖動，選取期間位於 SELECTED_LAYER；
# 取消選取時在 DESELECT_DURATION 內以 Quad Out 縮回原尺寸。SELECT_POP 欄位與 pop_burst.gd 相同。
const SELECTED_SCALE = 1.1
const SELECT_PEAK = 1.22
const SELECT_POP = {"rise": 0.08, "settle": 0.36, "shake": 0.3, "tilt": 0.1, "cycles": 3.0, "decay": 1.8}
const DESELECT_DURATION = 0.12
const SELECTED_LAYER = 1
# 彈出在牌陣上方的介面加入此群組，所占範圍的滑鼠與觸控輸入由該介面接收。
const POPUP_GROUP = &"board_popup"
