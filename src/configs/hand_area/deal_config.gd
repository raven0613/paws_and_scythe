extends RefCounted

const CARD_INTERVAL = 0.07
const GROW_DURATION = 0.09
const FLIGHT_DURATION = 0.22
const INITIAL_SCALE = 0.08
const LAUNCH_SCALE = 0.42
# 發牌期間的牌位於畫面的 FLIGHT_LAYER，從牌庫圖示出發時蓋在介面上，落定後回到手牌或盤面的圖層。
const FLIGHT_LAYER = 20
