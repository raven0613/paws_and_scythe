extends RefCounted

# 牌上方的 +N：高牌保底分與永久加分共用同一套跳出動作，位置在該牌上緣中央上方 GAP 處，以底部中央為縮放基準。
# 每個 +N 在 GROW_DURATION 內以 Cubic Out 從零放大到原尺寸，接著在 SPRING_DURATION 內上下彈簧震動 SPRING_CYCLES 次，
# 振幅 SPRING_AMPLITUDE 像素依 SPRING_DECAY_POWER 衰減；往上時拉高變窄、往下時壓扁變寬，形變比例為 SPRING_STRETCH。
# 收回時在 SHRINK_DURATION 內以 Back In 縮到消失。
const GROW_DURATION = 0.12
const SPRING_DURATION = 0.18
const SPRING_CYCLES = 3.0
const SPRING_AMPLITUDE = 7.0
const SPRING_DECAY_POWER = 1.5
const SPRING_STRETCH = 0.12
const SHRINK_DURATION = 0.16
# 高牌保底分：各張新出高牌依牌陣閱讀順序每隔 POP_INTERVAL 跳出，彈完時中央接續加上該張點數，
# 中間各段跑分長度等於 POP_INTERVAL，最後一張使用 score_feedback_config 的 COUNT_DURATION；中央加完後隨中央到位回饋一起收回。
const POP_INTERVAL = 0.08
# 永久加分：年輪成長、黑洞吸收與歷練貓的加分同時跳出，彈完後停留 BONUS_HOLD 秒再收回。
const BONUS_HOLD = 0.45
# +N 的字級固定，不隨牌陣縮放；GAP 為描邊下緣到牌上緣的距離。LAYER 位於牌陣（-2）上方、黑邊與固定介面（0）下方。
# 高牌保底分為白字深藍描邊，永久加分為淡綠字深綠描邊。
const GAP = 4.0
const LAYER = -1
const TEXT_FORMAT = "+%d"
const FONT_SIZE = 26
const OUTLINE_SIZE = 8
const HIGH_TEXT_COLOR = Color.WHITE
const HIGH_OUTLINE_COLOR = Color("14253c")
const BONUS_TEXT_COLOR = Color("8ef0a0")
const BONUS_OUTLINE_COLOR = Color("12331f")
