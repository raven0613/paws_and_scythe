@tool
extends RefCounted

const DETAILS_TITLE_FORMAT = "%s · %d 張"

const FRAME_PATHS: PackedStringArray = [
	"res://src/assets/combo_frame_01.png",
	"res://src/assets/combo_frame_02.png",
	"res://src/assets/combo_frame_03.png",
]
const FRAME_COLOR = Color("6082b5")
# 本回合新成立的得分牌型使用 FRESH_FRAME_COLOR 外框，新成立指上次結算時不存在的同一組牌型；結算入帳後在 FRAME_BLEND_DURATION 內
# 補間回 FRAME_COLOR。被王牌貓排除的牌型使用一般外框，結算時與其他排除的列一起變暗。
const FRESH_FRAME_COLOR = Color("759fe0")
const FRAME_BLEND_DURATION = 0.3
const TEXT_COLOR = Color("d8e5fa")
const SCORE_COLOR = Color("fff0c2")
# 已去除的撲滿以金色框的特殊條接在清單最後，顯示下一次結算最後入帳的分數，不算 Combo 數。
const RELEASE_KIND = "release"
const RELEASE_FRAME_COLOR = Color("e0b24a")
const RELEASE_SCORE_COLOR = Color("ffd05a")
const RELEASE_TEXT = "撲滿去除時釋放的儲存分數，在下一次結算的所有倍率之後入帳，不算 Combo 數。"
const SHADOW_COLOR = Color("151c28")
const SHADOW_OFFSET = Vector2(3, 3)
const SLICE_MARGIN = 8
const TEXT_PADDING = Vector2(12, 4)
const FONT_SIZE = 12
const ROW_GAP = 4.0
# 清單底部與貓牌區背景頂端保留 CAT_AREA_GAP；排不下時壓縮列距，條與條重疊，後面的條疊在前面的條之上。
const CAT_AREA_GAP = 6.0
const OFFSET_MIN = -8
const OFFSET_MAX = 4
const EDITOR_SEED = 72603
const TEST_SEED_COUNT = 32

const EXCLUDED_COLOR = Color("777f92")
