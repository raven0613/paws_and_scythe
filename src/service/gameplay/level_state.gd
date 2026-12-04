extends "res://src/service/gameplay/board_state.gd"

# 一關之內的操作與結算前的狀態：交換、挖牌、棄牌、撤銷與確認，交換與挖牌的額度與紙箱不消耗次數的操作、鎖鏈的固定、
# 跨結算的牌型記憶與每關重置。盤面、放牌與去除見 board_state.gd；run_state.gd 經 item_state.gd 繼承本檔，加上整局流程、結算、貓牌、商店與道具。
const Memory = preload("res://src/service/gameplay/group_memory.gd")

var score := 0.0
var turns_left := Config.SETTLEMENTS
var discards_left := Config.DISCARDS
# 本次結算消耗額度的交換與挖牌次數；紙箱不消耗次數的操作記在被操作的紙箱上，free_counts 為這類操作的次數。
var swaps_used := 0
var digs_used := 0
var free_used: Dictionary = {}
var free_counts := {"swap": 0, "dig": 0}
# 本關已確認的挖牌次數。
var level_digs := 0
var memory = Memory.new()
# 本次結算的挖牌計量：挖掉結算過的得分牌型中的牌、挖完後有效牌型組數沒有減少的次數 steady_digs，
# 以及挖牌讓結算過的牌型失效時的原始分數 razed_score，結算時確認為整局累積；razed_cards 為本關參與過已獎勵牌型的牌。
var turn_gains := {"steady_digs": 0, "razed_score": 0.0}
var razed_cards: Dictionary = {}
# 本關確認過的交換動到的牌。
var swapped: Dictionary = {}
# 最近一次結算後的材質與印章效果，由 run_state.gd 在結算時套用。
var aftermath: Dictionary = {}

# 每關的結算次數，run_state 依貓牌規則調整。
func settlement_limit() -> int:
	return Config.SETTLEMENTS

func can_settle() -> bool:
	return status == Status.PLAYING and not played.is_empty()

# 每次結算的交換與挖牌額度、每關的棄牌次數，run_state 依貓牌規則調整。
func swap_limit() -> int:
	return Config.SWAPS

func dig_limit() -> int:
	return Config.DIGS

func discard_limit() -> int:
	return Config.DISCARDS

func swaps_left() -> int:
	return maxi(0, swap_limit() - swaps_used)

func digs_left() -> int:
	return maxi(0, dig_limit() - digs_used)

# 場上的紙箱在本次結算還沒用過次數；挖掉或交換這張紙箱時不消耗額度。
func free_ready(card: Card) -> bool:
	return card.free_operation() and not free_used.has(card) and board.values().has(card)

# 選牌模式共用的判定：挖牌與交換作用於場上沒有上鎖的牌，需要剩餘額度或還有次數的紙箱。
func can_dig_card(card: Card) -> bool:
	return status == Status.PLAYING and _movable().has(card) and (free_ready(card) or digs_left() > 0)

func can_swap_pair(a: Card, b: Card) -> bool:
	return status == Status.PLAYING and a != b and _movable().has(a) and _movable().has(b) \
		and (free_ready(a) or free_ready(b) or swaps_left() > 0)

func can_swap_card(card: Card) -> bool:
	return _movable().any(func(other: Card): return can_swap_pair(card, other))

func can_dig() -> bool:
	return _movable().any(can_dig_card)

func can_swap() -> bool:
	return _movable().any(can_swap_card)

func _movable() -> Array:
	return board.values().filter(func(card: Card): return not card.locked())

func swap(a: Vector2i, b: Vector2i) -> bool:
	if not board.has(a) or not board.has(b) or not can_swap_pair(board[a], board[b]):
		return false
	var boxes: Array = [board[a], board[b]].filter(free_ready)
	var detail := {"kind": "swap", "a": a, "b": b, "cards": [board[a], board[b]], "boxes": boxes}
	transaction_started.emit("swap", detail)
	history.append(detail)
	_swap(a, b)
	_spend("swap", boxes)
	transaction_completed.emit()
	return true

