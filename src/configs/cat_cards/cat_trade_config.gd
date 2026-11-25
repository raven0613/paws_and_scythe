extends RefCounted

# 點擊貓牌後在卡片下緣彈出賣出按鈕，BUTTON_OVERLAP 為按鈕壓在卡片下緣的高度。
const SELL_TEXT = "賣出 $%d"
const BUTTON_OVERLAP = 14.0
# 賣出：卡片往上彈起放大，再旋轉縮小消失；其餘貓牌接著以 SLIDE_DURATION 平滑移到新位置。
const VANISH = {"lift_scale": 1.3, "lift_height": 14.0, "lift_duration": 0.14, "shrink_duration": 0.24, "spin": 2.4}
const SLIDE_DURATION = 0.26
# 購買：貓牌從零彈出到 ARRIVAL_POP_SCALE 再回彈，同時旋轉抖動。
const ARRIVAL_POP_SCALE = 1.35
const POP = {"rise": 0.1, "settle": 0.42, "shake": 0.4, "tilt": 0.2, "cycles": 4.0, "decay": 1.6}
