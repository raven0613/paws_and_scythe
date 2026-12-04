extends RefCounted

const GROUP_COLORS = {
	"straight": Color("69b8da"), "flush": Color("b088cf"),
	"full_house": Color("e0b871"), "four": Color("df8b80"), "straight_flush": Color("86cfba"),
}
# 選牌模式：挖牌與交換按鈕亮起 ACTIVE_MODE_COLOR，可以作用的牌在 Hover 顯示剩餘次數，紙箱顯示 BOX_HINT，轉換牌顯示名稱。
# 挖掉的牌確認後會永久刪除時，挖牌提示加上 DELETE_SUFFIX。
const ACTIVE_MODE_COLOR = Color("ffe28a")
const DIG_HINT = "挖牌 · 剩餘 %d 次"
const SWAP_HINT = "交換 · 剩餘 %d 次"
const BOX_HINT = "紙箱：不消耗次數"
const DELETE_SUFFIX = " · 永久刪除"
const ITEM_HINT = "使用%s"
# 選取描圖紙時，場上的牌在 Hover 顯示描圖提示。
const TRACE_HINT = "描圖：複製這張牌的點數與花色"
# 可以疊放的幽靈在 Hover 顯示疊放提示。
const COVER_HINT = "疊放在這張幽靈上"

static func number(value: float) -> String:
	return str(roundi(value))

static func multiplier(value: float) -> String:
	return ("%.2f" % value).trim_suffix("0") if is_equal_approx(value * 10, round(value * 10)) else "%.2f" % value

static func precise(value: float) -> String:
	return ("%.2f" % value).trim_suffix("0").trim_suffix("0").trim_suffix(".")
