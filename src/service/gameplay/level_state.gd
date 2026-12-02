extends RefCounted

# 一關之內的牌陣、手牌與操作：放牌、描圖、交換、挖牌、棄牌與撤銷，跨結算的牌型記憶，以及材質與印章在盤面上的效果：
# 紙箱不消耗次數的操作、鎖鏈的固定、幽靈被壓住與浮上、撲滿與金礦的帳、磁鐵回到手牌、錨跨關留在場上、空降的落點、
# 黑洞的吸收，與結算後的年輪、金礦、電池和傳送帶。run_state.gd 繼承本檔，加上整局流程、貓牌、商店與道具。
signal transaction_started(kind: String, detail: Dictionary)
signal transaction_completed

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Deck = preload("res://src/service/gameplay/deck.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const BoardRules = preload("res://src/service/board/board_rules.gd")
const Aftermath = preload("res://src/service/card_marks/seal_aftermath.gd")
const Memory = preload("res://src/service/gameplay/group_memory.gd")
const Ledger = preload("res://src/service/card_marks/mark_ledger.gd")
const NEIGHBORS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
enum Status { PLAYING, LEVEL_CLEARED, WON, LOST }

var deck = Deck.new()
var last_draw: Array[Dictionary] = []
var hand: Array = []
var board: Dictionary = {}
# 被疊放壓住的幽靈依格子記錄；被壓住的牌不在場上，上方的牌離開時浮上來。
var buried: Dictionary = {}
# 本關開局預放半成品的格子，預放牌是一般的場上牌，不算本次出牌。
var presets: Array[Vector2i] = []
var played: Array = []
var history: Array[Dictionary] = []
var score := 0.0
# 整局持有的金錢，金礦去除時在關卡中入帳。
var money := Config.STARTING_MONEY
var turns_left := Config.SETTLEMENTS
var discards_left := Config.DISCARDS
# 本次結算消耗額度的交換與挖牌次數；紙箱不消耗次數的操作記在被操作的紙箱上，free_counts 為這類操作的次數。
var swaps_used := 0
var digs_used := 0
var free_used: Dictionary = {}
var free_counts := {"swap": 0, "dig": 0}
# 本關已確認的挖牌次數，以及本關放下的牌數，撤銷放牌時扣回。
var level_digs := 0
var level_places := 0
var memory = Memory.new()
# 本次結算的挖牌計量：挖掉結算過的得分牌型中的牌、挖完後有效牌型組數沒有減少的次數 steady_digs，
# 以及挖牌讓結算過的牌型失效時的原始分數 razed_score，結算時確認為整局累積；razed_cards 為本關參與過已獎勵牌型的牌。
var turn_gains := {"steady_digs": 0, "razed_score": 0.0}
var razed_cards: Dictionary = {}
# 本關確認過的交換動到的牌。
var swapped: Dictionary = {}
# 撲滿與金礦記在牌上、去除時兌現的帳，格式見 mark_ledger.gd。
var ledger = Ledger.new()
# 最近一次結算後的印章效果，格式見 seal_aftermath.gd，另有 sealed 為牌庫達下限時只燒掉印章的電池。
var aftermath: Dictionary = {}
var hand_limit := Config.HAND_LIMIT
var status := Status.PLAYING
var loss_reason := ""

func board_limit() -> int:
	return Config.BOARD_LIMIT

func can_settle() -> bool:
	return status == Status.PLAYING and not played.is_empty()

# 本次仍有出牌額度時可以出牌；放下的牌需要容量，紙箱不計入場上容量。
func can_play() -> bool:
	return status == Status.PLAYING and played.size() < Config.MAX_PLAYS

func has_room(card: Card) -> bool:
	return card.uncounted() or board_count() < board_limit()

func board_count() -> int:
	return board.values().filter(func(card: Card): return not card.uncounted()).size()

func is_board_full() -> bool:
	return board_count() >= board_limit()

# 空降牌可以放在場上的牌外圍幾圈以內的空格；0 為一般的牌，只能放在上下左右相鄰的空格。
func placement_rings(card: Card) -> int:
	return card.seal_rule("rings", 0)

# 空格依放牌距離判定並需要容量；疊放在幽靈上時，上方的牌取代幽靈的位置，容量維持原狀。
func can_place(card: Card, cell: Vector2i) -> bool:
	if not can_play() or not hand.has(card):
		return false
	if board.has(cell):
		return coverable(cell)
	var cells: Array[Vector2i] = []
	cells.assign(board.keys())
	return has_room(card) and BoardRules.can_place(cells, cell, placement_rings(card), start_open())

# 手上的牌有地方可以放：場上還有容量，或有可以疊放的幽靈。
func has_spot(card: Card) -> bool:
	return has_room(card) or board.keys().any(coverable)

# 場上的幽靈還沒有被壓住時，可以直接疊放其他的牌；一格最多兩張牌。
func coverable(cell: Vector2i) -> bool:
	return board.has(cell) and board[cell].material_rule("coverable", false) and not buried.has(cell)

# 本關沒有預放牌、也還沒有放下牌時起始格開放，場上的錨牌旁同樣可以放；放下第一張後起始格收起，撤銷回到最前面時重新開放。
# 有預放牌時從預放牌與錨牌旁開始放。
func start_open() -> bool:
	return level_places == 0 and presets.is_empty()

# 放下還有次數的黑洞時吸收四周的牌，gain 為吸收的分數合計；被吸收的牌與挖牌一樣待確認，撤銷放牌時回到原格。
# 疊放在幽靈上時 covered 為被壓住的幽靈，撤銷時浮上來。
func place(card: Card, cell: Vector2i) -> bool:
	if not can_place(card, cell):
		return false
	var absorbed := _absorbable(card, cell)
	var gain: int = absorbed.reduce(func(total: int, entry: Dictionary): return total + entry.card.score(), 0)
	var detail := {"kind": "place", "cell": cell, "card": card, "index": hand.find(card), "absorbed": absorbed, "gain": gain, "covered": board.get(cell)}
	transaction_started.emit("place", detail)
	history.append(detail)
	hand.erase(card)
	if detail.covered != null:
		buried[cell] = detail.covered
	board[cell] = card
	played.append(card)
	level_places += 1
	if not absorbed.is_empty():
		card.bonus += gain
		for entry in absorbed:
			entry.paid = ledger.nuggets.get(entry.card, 0)
			_remove(entry.cell)
		card.charges[card.seal_with("absorbs")] -= 1
	transaction_completed.emit()
	return true

# 描圖紙打到場上的一張牌上，複製點數與花色後回到手上。描圖只改變描圖紙的牌面：場上、出牌張數與結算資格維持原狀，
# 出牌額度用完時同樣可以描圖；撤銷時恢復原本的點數與花色。
func can_trace(card: Card, cell: Vector2i) -> bool:
	return status == Status.PLAYING and hand.has(card) and card.material_rule("traces", false) and board.has(cell)

# 描圖紙可以描圖的場上牌所在格，拖曳描圖紙時作為落點。
func trace_cells(card: Card) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in board:
		if can_trace(card, cell):
			cells.append(cell)
	return cells

func trace(card: Card, cell: Vector2i) -> bool:
	if not can_trace(card, cell):
		return false
	var detail := {"kind": "trace", "cell": cell, "card": card, "rank": card.rank, "suit": card.suit}
	transaction_started.emit("trace", detail)
	history.append(detail)
	card.rank = board[cell].rank
	card.suit = board[cell].suit
	transaction_completed.emit()
	return true

# 黑洞吸收的鄰牌依上、下、左、右排列，確認時全部永久刪除；全部刪除會讓整副牌少於下限時不吸收。
# 吸收時 paid 記下被吸收的金礦兌現的金錢。
func _absorbable(card: Card, cell: Vector2i) -> Array:
	var absorbed: Array = []
	var hole := card.seal_with("absorbs")
	if hole.is_empty() or card.charges[hole] == 0:
		return absorbed
	for direction in NEIGHBORS:
		if board.has(cell + direction):
			absorbed.append({"cell": cell + direction, "card": board[cell + direction]})
	return absorbed if absorbed.size() <= deletion_room() else []

func swaps_left() -> int:
	return Config.SWAPS - swaps_used

func digs_left() -> int:
	return Config.DIGS - digs_used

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

# delete 為確認時永久刪除挖掉的牌，由 run_state 依貓牌規則決定；磁鐵牌在挖掉當下回到手牌，returned 為真。
# steady 與 razed 為這次挖牌的計量，見 turn_gains，由 run_state 比較挖牌前後的牌型決定。
func dig(cell: Vector2i) -> bool:
	if not board.has(cell) or not can_dig_card(board[cell]):
		return false
	var card: Card = board[cell]
	var boxes: Array = [card] if free_ready(card) else []
	var detail := {"kind": "dig", "cell": cell, "card": card, "boxes": boxes,
		"delete": dig_deletes(), "steady": false, "razed": []}
	detail.merge(_dig_outcome(cell), true)
	detail.returned = not detail.delete and _can_return(card)
	transaction_started.emit("dig", detail)
	history.append(detail)
	_remove(cell)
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

# 磁鐵牌回到手牌，手牌達上限時進入棄牌堆。
func _can_return(card: Card) -> bool:
	return card.seal_rule("returns", false) and hand.size() < Config.MAX_HAND_LIMIT

# 立即確認的去除，例如炸藥包：磁鐵牌回到手牌，其餘進入棄牌堆。
func _discard_removed(card: Card) -> void:
	if _can_return(card):
		hand.append(card)
	else:
		deck.discard_pile.append(card)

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

# 待確認、確認時會永久刪除的牌數；新的永久刪除不超過牌庫下限。
func pending_deletions() -> int:
	var count := 0
	for action in history:
		count += 1 if action.get("delete", false) else 0
		count += action.get("absorbed", []).size()
	return count

func deletion_room() -> int:
	return maxi(0, deck.cards.size() - Config.DECK_FLOOR - pending_deletions())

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

func undo() -> bool:
	if status != Status.PLAYING or history.is_empty():
		return false
	transaction_started.emit("undo", {"action": history.back()})
	var action: Dictionary = history.pop_back()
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
	return true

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

# 去除：牌在關卡中離開場上，挖牌、炸藥包、回收桶、黑洞與電池燒毀都經過這裡；關卡結束清空盤面不算去除。
# 撲滿去除時釋放儲存的分數，等待下一次結算入帳；金礦去除時立即獲得累積的金錢；底下壓著的幽靈浮上來。
func _remove(cell: Vector2i) -> Card:
	var card: Card = board[cell]
	board.erase(cell)
	_surface(cell)
	money += ledger.cash_out(card)
	return card

# 撤銷時牌回到原格，浮上來的幽靈重新被壓住，釋放的分數收回撲滿，兌現的金錢退回金礦。
func _restore(cell: Vector2i, card: Card) -> void:
	if board.has(cell):
		buried[cell] = board[cell]
	board[cell] = card
	money -= ledger.restore(card)

# 上方沒有牌的格子，底下壓著的幽靈浮上來。
func _surface(cell: Vector2i) -> void:
	if buried.has(cell) and not board.has(cell):
		board[cell] = buried[cell]
		buried.erase(cell)

# 結算後的材質與印章效果：年輪成長、金礦累積、電池倒數，歸零時永久刪除本牌，牌庫達下限時只燒掉印章；最後傳送帶移動牌。
# 套用後 burned 與 sealed 改為列出牌，payouts 為燒毀的金礦兌現的金錢。
func _apply_aftermath(result: Dictionary) -> void:
	aftermath = Aftermath.plan(board, result, deletion_room(), ledger.nuggets)
	for entry in aftermath.growth:
		entry.card.bonus += entry.amount
	ledger.mine(aftermath.mining)
	for card in aftermath.countdown:
		card.charges[card.seal_with("burns")] -= 1
	aftermath.sealed = aftermath.sealed.map(func(cell: Vector2i): return board[cell])
	for card in aftermath.sealed:
		card.unseal(card.seal_with("burns"))
	aftermath.payouts = {}
	for cell in aftermath.burned:
		if ledger.nuggets.has(board[cell]):
			aftermath.payouts[board[cell]] = ledger.nuggets[board[cell]]
	aftermath.burned = aftermath.burned.map(func(cell: Vector2i): return _remove(cell))
	for card in aftermath.burned:
		deck.delete(card)
	for move in aftermath.moves:
		board.erase(move.from)
	for move in aftermath.moves:
		board[move.to] = move.card
	for cell in buried.keys():
		_surface(cell)

# 蓋有錨的牌所在格，這些牌在關卡結束時留在原座標。
func anchored_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in board:
		if board[cell].seal_rule("anchored", false):
			cells.append(cell)
	return cells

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
	turns_left = Config.SETTLEMENTS
	discards_left = Config.DISCARDS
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

func _lose(reason: String) -> void:
	status = Status.LOST
	loss_reason = reason

func _draw(count: int) -> Array:
	var cards: Array = []
	for i in count:
		var drawn: Array = deck.draw(1)
		if drawn.is_empty():
			break
		cards.append(drawn[0])
		last_draw.append({"card": drawn[0], "remaining": deck.draw_pile.size()})
	return cards
