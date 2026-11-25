extends RefCounted

# 吃掉：BITE_COUNT 口在 DURATION 秒內咬完，每口間隔相同，最後一口落在 DURATION，加分數字同時跑完。
# 由上往下咬：每口從剩餘圖案最上方 BITE_TOP_RANGE 高度比例內的輪廓隨機開咬，越小越嚴格由上往下，越大左右變化越多。
# 份量依各口權重分配整個點心，權重在 1 上下浮動 BITE_AMOUNT_JITTER，0 為每口相同。
const BITE_COUNT = 3
const DURATION = 0.7
const BITE_TOP_RANGE = 0.25
const BITE_AMOUNT_JITTER = 0.35

# 起手：先壓成 READY_SQUASH，再以 Back Out 放大到 LIFT_SCALE 並抬高 LIFT_HEIGHT，準備被咬。
const READY_SQUASH = Vector2(1.25, 0.72)
const READY_DURATION = 0.07
const LIFT_SCALE = 1.4
const LIFT_HEIGHT = 4.0
const LIFT_DURATION = 0.16

# 每咬一口：點心被往下頓 RECOIL 像素並快速震動，同時壓成 BITE_SQUASH 再彈回。
# 震動位移 SHAKE_OFFSET、旋轉 SHAKE_TILT 依 SHAKE_DECAY 衰減；每多咬一口，力道增加 STRENGTH_STEP 的比例。
const RECOIL = 9.0
const BITE_SQUASH = Vector2(1.16, 0.8)
const SQUASH_RECOVER = 0.26
const SHAKE_OFFSET = Vector2(4.5, 3.5)
const SHAKE_TILT = 0.2
const SHAKE_CYCLES = 6.0
const SHAKE_VERTICAL_CYCLES = 8.0
const SHAKE_DURATION = 0.26
const SHAKE_DECAY = 1.3
const STRENGTH_STEP = 0.3

# 碎屑：每口從被咬掉的像素中噴出 CRUMB_COUNT 顆方形像素，顏色取自該像素，最後一口為 CRUMB_FINAL_RATIO 倍；
# 由上緣往上、向兩側各散開 CRUMB_SPREAD 弧度噴出，另加向上的 CRUMB_LIFT 速度，受 CRUMB_GRAVITY 落下。
const CRUMB_COUNT = 30
const CRUMB_FINAL_RATIO = 2.2
const CRUMB_SPEED = Vector2(70, 330)
const CRUMB_SPREAD = 1.1
const CRUMB_LIFT = 110.0
const CRUMB_GRAVITY = 820.0
const CRUMB_SIZE = Vector2(2.0, 5.5)
const CRUMB_LIFETIME = Vector2(0.35, 0.75)

# 加分文字：中心在點心槽位上緣上方 GAIN_OFFSET，從零彈出，滾動的數字只在 GAIN_WINDOW_HEIGHT 高度內顯示；
# 每咬一口放大到 GAIN_BITE_SCALE 再彈回，最後一口以 GAIN_FINAL_SCALE 放大抖動、亮成 GAIN_FLASH，
# 並從文字噴出 GAIN_SPARK_COUNT 顆同色方形像素，停留 GAIN_HOLD 後在 GAIN_SHRINK 內縮小消失。
const GAIN_OFFSET = 10.0
const GAIN_WINDOW_HEIGHT = 30.0
const GAIN_SPARK_COUNT = 26
const GAIN_FONT_SIZE = 22
const GAIN_COLOR = Color("fff0c2")
const GAIN_FLASH = Color("ffffff")
const GAIN_OUTLINE = Color("14253c")
const GAIN_OUTLINE_SIZE = 7
const GAIN_ENTER_SCALE = 1.35
const GAIN_BITE_SCALE = 1.25
const GAIN_FINAL_SCALE = 1.8
const GAIN_POP = {"rise": 0.06, "settle": 0.3, "shake": 0.24, "tilt": 0.1, "cycles": 4.0, "decay": 1.6}
const GAIN_FINAL_POP = {"rise": 0.08, "settle": 0.5, "shake": 0.42, "tilt": 0.2, "cycles": 5.0, "decay": 1.6}
const GAIN_FLASH_DURATION = 0.4
const GAIN_HOLD = 0.6
const GAIN_SHRINK = 0.16

# 吃掉期間顯示在其他介面與購買飛行之上。
const EAT_LAYER = 119

# 滑過點心時放大並抖動，離開時恢復。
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
