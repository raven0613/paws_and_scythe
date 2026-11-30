extends RefCounted

# 選牌模式：挖牌、交換與轉換牌共用同一份判定，可以作用的牌維持原樣並可點選，其餘的牌變暗。
const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")

# &"remove" 挖牌、&"swap" 交換、&"item" 轉換牌，空字串為一般出牌。
var kind: StringName = &""
# 交換模式已選的第一格。
var swap_first: Variant = null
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
	swap_first = null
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

# target 為牌，作用於空格的轉換牌為格子座標；交換選好第一張後，可以點選能與它交換的牌，再點第一張取消。
func allows(game: RefCounted, target: Variant) -> bool:
	match kind:
		&"remove": return game.can_dig_card(target)
		&"swap":
			if swap_first == null:
				return game.can_swap_card(target)
			var first: RefCounted = game.board[swap_first]
			return target == first or game.can_swap_pair(first, target)
		&"item": return game.can_apply_item(item_index, target)
	return false

# 手牌只在一般出牌，以及作用於手牌的轉換牌模式中可以點選。
func hand_selectable(game: RefCounted) -> bool:
	return kind == &"" or (kind == &"item" and _item_target(game) in ["hand", "card"])

# 作用於空格的轉換牌以待放格選取目標。
func picks_cell(game: RefCounted) -> bool:
	return kind == &"item" and _item_target(game) == "cell"

func _item_target(game: RefCounted) -> String:
	return Items.target(game.items[item_index])

# 可以作用的牌在 Hover 顯示的提示；交換選好第一張後，依兩張牌顯示這次交換的費用。付不起交換時，一般的牌只能與紙箱免費交換。
func hint(game: RefCounted, card: RefCounted) -> String:
	match kind:
		&"remove":
			var text: String = UI.FREE_DIG_HINT if game.free_ready(card) else UI.DIG_HINT % [game.dig_cost(card), game.digs_left()]
			return text + (UI.DELETE_SUFFIX if game.dig_deletes() else "")
		&"swap":
			var first: RefCounted = card if swap_first == null else game.board[swap_first]
			if game.free_ready(card) or game.free_ready(first):
				return UI.FREE_SWAP_HINT
			if not game.can_pay_swap():
				return UI.BOX_SWAP_HINT
			return UI.SWAP_HINT % [game.swap_cost(first, card), game.swaps_left()]
		&"item": return UI.ITEM_HINT % Items.definition(game.items[item_index]).name
	return ""
