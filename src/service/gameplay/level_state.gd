extends RefCounted

# 一關之內的牌陣、手牌與操作：放牌、交換、挖牌、棄牌與撤銷，跨結算的牌型記憶，以及材質與印章在盤面上的效果：
# 紙箱的免費操作、鎖鏈的固定、撲滿的儲存和釋放、金礦的累積與兌現、磁鐵回到手牌、錨跨關留在場上、空降的落點、
# 黑洞的吸收，與結算後的年輪、電池和傳送帶。run_state.gd 繼承本檔，加上整局流程、貓牌、商店與道具。
signal transaction_started(kind: String, detail: Dictionary)
signal transaction_completed

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Deck = preload("res://src/service/gameplay/deck.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const BoardRules = preload("res://src/service/board/board_rules.gd")
const Aftermath = preload("res://src/service/card_marks/seal_aftermath.gd")
const Memory = preload("res://src/service/gameplay/group_memory.gd")
const NEIGHBORS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
enum Status { PLAYING, LEVEL_CLEARED, WON, LOST }

var deck = Deck.new()
var last_draw: Array[Dictionary] = []
var hand: Array = []
var board: Dictionary = {}
var played: Array = []
var history: Array[Dictionary] = []
var score := 0.0
# 整局持有的金錢，金礦去除時在關卡中入帳。
var money := Config.STARTING_MONEY
var turns_left := Config.SETTLEMENTS
var discards_left := Config.DISCARDS
# 本次結算付費的交換與挖牌次數；紙箱的免費操作記在被操作的紙箱上，free_counts 為免費操作的次數，兩者都不消耗額度。
var swaps_used := 0
var digs_used := 0
var free_used: Dictionary = {}
var free_counts := {"swap": 0, "dig": 0}
# 本關已確認的挖牌次數，以及本關放下的牌數，撤銷放牌時扣回。
var level_digs := 0
var level_places := 0
var memory = Memory.new()
# 本次結算待確認的累積計量：有效牌型組數沒有減少的挖牌 steady_digs 與挖牌讓結算過的牌型失效時的原始分數 razed_score；
# razed_cards 為本關參與過已獎勵牌型的牌。
var turn_gains := {"steady_digs": 0, "razed_score": 0.0}
var razed_cards: Dictionary = {}
# 本關每張撲滿儲存的分數，以及已去除、等待下一次結算入帳的釋放。
var savings: Dictionary = {}
var releases: Array[Dictionary] = []
# 本關每張金礦累積的金錢，以及本次結算待確認的去除已兌現的金錢，撤銷時退回。
var nuggets: Dictionary = {}
var mined: Dictionary = {}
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

func can_place(card: Card, cell: Vector2i) -> bool:
	var cells: Array[Vector2i] = []
	cells.assign(board.keys())
	return can_play() and hand.has(card) and has_room(card) and BoardRules.can_place(cells, cell, placement_rings(card), start_open())

# 本關還沒有放下牌時起始格開放，場上的錨牌旁同樣可以放；放下第一張後起始格收起，撤銷回到最前面時重新開放。
func start_open() -> bool:
	return level_places == 0

# 放下還有次數的黑洞時吸收四周的牌；被吸收的牌與挖牌一樣待確認，撤銷放牌時回到原格。
func place(card: Card, cell: Vector2i) -> bool:
	if not can_place(card, cell):
		return false
	var absorbed := _absorbable(card, cell)
	transaction_started.emit("place", {"card": card, "cell": cell, "absorbed": absorbed})
	history.append({"kind": "place", "cell": cell, "card": card, "index": hand.find(card), "absorbed": absorbed})
	hand.erase(card)
	board[cell] = card
	played.append(card)
	level_places += 1
	if not absorbed.is_empty():
		for entry in absorbed:
			card.bonus += entry.card.score()
			entry.paid = nuggets.get(entry.card, 0)
			_remove(entry.cell)
		card.charges -= 1
	transaction_completed.emit()
	return true

# 黑洞吸收的鄰牌依上、下、左、右排列，確認時全部永久刪除；全部刪除會讓整副牌少於下限時不吸收。
# 吸收時 paid 記下被吸收的金礦兌現的金錢。
func _absorbable(card: Card, cell: Vector2i) -> Array:
	var absorbed: Array = []
	if not card.seal_rule("absorbs", false) or card.charges == 0:
		return absorbed
	for direction in NEIGHBORS:
		if board.has(cell + direction):
			absorbed.append({"cell": cell + direction, "card": board[cell + direction]})
	return absorbed if absorbed.size() <= deletion_room() else []

func swaps_left() -> int:
	return Config.SWAP_COSTS.size() - swaps_used

func digs_left() -> int:
	return Config.DIGS - digs_used

# 場上還有本次免費次數的紙箱；挖掉或交換這張紙箱時免費。
func free_ready(card: Card) -> bool:
	return card.free_operation() and not free_used.has(card) and board.values().has(card)

func dig_cost(card: Card) -> int:
	return 0 if free_ready(card) else Config.DIG_COST

# 交換的兩張牌中有還有次數的紙箱時免費，兩張都是時兩張都用掉次數。
func swap_cost(a: Card, b: Card) -> int:
	return 0 if free_ready(a) or free_ready(b) else Config.SWAP_COSTS[mini(swaps_used, Config.SWAP_COSTS.size() - 1)]

# 付費操作需要額度與足夠的分數。
func can_pay_dig() -> bool:
	return digs_left() > 0 and score >= Config.DIG_COST

func can_pay_swap() -> bool:
	return swaps_left() > 0 and score >= Config.SWAP_COSTS[swaps_used]

# 選牌模式共用的判定：挖牌與交換作用於場上沒有上鎖的牌。
func can_dig_card(card: Card) -> bool:
	return status == Status.PLAYING and _movable().has(card) and (free_ready(card) or can_pay_dig())

func can_swap_pair(a: Card, b: Card) -> bool:
	return status == Status.PLAYING and a != b and _movable().has(a) and _movable().has(b) \
		and (free_ready(a) or free_ready(b) or can_pay_swap())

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
	var detail := {"kind": "swap", "a": a, "b": b, "cost": swap_cost(board[a], board[b]), "boxes": boxes, "bonus": moved_bonus()}
	transaction_started.emit("swap", detail)
	history.append(detail)
	board[a].bonus += detail.bonus
	board[b].bonus += detail.bonus
	_swap(a, b)
	score -= detail.cost
	_spend("swap", boxes)
	transaction_completed.emit()
	return true

func _swap(a: Vector2i, b: Vector2i) -> void:
	var card: Card = board[a]
	board[a] = board[b]
	board[b] = card

# delete 為確認時永久刪除挖掉的牌，由 run_state 依貓牌規則決定；磁鐵牌在挖掉當下回到手牌，returned 為真。
# steady 與 razed 為這次挖牌的累積計量，由 run_state 比較挖牌前後的牌型決定。
func dig(cell: Vector2i) -> bool:
	if not board.has(cell) or not can_dig_card(board[cell]):
		return false
	var card: Card = board[cell]
	var boxes: Array = [card] if free_ready(card) else []
	var detail := {"kind": "dig", "cell": cell, "card": card, "cost": dig_cost(card), "boxes": boxes,
		"delete": dig_deletes(), "bonus": moved_bonus(), "steady": false, "razed": []}
	detail.merge(_dig_outcome(cell), true)
	detail.returned = not detail.delete and _can_return(card)
	transaction_started.emit("dig", detail)
	history.append(detail)
	card.bonus += detail.bonus
	_remove(cell)
	if detail.returned:
		hand.append(card)
	score -= detail.cost
	_spend("dig", boxes)
	_gain(detail, 1)
	transaction_completed.emit()
	return true

func dig_deletes() -> bool:
	return false

# 歷練貓讓被挖牌或交換的牌增加的永久加分。
func moved_bonus() -> int:
	return 0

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

# 本次結算成功的交換與挖牌，包含紙箱的免費操作；同時交換兩張紙箱算一次交換。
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
			hand.insert(mini(action.index, hand.size()), action.card)
			played.erase(action.card)
			level_places -= 1
			if not action.absorbed.is_empty():
				for entry in action.absorbed:
					action.card.bonus -= entry.card.score()
					_restore(entry.cell, entry.card)
				action.card.charges += 1
		"swap":
			_swap(action.a, action.b)
			board[action.a].bonus -= action.bonus
			board[action.b].bonus -= action.bonus
			score += action.cost
			_refund(action)
		"dig":
			if action.returned:
				hand.erase(action.card)
			action.card.bonus -= action.bonus
			_restore(action.cell, action.card)
			score += action.cost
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

# 確認目前可撤銷的操作並清空撤銷紀錄：挖掉的牌進入可洗回的棄牌堆，淘汰貓挖掉的牌與被黑洞吸收的牌永久刪除；
# 本次的出牌、操作額度與累積計量維持原狀，金礦已兌現的金錢確定入帳。
func _confirm_history() -> void:
	for action in history:
		match action.kind:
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
	mined.clear()

# 去除：牌在關卡中離開場上，挖牌、炸藥包、回收桶、黑洞與電池燒毀都經過這裡；關卡結束清空盤面不算去除。
# 撲滿去除時釋放儲存的分數，等待下一次結算入帳；金礦去除時立即獲得累積的金錢。
func _remove(cell: Vector2i) -> Card:
	var card: Card = board[cell]
	board.erase(cell)
	if savings.get(card, 0.0) > 0.0:
		releases.append({"card": card, "seal": card.seal, "amount": savings[card]})
	savings.erase(card)
	if nuggets.has(card):
		money += nuggets[card]
		mined[card] = nuggets[card]
		nuggets.erase(card)
	return card

# 撤銷時牌回到原格，釋放的分數收回撲滿，兌現的金錢退回金礦。
func _restore(cell: Vector2i, card: Card) -> void:
	board[cell] = card
	if mined.has(card):
		money -= mined[card]
		nuggets[card] = mined[card]
		mined.erase(card)
	for release in releases:
		if release.card == card:
			savings[card] = release.amount
			releases.erase(release)
			return

# 每次結算後，場上的撲滿依印章的比例儲存本次得分。
func _save(earned: float) -> void:
	for card in board.values():
		var rate: float = card.seal_rule("saving", 0.0)
		if rate > 0.0:
			savings[card] = savings.get(card, 0.0) + earned * rate

# 結算後的材質與印章效果：年輪成長、金礦累積、電池倒數，歸零時永久刪除本牌，牌庫達下限時只燒掉印章；最後傳送帶移動牌。
# 套用後 burned 與 sealed 改為列出牌，payouts 為燒毀的金礦兌現的金錢。
func _apply_aftermath(result: Dictionary) -> void:
	aftermath = Aftermath.plan(board, result, deletion_room(), nuggets)
	for entry in aftermath.growth:
		entry.card.bonus += entry.amount
	for entry in aftermath.mining:
		nuggets[entry.card] = nuggets.get(entry.card, 0) + entry.amount
	for card in aftermath.countdown:
		card.charges -= 1
	aftermath.sealed = aftermath.sealed.map(func(cell: Vector2i): return board[cell])
	for card in aftermath.sealed:
		card.set_seal("")
	aftermath.payouts = {}
	for cell in aftermath.burned:
		if nuggets.has(board[cell]):
			aftermath.payouts[board[cell]] = nuggets[board[cell]]
	aftermath.burned = aftermath.burned.map(func(cell: Vector2i): return _remove(cell))
	for card in aftermath.burned:
		deck.delete(card)
	for move in aftermath.moves:
		board.erase(move.from)
	for move in aftermath.moves:
		board[move.to] = move.card

# 每關開始時清空盤面與本關的分數、額度、撲滿、金礦、牌型記憶與操作紀錄；錨牌留在原座標。
func _reset_level() -> void:
	var anchored := {}
	for cell in board:
		if board[cell].seal_rule("anchored", false):
			anchored[cell] = board[cell]
	board = anchored
	savings.clear()
	releases.clear()
	nuggets.clear()
	memory.clear()
	razed_cards.clear()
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
	mined.clear()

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
