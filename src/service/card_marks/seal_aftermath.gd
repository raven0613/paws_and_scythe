extends RefCounted

const Marks = preload("res://src/service/card_marks/mark_scoring.gd")

# 每次結算入帳後的材質與印章效果，依序為年輪成長、金礦累積、電池倒數與燒毀、傳送帶移動，傳送帶依閱讀順序逐張作用。
# room 為還能永久刪除的張數，nuggets 為各張金礦目前累積的金錢。回傳計畫：growth 與 mining 為 {card, amount}；countdown 為倒數的電池；
# 次數歸零的電池依閱讀順序在 room 以內燒毀並永久刪除，列在 burned，其餘只燒掉印章、留在原格，列在 sealed；
# moves 為 {card, from, to}，from 與 to 為移動前後的格子。
static func plan(board: Dictionary, result: Dictionary, room: int, nuggets: Dictionary) -> Dictionary:
	var growth: Array = []
	var mining: Array = []
	for cell in Marks.participants(result):
		var card: RefCounted = board[cell]
		var amount: int = card.seal_rule("growth", 0) * Marks.times(card)
		if amount > 0:
			growth.append({"card": card, "amount": amount})
		var mined: int = mini(card.material_rule("mine", 0) * Marks.times(card), card.material_rule("mine_cap", 0) - nuggets.get(card, 0))
		if mined > 0:
			mining.append({"card": card, "amount": mined})
	var cells: Array = board.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var countdown: Array = []
	var burned: Array = []
	var sealed: Array = []
	for cell in cells:
		var card: RefCounted = board[cell]
		var battery: String = card.seal_with("burns")
		if not battery.is_empty():
			countdown.append(card)
			if card.charges[battery] <= 1:
				(burned if burned.size() < room else sealed).append(cell)
	var layout := board.duplicate()
	for cell in burned:
		layout.erase(cell)
	for cell in cells:
		if layout.has(cell) and layout[cell].seal_rule("conveyor", false):
			_convey(layout, cell)
	var moves: Array = []
	for cell in layout:
		var origin: Variant = board.find_key(layout[cell])
		if origin != cell:
			moves.append({"card": layout[cell], "from": origin, "to": cell})
	return {"growth": growth, "mining": mining, "countdown": countdown, "burned": burned, "sealed": sealed, "moves": moves}

# 互換上方與下方的牌；只有一邊有牌時移到另一邊的空格，任一邊是鎖鏈牌時不動。
static func _convey(layout: Dictionary, cell: Vector2i) -> void:
	var above: Vector2i = cell + Vector2i.UP
	var below: Vector2i = cell + Vector2i.DOWN
	var upper: RefCounted = layout.get(above)
	var lower: RefCounted = layout.get(below)
	if (upper == null and lower == null) or (upper != null and upper.locked()) or (lower != null and lower.locked()):
		return
	layout.erase(above)
	layout.erase(below)
	if upper != null:
		layout[below] = upper
	if lower != null:
		layout[above] = lower