func _swap(a: Vector2i, b: Vector2i) -> void:
	var card: Card = board[a]
	board[a] = board[b]
	board[b] = card

func dig(cell: Vector2i) -> bool:
	return dig_cells([cell])

# 一次挖掉 cells 的牌：每格都有可以挖的牌且互不重複，需要消耗額度的張數不超過剩餘挖牌次數，紙箱各自不消耗次數。
func can_dig_cells(cells: Array) -> bool:
	var cards: Array = cells.map(func(cell: Vector2i): return board.get(cell))
	if cards.is_empty() or cards.has(null) or not cards.all(func(card: Card): return cards.count(card) == 1 and can_dig_card(card)):
		return false
	return cards.filter(func(card: Card): return not free_ready(card)).size() <= digs_left()

# 依 cells 的順序逐張挖除，每張各算一次挖牌與各自的計量；第二張起標記 chained，撤銷時整批一起還原。
# delete 為確認時永久刪除挖掉的牌，由 run_state 依貓牌規則決定；磁鐵牌在挖掉當下回到手牌，returned 為真；paid 為去除時兌現的金錢。
# steady 與 razed 為這次挖牌的計量，見 turn_gains，由 run_state 比較挖牌前後的牌型決定；bags 為挖寶貓這次得到的錢袋。
func dig_cells(cells: Array) -> bool:
	if not can_dig_cells(cells):
		return false
	for index in cells.size():
		var cell: Vector2i = cells[index]
		var card: Card = board[cell]
		var boxes: Array = [card] if free_ready(card) else []
		var detail := {"kind": "dig", "cell": cell, "card": card, "boxes": boxes,
			"delete": dig_deletes(), "steady": false, "razed": [], "chained": index > 0}
		detail.merge(_dig_outcome(cell), true)
		detail.returned = not detail.delete and _can_return(card)
		transaction_started.emit("dig", detail)
		history.append(detail)
		var held := money
		_remove(cell)
		detail.paid = money - held
		if detail.returned:
			hand.append(card)
		_spend("dig", boxes)
		_gain(detail, 1)
		transaction_completed.emit()
	return true

func dig_deletes() -> bool:
	return false

func _dig_outcome(_cell: Vector2i) -> Dictionary:
	return {}

func _gain(action: Dictionary, sign: int) -> void:
	turn_gains.steady_digs += sign if action.steady else 0
	for entry in action.razed:
		turn_gains.razed_score += sign * entry.amount
		for card in entry.cards:
			if sign > 0:
				razed_cards[card] = true
			else:
				razed_cards.erase(card)

func _spend(kind: String, boxes: Array) -> void:
	for box in boxes:
		free_used[box] = true
	if not boxes.is_empty():
		free_counts[kind] += 1
	elif kind == "swap":
		swaps_used += 1
	else:
		digs_used += 1

func _refund(action: Dictionary) -> void:
	for box in action.boxes:
		free_used.erase(box)
	if not action.boxes.is_empty():
		free_counts[action.kind] -= 1
	elif action.kind == "swap":
		swaps_used -= 1
	else:
		digs_used -= 1

# 本次結算成功的交換與挖牌，包含紙箱不消耗次數的操作；同時交換兩張紙箱算一次交換。
func operation_count(kind: String) -> int:
	return (swaps_used if kind == "swap" else digs_used) + free_counts[kind]

func can_discard(cards: Array) -> bool:
	if status != Status.PLAYING or discards_left == 0 or cards.is_empty() or cards.size() > Config.MAX_DISCARD:
		return false
	var seen := {}
	for card in cards:
		if not hand.has(card) or seen.has(card):
			return false
		seen[card] = true
	return true

