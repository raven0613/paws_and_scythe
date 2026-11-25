extends RefCounted

# 點擊貓牌或道具後彈出的按鈕組：圖層位於遊戲與商店之上、Hover 資訊窗之下，由上往下間隔 GAP 排列，依序間隔 STAGGER 從零彈出。
const LAYER = 10
const BUTTON_SIZE = Vector2(64, 22)
const FONT_SIZE = 12
const GAP = 3.0
const STAGGER = 0.05
const POP_SCALE = 1.25
const POP = {"rise": 0.1, "settle": 0.42, "shake": 0.4, "tilt": 0.2, "cycles": 4.0, "decay": 1.6}
