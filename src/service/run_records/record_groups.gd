extends RefCounted

var definitions: Array = []
var _ids: Dictionary = {}

# Replace the fixed identity in each scored group, keeping groups in settlement order.
func encode(groups: Array, board: Dictionary) -> void:
	for group in groups:
		var cards := []
		for cell in group.cells:
			cards.append(board[Vector2i(cell[0], cell[1])].id)
		var identity := [group.kind, group.direction, group.cells, cards]
		var key := JSON.stringify(identity)
		if not _ids.has(key):
			_ids[key] = definitions.size()
			definitions.append({"kind": group.kind, "direction": group.direction,
				"cells": group.cells, "cards": cards, "fingerprint": key.sha256_text()})
		group.group_id = _ids[key]
		group.erase("kind")
		group.erase("direction")
		group.erase("cells")
