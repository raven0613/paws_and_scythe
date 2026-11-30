extends RefCounted

# 商店與轉換牌區共用的道具動作：Hover、取得、賣出與持有數改變時的滑動。
# 滑過道具時放大並抖動，離開時恢復。
const HOVER = {
	"scale": 1.14, "scale_duration": 0.12, "shake_duration": 0.3, "shake": Vector2(1.5, 1.0), "tilt": 0.12,
	"cycles": 3.0, "vertical_cycles": 2.0, "decay_power": 1.6, "release_duration": 0.14, "layer": 1,
}
# 取得時從零彈出並旋轉抖動。
const ARRIVAL_SCALE = 1.4
const ARRIVAL_POP = {"rise": 0.1, "settle": 0.42, "shake": 0.4, "tilt": 0.25, "cycles": 4.0, "decay": 1.6}
# 賣出時往上彈起放大，再旋轉縮小消失。
const VANISH = {"lift_scale": 1.3, "lift_height": 14.0, "lift_duration": 0.14, "shrink_duration": 0.24, "spin": 2.4}
# 持有數改變時滑到新位置的時間。
const SLIDE_DURATION = 0.3
