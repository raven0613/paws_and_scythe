extends RefCounted

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Patterns = preload("res://src/service/gameplay/poker_patterns.gd")
const Marks = preload("res://src/service/card_marks/mark_scoring.gd")
const Memory = preload("res://src/service/gameplay/group_memory.gd")

# memory 記住上次結算的牌型，為各組標上連續次數與位置變化；aging 為老樹貓每連續得分一次乘上的倍數，
# 原始分數乘上 aging 的 streak 次方，group.aging 記錄這個倍數。
static func evaluate(board: Dictionary, new_cards: Array, extended_min: int = Config.EXTENDED_MIN,
		bonuses: Dictionary = Config.HAND_BONUSES, memory: RefCounted = Memory.new(), aging := 1.0) -> Dictionary:
	var groups: Array = []
	for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
		for start in board.keys():
			if board.has(start - direction):
				continue
			var line: Array = []
			var cell: Vector2i = start
			while board.has(cell):
				line.append(cell)
				cell += direction
			groups.append_array(_select_line(board, line, direction, extended_min, bonuses))
	for group in groups:
		Marks.apply(group, board)
		memory.annotate(group, board)
		group.aging = pow(aging, group.streak)
		group.score *= group.aging
	groups.sort_custom(_display_before)
	var base := 0.0
	var used := {}
	for group in groups:
		base += group.score
		for cell in group.cells:
			used[board[cell]] = true
	var high_cells: Array = []
	for cell in board.keys():
		if new_cards.has(board[cell]) and not used.has(board[cell]):
			high_cells.append(cell)
	high_cells.sort_custom(_cell_before)
	var high_cards: Array = []
	var high := 0
	for cell in high_cells:
		var points := Marks.high_points(board, cell)
		high_cards.append({"cell": cell, "points": points})
		high += points
	var multiplier := combo_multiplier(groups.size())
	return {
		"groups": groups, "base": base, "combo": groups.size(), "multiplier": multiplier,
		"high": high, "high_cards": high_cards, "total": (base + high) * multiplier,
	}

static func combo_multiplier(count: int) -> float:
	return 1 + maxi(0, count - 1) * Config.COMBO_STEP

# 依階級、長度、位置依序占用區段，剩餘區段繼續採用可成立的牌型。
# cells 為參與牌型的格子，span 為牌型占用的區段，包含其中透明的橋樑。
static func _select_line(board: Dictionary, cells: Array, direction: Vector2i, extended_min: int, bonuses: Dictionary) -> Array:
	var candidates: Array = []
	for start in cells.size():
		for end in range(start + 1, cells.size()):
			for kept in _variants(board, cells, start, end):
				for pattern in Patterns.candidates(kept.map(func(cell): return board[cell]), extended_min, bonuses):
					pattern.cells = kept
					pattern.span = cells.slice(start, end + 1)
					pattern.direction = direction
					candidates.append(pattern)
	candidates.sort_custom(_priority_before)
	var groups: Array = []
	var used := {}
	for group in candidates:
		if group.span.any(func(cell): return used.has(cell)):
			continue
		groups.append(group)
		for cell in group.span:
			used[cell] = true
	return groups

# 區段內側的橋樑可以參與或透明，回傳每一種組合參與的格子；區段兩端的牌一律參與。
# 透明的橋樑讓兩側的牌相連，不算張數也不算點數；同一區段成立多種牌型時，依階級與長度選取。
static func _variants(board: Dictionary, cells: Array, start: int, end: int) -> Array:
	var bridges: Array = []
	for index in range(start + 1, end):
		if board[cells[index]].seal_rule("bridge", false):
			bridges.append(index)
	var variants: Array = []
	for mask in 1 << bridges.size():
		var kept: Array = []
		for index in range(start, end + 1):
			var bridge := bridges.find(index)
			if bridge < 0 or (mask & (1 << bridge)) == 0:
				kept.append(cells[index])
		variants.append(kept)
	return variants

# Combo 清單依原始分數由高到低排列；同分時橫向在前，再依牌型第一格由上到下、由左到右。
static func _display_before(a: Dictionary, b: Dictionary) -> bool:
	if a.score != b.score:
		return a.score > b.score
	if a.direction != b.direction:
		return a.direction == Vector2i.RIGHT
	return _cell_before(a.cells[0], b.cells[0])

static func _priority_before(a: Dictionary, b: Dictionary) -> bool:
	var a_rank := Config.HAND_ORDER.find(a.kind)
	var b_rank := Config.HAND_ORDER.find(b.kind)
	if a_rank != b_rank:
		return a_rank < b_rank
	if a.cells.size() != b.cells.size():
		return a.cells.size() > b.cells.size()
	return _cell_before(a.cells[0], b.cells[0])

static func _cell_before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
