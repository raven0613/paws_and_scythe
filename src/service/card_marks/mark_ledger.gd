extends RefCounted

const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

# 記在牌上、從場上去除時兌現的數值，只在本關有效：
# savings 為撲滿儲存的分數，releases 為已去除、等待下一次結算入帳的釋放，每筆為牌、印章與分數；
# nuggets 為金礦累積的金錢，mined 為本次結算待確認的去除兌現的帳，每筆記下兌現前的累積 nuggets 與實付 paid，撤銷時退回。
var savings: Dictionary = {}
var releases: Array[Dictionary] = []
var nuggets: Dictionary = {}
var mined: Dictionary = {}

# 牌離開場上：撲滿的儲存轉為釋放，回傳金礦兌現的金錢，為累積的金錢乘上 rate。
func cash_out(card: RefCounted, rate := 1) -> int:
	if savings.get(card, 0.0) > 0.0:
		releases.append({"card": card, "seal": card.seal_with("saving"), "amount": savings[card]})
	savings.erase(card)
	var paid: int = nuggets.get(card, 0) * rate
	if paid > 0:
		mined[card] = {"nuggets": nuggets[card], "paid": paid}
	nuggets.erase(card)
	return paid

# 撤銷去除：釋放的分數收回撲滿，回傳退回金礦的金錢。
func restore(card: RefCounted) -> int:
	for release in releases:
		if release.card == card:
			savings[card] = release.amount
			releases.erase(release)
			break
	var refund: int = 0
	if mined.has(card):
		nuggets[card] = mined[card].nuggets
		refund = mined[card].paid
	mined.erase(card)
	return refund

# 每次結算後，cards 中的撲滿依印章的比例儲存本次得分。
func save(cards: Array, earned: float) -> void:
	for card in cards:
		var rate: float = card.seal_rule("saving", 0.0)
		if rate > 0.0:
			savings[card] = savings.get(card, 0.0) + earned * rate

# 金礦依 seal_aftermath 的計畫累積金錢。
func mine(entries: Array) -> void:
	for entry in entries:
		nuggets[entry.card] = nuggets.get(entry.card, 0) + entry.amount

# 牌失去撲滿印章時清掉儲存；換上新的材質時清掉金礦累積的金錢。
func drop_seals(card: RefCounted, dropped: Array) -> void:
	if dropped.any(func(id: String): return Seals.SEALS[id].has("saving")):
		savings.erase(card)

func drop_material(card: RefCounted) -> void:
	nuggets.erase(card)

func clear() -> void:
	savings.clear()
	releases.clear()
	nuggets.clear()
	mined.clear()
