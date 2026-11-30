@tool
extends RefCounted

const SELECTION_COLOR = Color("ffe28a")
const HOVER_COLOR = Color(0.69, 0.81, 0.98, 0.12)
const OUTLINE_WIDTH = 2.0
const MARK_ALPHA = 0.45
const HIGHLIGHT_ALPHA = 0.3
# 選牌模式中不能作用的牌以 DIM_COLOR 調暗整張牌面。
const DIM_COLOR = Color(0.38, 0.4, 0.48)
# Hover 說明的永久加分列。
const BONUS_TEXT = "永久加分 +%d"
