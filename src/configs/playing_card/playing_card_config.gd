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
# 正式素材完成前的材質與印章標示：材質內框距牌緣 MATERIAL_FRAME_INSET、寬 MATERIAL_FRAME_WIDTH，標示字在右上角；
# 印章為左下角半徑 SEAL_RADIUS 的圓形徽記，依蓋上的先後排在 SEAL_CENTERS，電池以剩下的次數取代標示字。
# 本次結算用過次數的紙箱標示字為 SPENT_TAG_COLOR，吸收過的黑洞徽記為 SPENT_SEAL_COLOR。
const MATERIAL_FRAME_INSET = 2.0
const MATERIAL_FRAME_WIDTH = 3.0
const MATERIAL_TAG_POSITION = Vector2(53, 3)
const SEAL_CENTERS = [Vector2(17, 75), Vector2(39, 75)]
const SEAL_RADIUS = 10.0
const MARK_TAG_SIZE = Vector2(18, 18)
const MARK_FONT_SIZE = 12
const SEAL_TEXT_COLOR = Color("203047")
const SPENT_TAG_COLOR = Color("6b7d99")
const SPENT_SEAL_COLOR = Color("3a3d48")
# Hover 說明的材質、印章與本關狀態列。
const MARK_TEXT = "%s：%s"
const SAVING_TEXT = "已儲存 %d 分"
const NUGGET_TEXT = "已累積 $%d"
const BOX_READY_TEXT = "本次結算挖掉或交換本牌不消耗次數"
const BOX_SPENT_TEXT = "本次結算已用過，挖掉或交換本牌會消耗次數"
const CHARGES_TEXT = "還能在場上結算 %d 次"
const SPENT_TEXT = "已吸收過，印章效果已用完"
const ABSORB_FLOOR_TEXT = "吸收會讓整副牌少於 %d 張時不發動"
