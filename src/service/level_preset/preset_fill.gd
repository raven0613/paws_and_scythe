extends RefCounted

# 依半成品的條件逐格從牌池挑牌：每放一張就檢查這格所在的條件，條件不合或預放牌彼此成牌型時換下一張，
# 整格都不合時退回上一格。牌池依抽牌堆洗好的順序嘗試，同一個亂數種子挑出同一組牌。
const Catalog = preload("res://src/configs/level_preset/preset_recipe_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const NEIGHBORS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const KINDS = ["straight", "flush", "alternating", "gapped"]

var _cells: Array[Vector2i]
var _pool: Array
var _extended_min: int
var _validate: bool
var _budget := Catalog.SEARCH_LIMIT
# 依格子列出涵蓋這格的條件；_board 為目前挑好的預放牌，_used 為已挑出的牌。
var _checks := {}
var _board := {}
var _used := {}

# 列出半成品在這個形狀上的條件，每個條件為 {"kind", "cells"}，紅黑交替另有 phases 記錄各格在線上的奇偶。
# shape 為形狀的全部格子，cells 為實際要放牌的格子；半成品任何一項條件在形狀上沒有符合的線時回傳空陣列。
static func checks(recipe: Dictionary, lines: Array, shape: Array[Vector2i], cells: Array[Vector2i]) -> Array:
	var filled := {}
	for cell in cells:
		filled[cell] = true
	var members := {}
	for cell in shape:
		members[cell] = true
	var result: Array = []
	for kind in KINDS:
		if not recipe.get(kind, false):
			continue
		var found: Array = []
		for line in lines:
			found.append_array(_line_checks(kind, line, filled, members))
		if found.is_empty():
			return []
		result.append_array(found)
	return result

static func _line_checks(kind: String, line: Array[Vector2i], filled: Dictionary, members: Dictionary) -> Array:
	var placed: Array = line.filter(func(cell: Vector2i): return filled.has(cell))
	match kind:
		"straight", "flush":
			return [{"kind": kind, "cells": placed}] if placed.size() >= Catalog.RUN_MIN else []
		"alternating":
			if placed.size() < 2:
				return []
			var phases := {}
			for index in line.size():
				phases[line[index]] = index % 2 == 1
			return [{"kind": kind, "cells": placed, "phases": phases}]
	var pairs: Array = []
	var index := 0
	while index + 2 < line.size():
		if filled.has(line[index]) and not members.has(line[index + 1]) and filled.has(line[index + 2]):
			pairs.append({"kind": kind, "cells": [line[index], line[index + 2]]})
			index += 3
		else:
			index += 1
	return pairs

# 回傳 {格子: 牌}，依 cells 的順序排列；湊不出來時回傳空字典。validate 為真時預放牌彼此不能成牌型。
static func fill(cells: Array[Vector2i], conditions: Array, pool: Array, extended_min: int, validate := true) -> Dictionary:
	var search := new(cells, conditions, pool, extended_min, validate)
	return search._board if search._place(0) else {}

func _init(cells: Array[Vector2i], conditions: Array, pool: Array, extended_min: int, validate: bool) -> void:
	_cells = cells
	_pool = pool
	_extended_min = extended_min
	_validate = validate
	for check in conditions:
		for cell in check.cells:
			if not _checks.has(cell):
				_checks[cell] = []
			_checks[cell].append(check)

func _place(depth: int) -> bool:
	if depth == _cells.size():
		return true
	var cell := _cells[depth]
	for card in _pool:
		if _used.has(card):
			continue
		if _budget == 0:
			return false
		_budget -= 1
		_board[cell] = card
		if _fits(cell) and _clear(cell):
			_used[card] = true
			if _place(depth + 1):
				return true
			_used.erase(card)
		_board.erase(cell)
	return false

func _fits(cell: Vector2i) -> bool:
	for check in _checks.get(cell, []):
		var cards: Array = []
		for spot in check.cells:
			if _board.has(spot):
				cards.append(_board[spot])
		if not _holds(check, cards):
			return false
	return true

func _holds(check: Dictionary, cards: Array) -> bool:
	match check.kind:
		"straight":
			return _in_run(cards)
		"flush":
			return _shared(cards.filter(_fixed).map(func(card): return card.suit))
		"alternating":
			var colors: Array = []
			for spot in check.cells:
				if _board.has(spot) and not _board[spot].wild_suit():
					colors.append(_board[spot].is_red() != check.phases[spot])
			return _shared(colors)
	return cards.size() < 2 or cards[0].rank == cards[1].rank

# 點數互不相同，並且全部落在同一段環狀的五連號內。
static func _in_run(cards: Array) -> bool:
	var ranks := {}
	for card in cards:
		if ranks.has(card.rank):
			return false
		ranks[card.rank] = true
	var count := Rules.RANKS.size()
	for start in count:
		if ranks.keys().all(func(rank_value: int): return posmod(rank_value - 1 - start, count) < Rules.EXTENDED_MIN):
			return true
	return false

static func _fixed(card: RefCounted) -> bool:
	return not card.wild_suit()

static func _shared(values: Array) -> bool:
	return values.all(func(value): return value == values[0])

# 只有這張牌與其他預放牌相鄰時才可能成牌型，此時以正式的牌型辨識確認預放牌彼此沒有牌型。
func _clear(cell: Vector2i) -> bool:
	if not _validate or not NEIGHBORS.any(func(direction: Vector2i): return _board.has(cell + direction)):
		return true
	return Scoring.evaluate(_board, [], _extended_min).groups.is_empty()
