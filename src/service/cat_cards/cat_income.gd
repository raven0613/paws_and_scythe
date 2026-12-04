extends RefCounted

# 貓牌給的錢，每筆為 {"id", "amount"}，id 為發動的持有貓牌；Copy Cat 變成給錢的貓牌時各自給一次。
# 結算時給的錢立即入帳，過關時給的錢列入過關獎勵的貓牌列。
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const DIRECTIONS = [Vector2i.RIGHT, Vector2i.DOWN]

# 結算時：懸賞貓在本關指定的牌型有一組新成立並得分時給錢，新成立指這組牌型第一次在這個位置以這個種類存在；
# 伸展貓在牌陣的寬或高達到門檻時給錢。
static func settlement(ids: Array, forms: Dictionary, result: Dictionary, board: Dictionary, bounty_kind: String) -> Array:
	var fresh: bool = result.groups.any(func(group: Dictionary): return group.scoring and group.kind == bounty_kind and group.stood == 0)
	var span := _span(board)
	var incomes: Array = []
	for id in ids:
		var rules: Dictionary = Forms.definition(id, forms).get("rules", {})
		if rules.has("bounty") and fresh:
			incomes.append({"id": id, "amount": rules.bounty})
		if rules.has("stretch") and span >= rules.span:
			incomes.append({"id": id, "amount": rules.stretch})
	return incomes

# 過關時：老主顧貓在場上有本局得分次數最多的牌型時給錢，同樣多的種類都算；棋盤貓在場上沒有同顏色的牌上下左右相鄰時給錢；
# 編織貓依同時參與橫向與直向得分牌型的交錯牌數給錢；準時貓依剩下的結算次數給錢；礦工貓讓場上還沒去除的金礦以 mine_rate 自動兌現，
# 只由第一張礦工貓列出一次。result 為過關那次結算，nuggets 為各張牌累積的金礦。
static func clear(ids: Array, forms: Dictionary, result: Dictionary, board: Dictionary, hand_counts: Dictionary,
		turns_left: int, nuggets: Dictionary, mine_rate: int) -> Array:
	var scoring: Array = result.groups.filter(func(group: Dictionary): return group.scoring)
	var top: int = hand_counts.values().max() if not hand_counts.is_empty() else 0
	var favored: bool = scoring.any(func(group: Dictionary): return hand_counts.get(group.kind, 0) == top)
	var crossed := crossings(result.groups)
	var mined := 0
	for card in board.values():
		mined += nuggets.get(card, 0) * mine_rate
	var incomes: Array = []
	var claimed := false
	for id in ids:
		var rules: Dictionary = Forms.definition(id, forms).get("rules", {})
		if rules.has("regular") and favored:
			incomes.append({"id": id, "amount": rules.regular})
		if rules.has("checker") and _checkered(board):
			incomes.append({"id": id, "amount": rules.checker})
		if rules.has("weaver") and crossed >= rules.pair:
			incomes.append({"id": id, "amount": crossed / rules.pair * rules.weaver})
		if rules.has("punctual") and turns_left > 0:
			incomes.append({"id": id, "amount": turns_left * rules.punctual})
		if rules.has("mine_rate") and mined > 0 and not claimed:
			incomes.append({"id": id, "amount": mined})
			claimed = true
	return incomes

# 同時參與兩組得分牌型的交錯牌數，即編織貓計算的張數；groups 為結算或預覽的牌型，只計入得分的組。
static func crossings(groups: Array) -> int:
	var uses := {}
	for group in groups:
		if group.scoring:
			for cell in group.cells:
				uses[cell] = uses.get(cell, 0) + 1
	return uses.values().filter(func(count: int): return count > 1).size()

# 牌陣外接矩形的寬與高中較大的格數。
static func _span(board: Dictionary) -> int:
	if board.is_empty():
		return 0
	var cells: Array = board.keys()
	var low: Vector2i = cells[0]
	var high: Vector2i = cells[0]
	for cell in cells:
		low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
		high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
	return maxi(high.x - low.x, high.y - low.y) + 1

# 上下左右相鄰的牌都不同顏色；貓掌當作任一顏色。
static func _checkered(board: Dictionary) -> bool:
	for cell in board:
		for direction in DIRECTIONS:
			var neighbor: Vector2i = cell + direction
			if board.has(neighbor) and not board[cell].wild_suit() and not board[neighbor].wild_suit() \
					and board[cell].is_red() == board[neighbor].is_red():
				return false
	return true
