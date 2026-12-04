extends RefCounted

# 選牌模式：挖牌、交換與轉換牌共用同一份判定，可以作用的牌維持原樣並可點選，其餘的牌變暗。
# 交換與貓跳台選好的第一張是場上的選取，由呼叫端以 first 傳入。
const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")

# &"remove" 挖牌、&"swap" 交換、&"item" 轉換牌，空字串為一般出牌。
var kind: StringName = &""
# 轉換牌模式中按下使用的道具位置。
var item_index := -1

func enter(next: StringName) -> void:
	clear()
	kind = next

func use_item(index: int) -> void:
	enter(&"item")
	item_index = index

func clear() -> void:
	kind = &""
	item_index = -1

func is_active() -> bool:
	return kind != &""

# 額度、分數或牌庫不再允許時，模式失效。
func is_valid(game: RefCounted) -> bool:
	match kind:
		&"remove": return game.can_dig()
		&"swap": return game.can_swap()
		&"item": return game.can_target_item(item_index)
	return true

# target 為牌，炸藥包與貓跳台的落點為格子座標。交換選好第一張 first 後，可以點選能與它交換的牌；
# 貓跳台選好要移動的牌 first 後，可以點選它的落點；兩者再點第一張都會取消。
func allows(game: RefCounted, target: Variant, first: RefCounted = null) -> bool:
	match kind:
		&"remove": return game.can_dig_card(target)
		&"swap":
			if first == null:
				return game.can_swap_card(target)
			return target == first or game.can_swap_pair(first, target)
		&"item":
			if first == null:
				return game.can_apply_item(item_index, target)
			if target is Vector2i:
				return game.jump_cells(item_index, first).has(target)
			return target == first
	return false

# 手牌只在一般出牌，以及作用於手牌的轉換牌模式中可以點選。
func hand_selectable(game: RefCounted) -> bool:
	return kind == &"" or (kind == &"item" and _item_target(game) in ["hand", "card"])

# 貓跳台先點選要移動的場上牌，再點選落點。
func moves(game: RefCounted) -> bool:
	return kind == &"item" and _item_target(game) == "move"

# 炸藥包，以及選好要移動的牌之後的貓跳台，以待放格選取目標。
func picks_cell(game: RefCounted, first: RefCounted = null) -> bool:
	return kind == &"item" and (_item_target(game) == "cell" or (_item_target(game) == "move" and first != null))

func _item_target(game: RefCounted) -> String:
	return Items.target(game.items[item_index])

# 貓跳台落點的範圍，以場上的牌外圍幾圈計算。
func jump_rings(game: RefCounted) -> int:
	return Items.definition(game.items[item_index]).rings

# 可以作用的牌在 Hover 顯示的提示：挖牌與交換顯示剩餘次數；動到還有次數的紙箱，或交換額度用完、只能與紙箱交換時，
# 顯示紙箱不消耗次數。交換選好第一張後，依兩張牌決定提示。
func hint(game: RefCounted, card: RefCounted, first: RefCounted = null) -> String:
	match kind:
		&"remove":
			var text: String = UI.BOX_HINT if game.free_ready(card) else UI.DIG_HINT % game.digs_left()
			return text + (UI.DELETE_SUFFIX if game.dig_deletes() else "")
		&"swap":
			var partner: RefCounted = card if first == null else first
			if game.free_ready(card) or game.free_ready(partner) or game.swaps_left() == 0:
				return UI.BOX_HINT
			return UI.SWAP_HINT % game.swaps_left()
		&"item": return UI.ITEM_HINT % Items.definition(game.items[item_index]).name
	return ""
