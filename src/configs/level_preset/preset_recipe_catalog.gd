extends RefCounted

# 開局半成品的種類，條件套用在形狀的每一條線上，weight 為抽中的權重：
# straight：至少 RUN_MIN 張牌的線上點數互不相同，落在同一段五連號內；
# flush：至少 RUN_MIN 張牌的線上同花色，貓掌當作任何花色；
# alternating：兩張以上牌的線上依格子順序紅黑交替，貓掌當作任一顏色；
# gapped：線上「牌、空格、牌」的兩張同點數，由前往後取互不重疊的組合。
# 形狀沒有符合條件的線時不抽這一種；抽到的種類湊不出來時依權重換下一種，全部湊不出來時放散牌，散牌也湊不出來時隨機放牌。
const RECIPES = {
	"straight": {"weight": 3, "straight": true},
	"flush": {"weight": 3, "flush": true},
	"alternating": {"weight": 3, "alternating": true},
	"gapped_three": {"weight": 2, "gapped": true},
	"straight_flush": {"weight": 1, "straight": true, "flush": true},
}
# 散牌只要求預放牌彼此不成牌型；隨機不設條件。
const SCATTER = "scatter"
const RANDOM = "random"
const RUN_MIN = 3
# 從手上打出才發揮作用的牌：抽牌堆裡其他牌足夠時不拿來預放。
const HAND_PLAY_MATERIALS = ["traces"]
const HAND_PLAY_SEALS = ["absorbs", "rings"]
# 每一種半成品最多嘗試的候選牌次數，超過時視為湊不出來，讓開局的計算量維持在固定範圍內。
const SEARCH_LIMIT = 3000
