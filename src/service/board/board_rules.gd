@tool
extends RefCounted

const Config = preload("res://src/configs/board/board_config.gd")

# 空盤面只能放在起始格；一般的牌放在場上的牌上下左右相鄰的空格。
# rings 大於 0 時改為場上每張牌外圍 rings 圈以內的空格，斜角也算，例如兩圈為以該牌為中心的 5×5 範圍。
# start 為真時起始格另外開放，即新一關場上只有錨牌、還沒放下本關的牌時。
static func get_placements(occupied: Array[Vector2i], rings := 0, start := false) -> Array[Vector2i]:
	if occupied.is_empty():
		return [Config.INITIAL_CELL]
	var filled := {}
	for cell in occupied:
		filled[cell] = true
	var empty := {}
	for cell in occupied:
		for offset in _offsets(rings):
			var neighbor: Vector2i = cell + offset
			if not filled.has(neighbor):
				empty[neighbor] = true
	if start and not filled.has(Config.INITIAL_CELL):
		empty[Config.INITIAL_CELL] = true
	var result: Array[Vector2i] = []
	result.assign(empty.keys())
	result.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return result


static func can_place(occupied: Array[Vector2i], cell: Vector2i, rings := 0, start := false) -> bool:
	if occupied.is_empty():
		return cell == Config.INITIAL_CELL
	if occupied.has(cell):
		return false
	if start and cell == Config.INITIAL_CELL:
		return true
	for offset in _offsets(rings):
		if occupied.has(cell + offset):
			return true
	return false


static func _offsets(rings: int) -> Array[Vector2i]:
	if rings == 0:
		return Config.NEIGHBORS
	var offsets: Array[Vector2i] = []
	for y in range(-rings, rings + 1):
		for x in range(-rings, rings + 1):
			if x != 0 or y != 0:
				offsets.append(Vector2i(x, y))
	return offsets
