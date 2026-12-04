extends RefCounted

const Marks = preload("res://src/service/card_marks/mark_scoring.gd")

# 每次結算入帳後的材質與印章效果，依序為年輪成長、金礦累積、電池倒數與燒毀、傳送帶移動，傳送帶由上往下分批發動。
# room 為還能永久刪除的張數，nuggets 為各張金礦目前累積的金錢。回傳計畫：growth 與 mining 為 {card, amount}；countdown 為倒數的電池；
# 次數歸零的電池依閱讀順序在 room 以內燒毀並永久刪除，列在 burned，其餘只燒掉印章、留在原格，列在 sealed；
# conveys 為傳送帶的各批，格式見 _convey_batches；moves 為所有批次合計的 {card, from, to}，from 與 to 為結算前與最後的格子。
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
	var conveys := _convey_batches(layout)
	return {"growth": growth, "mining": mining, "countdown": countdown, "burned": burned, "sealed": sealed,
		"conveys": conveys, "moves": _moves(board, layout)}

# 傳送帶由上往下分批發動，每張只發動一次：每批為當下位置最上面一列、還沒發動的傳送帶。同一列的傳送帶各自只動自己那一直行，
# 因此同時作用；被前面的批次移動過的傳送帶，輪到時在當下的位置發動。回傳有移動的各批，每批的 conveyors 為這批移動了牌的傳送帶，
# moves 為這批的 {card, from, to}。
static func _convey_batches(layout: Dictionary) -> Array:
	var pending: Array = layout.values().filter(func(card: RefCounted): return card.seal_rule("conveyor", false))
	var batches: Array = []
	while not pending.is_empty():
		var row: int = pending.map(func(card: RefCounted): return layout.find_key(card).y).min()
		var before := layout.duplicate()
		var conveyors: Array = []
		for card in pending.filter(func(card: RefCounted): return layout.find_key(card).y == row):
			pending.erase(card)
			if _convey(layout, layout.find_key(card)):
				conveyors.append(card)
		if not conveyors.is_empty():
			batches.append({"conveyors": conveyors, "moves": _moves(before, layout)})
	return batches

static func _moves(before: Dictionary, after: Dictionary) -> Array:
	var moves: Array = []
	for cell in after:
		var origin: Variant = before.find_key(after[cell])
		if origin != cell:
			moves.append({"card": after[cell], "from": origin, "to": cell})
	return moves

# 互換上方與下方的牌；只有一邊有牌時移到另一邊的空格，任一邊是鎖鏈牌或兩邊都沒有牌時不動。回傳是否移動了牌。
static func _convey(layout: Dictionary, cell: Vector2i) -> bool:
	var above: Vector2i = cell + Vector2i.UP
	var below: Vector2i = cell + Vector2i.DOWN
	var upper: RefCounted = layout.get(above)
	var lower: RefCounted = layout.get(below)
	if (upper == null and lower == null) or (upper != null and upper.locked()) or (lower != null and lower.locked()):
		return false
	layout.erase(above)
	layout.erase(below)
	if upper != null:
		layout[below] = upper
	if lower != null:
		layout[above] = lower
	return true
