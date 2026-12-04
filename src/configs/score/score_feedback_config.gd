extends RefCounted

const ROW_POP_SCALE = 1.15
const ROW_POP_UP = 0.15
const ROW_POP_DOWN = 0.28
const COUNT_DURATION = 0.5
const COUNT_TAIL = 10.0
const COUNT_MAIN_RATIO = 0.65
const NUMBER_POP_START = 0.2
const NUMBER_POP_PEAK = 0.5
const NUMBER_POP_SCALE = 1.5
const STEP_HOLD = 0.2
# 結算完成表演結束後，最終分數停留再飛往關卡面板：一般結算停留 FINAL_HOLD 秒，
# 全像彩虹與銀河停留 HIGH_FINAL_HOLD 秒，讓火焰、銀河與暗角持續播放。
const FINAL_HOLD = 0.25
const HIGH_FINAL_HOLD = 1.0
const LEVEL_COUNT_DURATION = 0.48
# 依序入帳：各條每隔 AWARD_INTERVAL 發射一波粒子，飛行 AWARD_FLIGHT_DURATION 後中央接續累加；
# 中間各段的跑分長度等於發射間隔，最後一段使用 COUNT_DURATION。
# 有貓牌加成時，各條算完後停頓 AWARD_PHASE_HOLD 再開始入帳；發射時該條放大到 AWARD_ROW_POP_SCALE。
const AWARD_INTERVAL = 0.12
const AWARD_FLIGHT_DURATION = 0.34
const AWARD_PHASE_HOLD = 0.12
const AWARD_ROW_POP_SCALE = 1.22
const FINAL_FLIGHT_DURATION = 0.5
const PARTICLE_COUNT = 14
const PARTICLE_EMIT_SPAN = 0.12
const PARTICLE_SPREAD = 7.0
const PARTICLE_ARC = 20.0
const PARTICLE_RADIUS = 2.0
const PARTICLE_GLOW_RADIUS = 8.0
const PARTICLE_GLOW_LAYERS = 4
const PARTICLE_COLOR = Color("b5eaff")
const PARTICLE_CORE_COLOR = Color("f5fcff")
const PARTICLE_WAIT_ALPHA = 0.45
const PARTICLE_GLOW_ALPHA = 0.07
# 結算圖層由下往上：Combo 條與關卡分數等周邊標籤、衝擊波與熱浪的背景扭曲、銀河暗角、飛行粒子與高分入帳中的左上進度條、中央分數與右側倍率。
# Combo 條整條位於 LABEL_LAYER，因此蓋在貓牌區之上，重疊的條依清單順序後面的蓋在前面的上方。
const LABEL_LAYER = 11
const DISTORTION_LAYER = 12
const VIGNETTE_LAYER = 13
const PARTICLE_LAYER = 14
const NUMBER_LAYER = 15
const FAST_SPEED = 3.0
const NUMBER_FONT_SIZE = 72
const NUMBER_COLOR = Color("edf7ff")
# 中央數字雙層描邊：內層 NUMBER_OUTLINE／NUMBER_OUTLINE_SIZE 緊貼字形，外層 NUMBER_OUTER_OUTLINE／NUMBER_OUTER_OUTLINE_SIZE 畫在內層外側。
# 兩層粗細使用相同單位，外層大於內層的部分露在內層外側。
const NUMBER_OUTLINE = Color("071B2B")
const NUMBER_OUTLINE_SIZE = 8
const NUMBER_OUTER_OUTLINE = Color("e6edf7")
const NUMBER_OUTER_OUTLINE_SIZE = 16
const COMBO_FONT_SIZE = 24
const COMBO_TEXT_GAP = 8
const SCORE_COMBO_GAP = 24.0
const MULTIPLIER_FONT_SIZE = 36
const COMBO_TEXT = "combo"
const MULTIPLIER_FORMAT = "x%s"
const COMBO_COLOR = Color("d8e5fa")
const COMBO_VISIBLE_FROM = 1
const COMBO_NUMBER_POP_SCALE = 1.35
const COMBO_WORD_POP_SCALE = 1.12
const MULTIPLIER_POP_SCALE = 1.2
const COMBO_POP_UP = 0.1
const COMBO_POP_DOWN = 0.2
# 中央分數乘上倍率時，右側倍率數字在 MULTIPLIER_HIT_GROW 內以 Back Out 放大到 MULTIPLIER_HIT_SCALE，
# 同時於 MULTIPLIER_HIT_SHAKE_DURATION 內播放衰減的位移與旋轉抖動；跑分期間維持放大，
# 中央數字到位前於 MULTIPLIER_HIT_RELEASE 內補間縮回。預設值與 combo 條 Hover 相同。
const MULTIPLIER_HIT_SCALE = 1.25
const MULTIPLIER_HIT_GROW = 0.18
const MULTIPLIER_HIT_SHAKE_DURATION = 0.25
const MULTIPLIER_HIT_SHAKE = Vector2(6.0, 4.0)
const MULTIPLIER_HIT_TILT = 0.25
const MULTIPLIER_HIT_CYCLES = 2.5
const MULTIPLIER_HIT_VERTICAL_CYCLES = 4.0
const MULTIPLIER_HIT_DECAY_POWER = 2.0
const MULTIPLIER_HIT_RELEASE = 0.16
