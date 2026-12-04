extends RefCounted

# 開局半成品的形狀：依權重抽出、隨機左右或上下翻轉、對準起始格，並找出形狀上的線。
const Catalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")
const ORIENTATIONS = 4

# 回傳 {"shape": 形狀 ID, "cells": 對準起始格後的格子}。
static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var weights := {}
	for id in Catalog.SHAPES:
		weights[id] = Catalog.SHAPES[id].weight
	var id := Weighted.pick(rng, weights)
	return {"shape": id, "cells": center(orient(Catalog.SHAPES[id].cells, rng.randi_range(0, ORIENTATIONS - 1)))}

# 形狀以橫向定義，只做翻轉，寬度維持大於或等於高度：turn 的第一個位元左右翻轉，第二個位元上下翻轉，兩者都翻等於轉半圈。
static func orient(cells: Array, turn: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in cells:
		result.append(Vector2i(-cell.x if turn & 1 else cell.x, -cell.y if turn & 2 else cell.y))
	return result

# 外框中心對準起始格，中心落在兩格之間時取左上那一格。
static func center(cells: Array[Vector2i]) -> Array[Vector2i]:
	var low := cells[0]
	var high := cells[0]
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	var offset := BoardConfig.INITIAL_CELL - low - (high - low) / 2
	var result: Array[Vector2i] = []
	for cell in cells:
		result.append(cell + offset)
	return result

# 同一橫列或直行上有兩張以上預放牌時，從第一張到最後一張依序列出格子，成為一條線。
static func lines(cells: Array[Vector2i]) -> Array:
	var result: Array = []
	for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
		var groups := {}
		for cell in cells:
			var key: int = cell.y if direction == Vector2i.RIGHT else cell.x
			if not groups.has(key):
				groups[key] = []
			groups[key].append(cell)
		for key in groups:
			if groups[key].size() < 2:
				continue
			var first: Vector2i = groups[key][0]
			var last: Vector2i = groups[key][0]
			for cell: Vector2i in groups[key]:
				first = first.min(cell)
				last = last.max(cell)
			var line: Array[Vector2i] = []
			var cell := first
			while cell != last + direction:
				line.append(cell)
				cell += direction
			result.append(line)
	return result
