extends RefCounted

# 動作期間的圖層：經過牌庫或手牌的飛行與去除到棄牌堆的下落位於畫面的 FLIGHT_LAYER，蓋在介面上；
# 只在場上移動的牌位於盤面內的 BOARD_FLIGHT_LAYER，高於盤面內的其他狀態，整個盤面留在介面之下，見 board_config.gd。
const FLIGHT_LAYER = 20
const BOARD_FLIGHT_LAYER = 8
# 放牌與撤銷出牌：離開桌面的高度在飛行進度 PLACE_APEX 時最高，之前快速升起、之後加速落下拍上目的地；
# 最高時牌面抬到上方牌高 PLACE_ARC_HEIGHT 倍的位置，牌面放大與陰影偏移見 flight_animation_config。
const PLACE_FLIGHT_DURATION = 0.26
const PLACE_ARC_HEIGHT = 0.25
const PLACE_APEX = 0.45
# 拖曳放開：落入待放格以臨界阻尼彈簧在 DROP_DURATION 內從放開時的高度加速拍下，接放牌落地回彈；
# 未落在待放格時在 DRAG_RETURN_DURATION 內飛回原手牌槽位，接輕量回彈。
const DROP_DURATION = 0.16
const DRAG_RETURN_DURATION = 0.26
const UNDO_PLACE_DURATION = 0.24
# 讓位在回手飛行結束前完成，實際時間取兩者較短值。
const UNDO_HAND_SHIFT_DURATION = 0.18
const UNDO_SWAP_DURATION = 0.3
const UNDO_DIG_SPEED = 1.3
const SWAP_DURATION = 0.3
const SWAP_ARC_HEIGHT = 0.2
const SWAP_TILT = 0.08
const DIG_SHAKE_DURATION = 0.08
const DIG_SHAKE_CYCLES = 3.0
const DIG_SHAKE_WIDTH = 0.04
const DIG_SHAKE_TILT = 0.045
const DIG_EJECT_SPEED = 1.3
const DIG_SPEED = 1.0
const DIG_RISE_HEIGHT = 1.0 / 3.0
const DIG_APEX_TIME = 0.16
const DIG_SIDE_WIDTH = 1.0
const DIG_TILT = 0.24
const DIG_EXIT_MARGIN = 4.0
# 一次挖掉多張牌時依選取順序每隔 BATCH_DIG_STAGGER 彈出一張，撤銷時由最後一張起以同樣間隔飛回。
const BATCH_DIG_STAGGER = 0.07
const DISCARD_DURATION = 0.32
const DISCARD_INTERVAL = 0.045
const DISCARD_TILT = -0.35
const DISCARD_FADE_START = 0.75
# 永久刪除：在 DELETE_LIFT_DURATION 內放大到 DELETE_LIFT_SCALE 並抬高牌高的 DELETE_LIFT_HEIGHT 倍，
# 再於 DELETE_SHRINK_DURATION 內旋轉 DELETE_SPIN 弧度縮小到零。
const DELETE_LIFT_SCALE = 1.25
const DELETE_LIFT_HEIGHT = 0.2
const DELETE_LIFT_DURATION = 0.14
const DELETE_SHRINK_DURATION = 0.26
const DELETE_SPIN = 2.4
# 蓋上材質或印章、年輪成長與傳送帶發動的牌放大到 STAMP_POP_SCALE 再回彈並抖動，期間高出原圖層 POP_RAISE。
const STAMP_POP_SCALE = 1.2
const POP_RAISE = 1
const STAMP_POP = {"rise": 0.1, "settle": 0.4, "shake": 0.32, "tilt": 0.12, "cycles": 4.0, "decay": 1.6}
# 擋住門神貓的牌在 BLOCKED_DURATION 內以 BLOCKED_COLOR 呼吸閃紅 BLOCKED_PULSES 次，同時左右微震 BLOCKED_SHAKES 次、
# 幅度 BLOCKED_SHAKE 像素並逐漸收小。
const BLOCKED_COLOR = Color("ff6b6b")
const BLOCKED_DURATION = 0.9
const BLOCKED_PULSES = 2.0
const BLOCKED_SHAKES = 5.0
const BLOCKED_SHAKE = 4.0
# 換花色與點數的牌翻面：收窄與翻回各 FLIP_DURATION，翻回後接 STAMP_POP 的彈跳；多張依點選順序每隔 FLIP_STAGGER 翻面。
const FLIP_DURATION = 0.09
const FLIP_STAGGER = 0.08
