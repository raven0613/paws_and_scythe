extends RefCounted

const Config = preload("res://src/configs/gameplay/game_rules.gd")

# 跨結算記住場上的牌型，每關開始時清空。同一組牌型指組成的牌與牌型都相同，也就是同一條 Combo 條；
# 同一位置另外要求每張牌留在原格。牌型被破壞指上次結算時的牌型，在這次結算時已不存在。
# lineages：上次結算時存在的每組牌型連續得分的結算次數，存在但沒有得分時為 0；
# positions：每組牌型在同一位置連續存在的結算次數；cells：上次結算時每張牌所在的格子；
# groups：上次結算時的每組牌型，記錄牌型種類 kind 與組成的牌 cards。
# scored：本關在得分牌型中結算過的牌；broken：本關有一次結算時，上次結算的牌型已被破壞。
var lineages := {}
var positions := {}
var cells := {}
var groups: Array = []
var scored := {}
var broken := false

static func lineage(group: Dictionary, board: Dictionary) -> String:
	var ids: Array = group.cells.map(func(cell: Vector2i): return board[cell].id)
	ids.sort()
	return "%s:%s" % [group.kind, ids]

static func position(group: Dictionary, board: Dictionary) -> String:
	return "%s:%s" % [group.kind, group.cells.map(func(cell: Vector2i): return [cell, board[cell].id])]

# 為牌型標上 streak（連續得分次數）、stood（同一位置連續存在次數）、fresh（上次結算時不存在）
# 與 moved（包含位置跟上次結算時不同的牌）。
func annotate(group: Dictionary, board: Dictionary) -> void:
	var key := lineage(group, board)
	group.streak = lineages.get(key, 0)
	group.stood = positions.get(position(group, board), 0)
	group.fresh = not lineages.has(key)
	group.moved = group.cells.any(func(cell: Vector2i): return cells.has(board[cell]) and cells[board[cell]] != cell)

# 上次結算的每一組牌型，牌都還在現在的同一組裡，牌型階級相同或更高；延長、升階與移動位置都算保留。
func _kept(current: Array, board: Dictionary) -> bool:
	return groups.all(func(old: Dictionary): return current.any(func(group: Dictionary): return _holds(group, board, old)))

static func _holds(group: Dictionary, board: Dictionary, old: Dictionary) -> bool:
	var members: Array = group.cells.map(func(cell: Vector2i): return board[cell])
	return Config.HAND_ORDER.find(group.kind) <= Config.HAND_ORDER.find(old.kind) and old.cards.all(func(card): return members.has(card))

# 本關至少有一組牌型得分，而且每次結算都保留上次結算的牌型。
func clean() -> bool:
	return not broken and not scored.is_empty()

# 結算入帳後記下這次的牌型；得分的組連續次數加一，存在但沒有得分的組歸零，消失的組不再記錄。
func record(result: Dictionary, board: Dictionary) -> void:
	broken = broken or not _kept(result.groups, board)
	var next_lineages := {}
	var next_positions := {}
	groups = result.groups.map(func(group: Dictionary): return {"kind": group.kind, "cards": group.cells.map(func(cell: Vector2i): return board[cell])})
	for group in result.groups:
		var key := lineage(group, board)
		next_lineages[key] = lineages.get(key, 0) + 1 if group.scoring else 0
		var spot := position(group, board)
		next_positions[spot] = positions.get(spot, 0) + 1
		if group.scoring:
			for cell in group.cells:
				scored[board[cell]] = true
	lineages = next_lineages
	positions = next_positions
	cells = {}
	for cell in board:
		cells[board[cell]] = cell

func clear() -> void:
	lineages.clear()
	positions.clear()
	cells.clear()
	groups.clear()
	scored.clear()
	broken = false
