@tool
extends RefCounted

# 盤面在畫面上的圖層，背景位於 BOARD_LAYER - 1。盤面內的狀態由低到高為牌型聚焦 1、Hover 呼吸 2（card_hover_config.gd）、
# 牌型成立上浮 3（group_animation_config.gd）、選取 SELECTED_LAYER、結算亮相 5（showcase_config.gd）與只在場上移動的飛行
# BOARD_FLIGHT_LAYER（action_animation_config.gd），疊加後最高為 9，因此場上的牌全部位於介面之下。
const BOARD_LAYER = -10
const INITIAL_CELL = Vector2i.ZERO
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const CARD_SIZE = Vector2(73, 92)
const CARD_GAP = Vector2(4, 4)
# 被壓住的幽靈相對格子的位移，從上方的牌後面露出一角；被壓住或浮上來時在 BURIED_SHIFT_DURATION 內以 Back Out
# 移到露出一角的位置或格子中央。
const BURIED_OFFSET = Vector2(-6, -6)
const BURIED_SHIFT_DURATION = 0.22
# 選取或拖曳的牌可以疊放的幽靈不顯示待放格，改由整張牌每 COVER_BREATH_PERIOD 秒以 Sine In Out 在不透明與
# COVER_BREATH_MIN_ALPHA 之間呼吸一次。拖曳鎖定的幽靈與描圖目標停止呼吸並恢復不透明，亮度提高到 DROP_LOCK_BRIGHTNESS 倍。
# 開始與結束呼吸、鎖定與解除都在 COVER_FADE_DURATION 內平滑過渡。
const COVER_BREATH_PERIOD = 1.6
const COVER_BREATH_MIN_ALPHA = 0.35
const DROP_LOCK_BRIGHTNESS = 1.4
const COVER_FADE_DURATION = 0.14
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
# 點選場上的牌：以 Back Out 衝到 SELECT_PEAK，再以 Elastic 落在 SELECTED_SCALE 並旋轉抖動，選取期間位於 SELECTED_LAYER，
# 高於牌型聚焦、Hover 呼吸與牌型成立的上浮，低於飛行中的牌；多張選取時最後點選的位於最上方。選取只以放大與圖層呈現。
# 取消選取時在 DESELECT_DURATION 內以 Quad Out 縮回原尺寸。SELECT_POP 欄位與 pop_burst.gd 相同。
const SELECTED_SCALE = 1.1
const SELECT_PEAK = 1.22
const SELECT_POP = {"rise": 0.08, "settle": 0.36, "shake": 0.3, "tilt": 0.1, "cycles": 3.0, "decay": 1.8}
const DESELECT_DURATION = 0.12
const SELECTED_LAYER = 4
# 彈出在牌陣上方的介面加入此群組，所占範圍的滑鼠與觸控輸入由該介面接收。
const POPUP_GROUP = &"board_popup"
