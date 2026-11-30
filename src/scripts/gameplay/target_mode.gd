extends RefCounted

# 選牌模式：挖牌、交換與轉換牌共用同一份判定，可以作用的牌維持原樣並可點選，其餘的牌變暗。
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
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

func allows(game: RefCounted, card: RefCounted) -> bool:
	match kind:
		&"remove": return game.can_dig_card(card)
		&"swap": return game.can_swap_card(card)
		&"item": return game.can_apply_item(item_index, card)
	return false

# 手牌只在一般出牌，以及作用於手牌的轉換牌模式中可以點選。
func hand_selectable(game: RefCounted) -> bool:
	return kind == &"" or (kind == &"item" and Items.target(game.items[item_index]) == "hand")

func hint(game: RefCounted) -> String:
	match kind:
		&"remove": return UI.DIG_HINT % [Rules.DIG_COST, game.digs_left()]
		&"swap": return UI.SWAP_HINT % [game.next_swap_cost(), game.swaps_left()]
		&"item": return UI.ITEM_HINT % Items.definition(game.items[item_index]).name
	return ""
