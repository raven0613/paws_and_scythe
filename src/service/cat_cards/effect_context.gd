extends RefCounted

const Geometry = preload("res://src/service/cat_cards/board_facts.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Patterns = preload("res://src/service/gameplay/poker_patterns.gd")
const Card = preload("res://src/service/gameplay/card.gd")

# 目標與條件以本次鎖定的牌陣、原始分組及補牌前狀態建立；extended_min 為辨識修正後的延伸牌型最低張數。
# 原始分組依 Combo 清單排序，最長牌型取同長中的第一組，即原始分數最高、同分在清單前的一組。
# crossings 為同時參與兩組得分牌型的交錯牌數，sealed_cards 為場上蓋有印章的牌數；
# fresh_double 為本關還沒雙響、而且本次新出的牌同時參與兩組不同種類的得分牌型，成立時雙響的累積先算進這次。
static func build(raw: Dictionary, board: Dictionary, state: Dictionary, scoring: Array, extended_min: int) -> Dictionary:
	var context := state.duplicate(true)
	context.groups = raw.groups
	context.kinds = {}
	context.scoring = scoring
	context.highest = Modifiers.highest(raw.groups)
	context.geometry = Geometry.build(board, raw.groups, scoring)
	context.longest = 0
	context.dragon = -1
	context.lowest_points = INF
	context.board_size = board.size()
	context.sealed_cards = board.values().filter(func(card: Card): return not card.seals.is_empty()).size()
	context.facts = []
	for cell in board:
		context.lowest_points = minf(context.lowest_points, board[cell].points())
	var uses := {}
	var cell_kinds := {}
	for index in scoring:
		var group: Dictionary = raw.groups[index]
		context.kinds[group.kind] = context.kinds.get(group.kind, 0) + 1
		for cell in group.cells:
			uses[cell] = uses.get(cell, 0) + 1
			cell_kinds[cell] = cell_kinds.get(cell, {})
			cell_kinds[cell][group.kind] = true
	context.crossings = uses.values().filter(func(count: int): return count > 1).size()
	var played: Array = state.get("played", [])
	context.fresh_double = not state.get("double_done", true) and cell_kinds.keys().any(
		func(cell: Vector2i): return played.has(board[cell]) and cell_kinds[cell].size() > 1)
	if context.fresh_double:
		context.double_takes = context.get("double_takes", 0) + 1
		context.copied_double_takes = context.get("copied_double_takes", 0) + 1
	var presets: Array = state.get("presets", [])
	for index in raw.groups.size():
		var group: Dictionary = raw.groups[index]
		if group.cells.size() > context.longest:
			context.longest = group.cells.size()
			context.dragon = index
		# 點數讀取成立牌型時採用的點數；當作任何花色的牌符合同花與任一顏色的紅黑交替。
		var ranks: Array = group.ranks
		var suits := {}
		var phases := {}
		var crossing := false
		var locked := 0
		for position in group.cells.size():
			var cell: Vector2i = group.cells[position]
			var card: Card = board[cell]
			if not card.wild_suit():
				suits[card.suit] = true
				phases[card.is_red() != (position % 2 == 1)] = true
			crossing = crossing or uses.get(cell, 0) > 1
			locked += 1 if card.locked() else 0
		var consecutive := 0
		for i in range(1, ranks.size()):
			if ranks[i] == ranks[i - 1]:
				consecutive += 1
		context.facts.append({
			"same_rank": ranks.all(func(rank_value): return rank_value == ranks[0]),
			"same_suit": suits.size() <= 1, "alternating": phases.size() <= 1,
			"crossing": crossing, "consecutive": consecutive, "locked": locked,
			"nested": _nested(group, board, extended_min),
			"preset": group.cells.any(func(cell: Vector2i): return presets.has(board[cell])),
		})
	return context

# 組內每一段連續的牌依正式辨識能成立的其他牌型種類數，每種算一次。
static func _nested(group: Dictionary, board: Dictionary, extended_min: int) -> int:
	var cards: Array = group.cells.map(func(cell: Vector2i): return board[cell])
	var kinds := {}
	for start in cards.size():
		for end in range(start + 2, cards.size() + 1):
			for candidate in Patterns.candidates(cards.slice(start, end), extended_min):
				kinds[candidate.kind] = true
	kinds.erase(group.kind)
	return kinds.size()
