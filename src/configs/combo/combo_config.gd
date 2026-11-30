@tool
extends RefCounted

const DETAILS_TITLE_FORMAT = "%s · %d 張"

const FRAME_PATHS: PackedStringArray = [
	"res://src/assets/combo_frame_01.png",
	"res://src/assets/combo_frame_02.png",
	"res://src/assets/combo_frame_03.png",
]
const FRAME_COLOR = Color("6082b5")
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
const OFFSET_MIN = -8
const OFFSET_MAX = 4
const EDITOR_SEED = 72603
const TEST_SEED_COUNT = 32

const EXCLUDED_COLOR = Color("777f92")
