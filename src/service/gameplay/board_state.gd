extends RefCounted

# 一關之內的盤面與手牌：容量與放牌、描圖、黑洞的吸收、去除與撤銷時的還原、幽靈被壓住與浮上、撲滿與金礦的帳、
# 磁鐵回到手牌、錨跨關留在場上、空降的落點與抽牌。level_state.gd 繼承本檔，加上交換、挖牌、棄牌、撤銷與每關重置。
signal transaction_started(kind: String, detail: Dictionary)
signal transaction_completed

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Deck = preload("res://src/service/gameplay/deck.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const BoardRules = preload("res://src/service/board/board_rules.gd")
const Ledger = preload("res://src/service/card_marks/mark_ledger.gd")
const NEIGHBORS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
enum Status { PLAYING, LEVEL_CLEARED, WON, LOST }

var deck = Deck.new()
var last_draw: Array[Dictionary] = []
var hand: Array = []
var board: Dictionary = {}
# 被疊放壓住的幽靈依格子記錄；被壓住的牌不在場上，上方的牌離開時浮上來。
var buried: Dictionary = {}
# 本關開局預放的牌，預放牌是一般的場上牌，不算本次出牌。
var presets: Array = []
var played: Array = []
# 可撤銷的操作紀錄，由 level_state.gd 撤銷與確認。
var history: Array[Dictionary] = []
# 整局持有的金錢，金礦去除時在關卡中入帳。
var money := Config.STARTING_MONEY
# 本關放下的牌數，撤銷放牌時扣回。
var level_places := 0
# 撲滿與金礦記在牌上、去除時兌現的帳，格式見 mark_ledger.gd。
var ledger = Ledger.new()
var hand_limit := Config.HAND_LIMIT
var status := Status.PLAYING
var loss_reason := ""

# 金礦兌現的倍率、放牌是否不受容量上限，以及單張孤島是否不計入容量，由貓牌規則調整。
func mine_rate() -> int:
	return 1

func ignores_capacity() -> bool:
	return false

func lone_uncounted() -> bool:
	return false

func board_limit() -> int:
	return Config.BOARD_LIMIT

# 本次仍有出牌額度時可以出牌；放下的牌需要容量，紙箱不計入場上容量。
func can_play() -> bool:
	return status == Status.PLAYING and played.size() < Config.MAX_PLAYS

# 計入容量的牌：紙箱不計；單張孤島不計入容量時，上下左右都沒有牌的牌也不計。
func count_cards(layout: Dictionary) -> int:
	var lone := lone_uncounted()
	return layout.keys().filter(func(cell: Vector2i): return not layout[cell].uncounted() and not (lone and _alone(layout, cell))).size()

static func _alone(layout: Dictionary, cell: Vector2i) -> bool:
	return NEIGHBORS.all(func(direction: Vector2i): return not layout.has(cell + direction))

func board_count() -> int:
	return count_cards(board)

func is_board_full() -> bool:
	return not ignores_capacity() and board_count() >= board_limit()

# card 放在或疊在 cell 之後，計入容量的牌數不超過上限；不受容量上限時都放得下。
func fits(card: Card, cell: Vector2i) -> bool:
	if ignores_capacity():
		return true
	var layout := board.duplicate()
	layout[cell] = card
	return count_cards(layout) <= board_limit()

# 空降牌可以放在場上的牌外圍幾圈以內的空格；0 為一般的牌，只能放在上下左右相鄰的空格。
func placement_rings(card: Card) -> int:
	return card.seal_rule("rings", 0)

# 空格依放牌距離判定，放下後計入容量的牌數不超過上限；疊放在幽靈上時，上方的牌取代幽靈的位置，容量維持原狀。
func can_place(card: Card, cell: Vector2i) -> bool:
	if not can_play() or not hand.has(card):
		return false
	if board.has(cell):
		return coverable(cell)
	var cells: Array[Vector2i] = []
	cells.assign(board.keys())
	return BoardRules.can_place(cells, cell, placement_rings(card), start_open()) and fits(card, cell)

# 手上的牌有地方可以放：有放得下的空格，或有可以疊放的幽靈。
func has_spot(card: Card) -> bool:
	var cells: Array[Vector2i] = []
	cells.assign(board.keys())
	return BoardRules.get_placements(cells, placement_rings(card), start_open()).any(func(cell: Vector2i): return fits(card, cell)) \
		or board.keys().any(coverable)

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
			var held := money
			_remove(entry.cell)
			entry.paid = money - held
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

# 待確認、確認時會永久刪除的牌數；新的永久刪除不超過牌庫下限。
func pending_deletions() -> int:
	var count := 0
	for action in history:
		count += 1 if action.get("delete", false) else 0
		count += action.get("absorbed", []).size()
	return count

func deletion_room() -> int:
	return maxi(0, deck.cards.size() - Config.DECK_FLOOR - pending_deletions())

# 磁鐵牌回到手牌，手牌達上限時進入棄牌堆。
func _can_return(card: Card) -> bool:
	return card.seal_rule("returns", false) and hand.size() < Config.MAX_HAND_LIMIT

# 立即確認的去除，例如炸藥包：磁鐵牌回到手牌，其餘進入棄牌堆。
func _discard_removed(card: Card) -> void:
	if _can_return(card):
		hand.append(card)
	else:
		deck.discard_pile.append(card)

# 去除：牌在關卡中離開場上，挖牌、炸藥包、回收桶、黑洞與電池燒毀都經過這裡；關卡結束清空盤面不算去除。
# 撲滿去除時釋放儲存的分數，等待下一次結算入帳；金礦去除時立即獲得累積的金錢；底下壓著的幽靈浮上來。
func _remove(cell: Vector2i) -> Card:
	var card: Card = board[cell]
	board.erase(cell)
	_surface(cell)
	money += ledger.cash_out(card, mine_rate())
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

# 蓋有錨的牌所在格，這些牌在關卡結束時留在原座標。
func anchored_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in board:
		if board[cell].seal_rule("anchored", false):
			cells.append(cell)
	return cells

func _draw(count: int) -> Array:
	var cards: Array = []
	for i in count:
		var drawn: Array = deck.draw(1)
		if drawn.is_empty():
			break
		cards.append(drawn[0])
		last_draw.append({"card": drawn[0], "remaining": deck.draw_pile.size()})
	return cards

func _lose(reason: String) -> void:
	status = Status.LOST
	loss_reason = reason
