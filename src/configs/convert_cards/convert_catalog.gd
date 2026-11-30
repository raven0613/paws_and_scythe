extends RefCounted

# 轉換牌以 ID 為 key。target 為作用對象：hand 指定一張手牌，board 指定一張場上的牌。
# deletes 為真的轉換牌會永久刪除目標，牌庫達到 DECK_FLOOR 時停用。price 為買價，weight 為商店抽中轉換牌類別後的品項權重。
const CARDS = {
	"scratch": {"name": "貓抓板", "text": "從手牌永久刪除一張牌，並在原位置補抽一張。",
		"target": "hand", "deletes": true, "price": 3, "weight": 1},
	"recycle": {"name": "回收桶", "text": "永久移除場上一張牌，獲得該牌點數除以 {divisor} 的金錢，無條件捨去。",
		"target": "board", "deletes": true, "price": 3, "weight": 1},
}
# 回收桶的收入為牌面點數除以 RECYCLE_DIVISOR 後無條件捨去，A 為 14 點。
const RECYCLE_DIVISOR = 3
# 正式卡面完成前，轉換牌使用空白牌底並在卡面顯示名稱。
const PLACEHOLDER_ART = "res://src/assets/card/card_bg.png"
const FLOOR_TEXT = "牌庫已達下限"

static func definitions() -> Dictionary:
	return CARDS

static func art(_id: String) -> String:
	return PLACEHOLDER_ART

static func summary(id: String) -> String:
	return CARDS[id].text.format({"divisor": RECYCLE_DIVISOR})

static func recycle_income(points: int) -> int:
	return floori(float(points) / RECYCLE_DIVISOR)