func discard(cards: Array) -> bool:
	if not can_discard(cards):
		return false
	transaction_started.emit("discard", {"cards": cards})
	deck.discard_pile.append_array(cards)
	last_draw.clear()
	var replacements: Array = _draw(cards.size())
	# 替換原槽位，保留已出牌撤銷時的插入位置與其他手牌順序。
	for i in range(hand.size() - 1, -1, -1):
		if cards.has(hand[i]):
			if replacements.is_empty():
				hand.remove_at(i)
			else:
				hand[i] = replacements.pop_back()
	discards_left -= 1
	transaction_completed.emit()
	return true

# 撤銷最近一次操作：一次放牌、描圖、交換，或同一次挖掉的整批牌，每筆紀錄各自還原。
func undo() -> bool:
	if status != Status.PLAYING or history.is_empty():
		return false
	for action in last_operation():
		_revert(action)
	return true

# 下一次撤銷會還原的紀錄，由新到舊排列；同一次挖掉的多張牌一起列出。
func last_operation() -> Array:
	var actions: Array = []
	for index in range(history.size() - 1, -1, -1):
		actions.append(history[index])
		if not history[index].get("chained", false):
			break
	return actions

func _revert(action: Dictionary) -> void:
	transaction_started.emit("undo", {"action": action})
	history.pop_back()
	match action.kind:
		"place":
			board.erase(action.cell)
			if action.covered != null:
				board[action.cell] = action.covered
				buried.erase(action.cell)
			hand.insert(mini(action.index, hand.size()), action.card)
			played.erase(action.card)
			level_places -= 1
			if not action.absorbed.is_empty():
				action.card.bonus -= action.gain
				for entry in action.absorbed:
					_restore(entry.cell, entry.card)
				action.card.charges[action.card.seal_with("absorbs")] += 1
		"trace":
			action.card.rank = action.rank
			action.card.suit = action.suit
		"swap":
			_swap(action.a, action.b)
			_refund(action)
		"dig":
			if action.returned:
				hand.erase(action.card)
			_restore(action.cell, action.card)
			_refund(action)
			_gain(action, -1)
	transaction_completed.emit()

# 待確認、暫時離開場上的牌：挖掉的牌與被黑洞吸收的牌；回到手牌的磁鐵牌在手牌中。
func reserved_cards() -> Array:
	var cards: Array = []
	for action in history:
		if action.kind == "dig" and not action.returned:
			cards.append(action.card)
		for entry in action.get("absorbed", []):
			cards.append(entry.card)
	return cards

# 確認目前可撤銷的操作並清空撤銷紀錄：交換動到的牌記入本關交換過的牌，挖掉的牌進入可洗回的棄牌堆，
# 淘汰貓挖掉的牌與被黑洞吸收的牌永久刪除；本次的出牌、操作額度與累積計量維持原狀，金礦已兌現的金錢確定入帳。
func _confirm_history() -> void:
	for action in history:
		match action.kind:
			"swap":
				for card in action.cards:
					swapped[card] = true
			"dig":
				level_digs += 1
				if action.delete:
					deck.delete(action.card)
				elif not action.returned:
					deck.discard_pile.append(action.card)
			"place":
				for entry in action.absorbed:
					deck.delete(entry.card)
	history.clear()
	ledger.mined.clear()

# 每關開始時清空盤面與本關的分數、額度、撲滿、金礦、牌型記憶、預放紀錄、交換過的牌與操作紀錄；錨牌留在原座標。
func _reset_level() -> void:
	var anchored := {}
	for cell in anchored_cells():
		anchored[cell] = board[cell]
	board = anchored
	buried.clear()
	presets.clear()
	ledger.clear()
	memory.clear()
	razed_cards.clear()
	swapped.clear()
	aftermath = {}
	level_digs = 0
	level_places = 0
	score = 0
	turns_left = settlement_limit()
	discards_left = discard_limit()
	status = Status.PLAYING
	loss_reason = ""
	_clear_turn()

func _clear_turn() -> void:
	played.clear()
	history.clear()
	swaps_used = 0
	digs_used = 0
	free_used.clear()
	free_counts = {"swap": 0, "dig": 0}
	turn_gains = {"steady_digs": 0, "razed_score": 0.0}
	ledger.mined.clear()
