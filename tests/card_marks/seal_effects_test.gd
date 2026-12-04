extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
# 測試盤面上的牌統一改成這個點數，讓相鄰的牌組成同點數牌型。
const FIXTURE_RANK = 8
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_airdrop()
	_test_black_hole()
	_test_black_hole_floor()
	_test_battery()
	_test_battery_floor()
	_test_ring()
	_test_conveyor()
	_test_conveyor_batches()
	_test_magnet()
	_test_anchor()
	print("Seal effects: %d failures" % failures)
	quit(1 if failures else 0)

# 空降牌可以放在場上的牌外圍幾圈以內的空格，斜角也算；一般的牌只能放在上下左右相鄰的空格。
func _test_airdrop() -> void:
	var game := _game()
	game.place(game.hand[0], Vector2i.ZERO)
	var rings: int = Seals.SEALS.airdrop.rings
	_check(not game.can_place(game.hand[0], Vector2i.ONE), "Plain cards need an orthogonal neighbor")
	game.hand[0].stamp("airdrop")
	_check(game.can_place(game.hand[0], Vector2i.ONE), "An airdrop reaches diagonal cells")
	_check(not game.can_place(game.hand[0], Vector2i(rings + 1, 0)), "Airdrops stay within their rings")
	_check(game.place(game.hand[0], Vector2i(rings, rings)), "An airdrop opens a new island at the corner of its rings")

# 黑洞放下時吸收上下左右的牌，分數加進永久加分並用掉次數，鎖鏈牌也會被吸收；斜角的牌不受影響。
# 撤銷時全部還原，確認後被吸收的牌永久刪除；四周沒有牌時保留次數。
func _test_black_hole() -> void:
	var first := _game()
	var lone: Card = first.hand[0]
	lone.stamp("black_hole")
	first.place(lone, Vector2i.ZERO)
	_check(lone.charges.black_hole == 1 and not lone.spent(), "Absorbing nothing keeps the charge")
	var game := _game()
	var left := _put(game, Vector2i.ZERO)
	var right := _put(game, Vector2i(2, 0))
	var top := _put(game, Vector2i(1, -1))
	var corner := _put(game, Vector2i(2, -1))
	left.material = "chain"
	var hole: Card = game.hand[0]
	hole.stamp("black_hole")
	var gain: int = left.score() + right.score() + top.score()
	_check(game.place(hole, Vector2i.RIGHT), "A black hole can be placed")
	_check(hole.bonus == gain and hole.spent() and game.board.size() == 2 and game.board[Vector2i(2, -1)] == corner, "A black hole absorbs chained and plain neighbors")
	_check(game.cat_state().deletions == 3, "Absorbed cards count as pending deletions")
	_check(game.undo() and hole.bonus == 0 and hole.charges.black_hole == 1 and game.board[Vector2i.ZERO] == left, "Undo restores the absorbed cards")
	game.place(hole, Vector2i.RIGHT)
	game.settle()
	_check([left, right, top].all(func(card): return not game.deck.cards.has(card)) and game.deck.cards.has(hole), "Settling deletes the absorbed cards")

# 全部吸收會讓整副牌少於下限時，黑洞不吸收並保留次數；剛好到下限時照常吸收。
func _test_black_hole_floor() -> void:
	var game := _game()
	var left := _put(game, Vector2i.ZERO)
	var right := _put(game, Vector2i(2, 0))
	while game.deck.cards.size() > Rules.DECK_FLOOR + 1:
		game.deck.delete(game.deck.draw_pile.back())
	var hole: Card = game.hand[0]
	hole.stamp("black_hole")
	game.place(hole, Vector2i.RIGHT)
	_check(game.board[Vector2i.ZERO] == left and game.board[Vector2i(2, 0)] == right and hole.charges.black_hole == 1, "A black hole holds back when the deck would fall below its floor")
	game.undo()
	game.board.erase(Vector2i(2, 0))
	game.place(hole, Vector2i.RIGHT)
	game.settle()
	_check(hole.spent() and not game.deck.cards.has(left) and game.deck.cards.size() == Rules.DECK_FLOOR, "A black hole may absorb down to the floor")

# 電池在場上經過的每次結算倒數一次，次數歸零時燒毀並永久刪除；在手上時不倒數。
func _test_battery() -> void:
	var game := _game()
	var battery: Card = game.hand[0]
	battery.stamp("battery")
	var held: Card = game.hand[1]
	held.stamp("battery")
	game.place(battery, Vector2i.ZERO)
	game.settle()
	_check(battery.charges.battery == Seals.SEALS.battery.charges - 1 and held.charges.battery == Seals.SEALS.battery.charges, "Only batteries on the board count down")
	game.place(game.hand.filter(func(card): return card != held)[0], Vector2i.RIGHT)
	game.settle()
	_check(not game.board.values().has(battery) and not game.deck.cards.has(battery), "An empty battery burns away")
	_check(game.aftermath.burned == [battery], "The burn is reported for the animation")

# 牌庫達下限時，燒毀的電池只燒掉印章，牌留在場上。
func _test_battery_floor() -> void:
	var game := _game()
	var battery: Card = game.hand[0]
	battery.stamp("battery")
	battery.charges.battery = 1
	game.place(battery, Vector2i.ZERO)
	while game.deck.cards.size() > Rules.DECK_FLOOR:
		game.deck.delete(game.deck.draw_pile.back())
	game.settle()
	_check(game.board[Vector2i.ZERO] == battery and battery.seals.is_empty() and game.aftermath.sealed == [battery], "A battery at the floor loses only its seal")

# 年輪每次參與得分讓本牌永久加分，沒有參與得分的結算不成長。
func _test_ring() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var ring: Card = game.board[Vector2i.ZERO]
	ring.stamp("ring")
	var growth: int = Seals.SEALS.ring.growth
	game.settle()
	_check(ring.bonus == growth, "A scoring ring grows")
	game.board[Vector2i.RIGHT].rank = FIXTURE_RANK + 2
	game.place(game.hand[0], Vector2i(2, 0))
	game.board[Vector2i(2, 0)].rank = FIXTURE_RANK + 4
	game.settle()
	_check(ring.bonus == growth, "A ring outside every group stays the same")

# 傳送帶在結算後互換上方與下方的牌；只有一邊有牌時移到另一邊，任一邊是鎖鏈牌時不動。
func _test_conveyor() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i(1, -1)])
	game.board[Vector2i.ZERO].stamp("conveyor")
	game.board[Vector2i.RIGHT].stamp("conveyor")
	var upper: Card = game.board[Vector2i.UP]
	var lower: Card = game.board[Vector2i.DOWN]
	var lone: Card = game.board[Vector2i(1, -1)]
	game.settle()
	_check(game.board[Vector2i.UP] == lower and game.board[Vector2i.DOWN] == upper, "A conveyor swaps the cards above and below")
	_check(game.board[Vector2i(1, 1)] == lone and not game.board.has(Vector2i(1, -1)), "A single card moves to the other side")
	_check(game.aftermath.conveys.size() == 1 and game.aftermath.conveys[0].conveyors.size() == 2, "Conveyors on the same row act in one batch")
	game.board[Vector2i.UP].material = "chain"
	game.place(game.hand[0], Vector2i(-1, 0))
	game.settle()
	_check(game.board[Vector2i.UP] == lower and game.board[Vector2i.DOWN] == upper, "A chained card stops the conveyor")

# 傳送帶由上往下分批發動，每張只發動一次：上下相鄰的兩張依序把對方搬到自己上方，最後維持原本的上下順序並一起往上移兩格；
# 被移到上方的傳送帶在下一批於當下的位置發動。
func _test_conveyor_batches() -> void:
	var game := _game()
	var top := _put(game, Vector2i(0, -1))
	var first := _put(game, Vector2i.ZERO)
	var second := _put(game, Vector2i.DOWN)
	var bottom := _put(game, Vector2i(0, 2))
	first.stamp("conveyor")
	second.stamp("conveyor")
	game.place(game.hand[0], Vector2i.RIGHT)
	game.settle()
	var conveys: Array = game.aftermath.conveys
	_check(conveys.size() == 2 and conveys[0].conveyors == [first] and conveys[1].conveyors == [second], "The upper conveyor acts first and each conveyor acts once")
	_check(conveys[0].moves.size() == 2 and conveys[1].moves.size() == 1, "Each batch lists only its own moves")
	_check(game.board.get(Vector2i(0, -2)) == first and game.board.get(Vector2i(0, -1)) == second, "Both conveyors climb two cells and keep their order")
	_check(not game.board.has(Vector2i.ZERO) and game.board.get(Vector2i.DOWN) == top and game.board.get(Vector2i(0, 2)) == bottom, "The rest of the column stays behind")

# 磁鐵牌被挖掉或被炸藥包去除時回到手牌，撤銷挖牌時回到原格；手牌達上限時進入棄牌堆。
func _test_magnet() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var magnet: Card = game.board[Vector2i.ZERO]
	magnet.stamp("magnet")
	game.dig(Vector2i.ZERO)
	_check(game.hand.has(magnet) and not game.reserved_cards().has(magnet), "A dug magnet returns to the hand")
	_check(game.undo() and game.board[Vector2i.ZERO] == magnet and not game.hand.has(magnet), "Undo puts the magnet back")
	game.dig(Vector2i.ZERO)
	game.settle()
	_check(game.hand.has(magnet) and not game.deck.discard_pile.has(magnet), "Settling keeps the magnet in the hand")
	game.board.erase(Vector2i.RIGHT)
	game.place(magnet, Vector2i.ZERO)
	game.items.append({"kind": "convert", "id": "dynamite"})
	_check(game.apply_item(0, [Vector2i.RIGHT]) and game.hand.has(magnet) and game.board.is_empty(), "A blasted magnet returns to the hand")
	game.hand.erase(magnet)
	game.board[Vector2i.ZERO] = magnet
	while game.hand.size() < Rules.MAX_HAND_LIMIT:
		game.hand.append(game.deck.draw_pile.pop_back())
	game.items.append({"kind": "convert", "id": "dynamite"})
	_check(game.apply_item(0, [Vector2i.RIGHT]) and game.deck.discard_pile.has(magnet), "A full hand sends the magnet to the discard pile")

# 錨牌在下一關留在原座標，其餘的牌洗回抽牌堆；第一張牌可以放在起始格或錨牌旁，放下後起始格收起，撤銷時重新開放；
# 之後只剩錨牌時起始格維持收起，新的一局清空盤面。
func _test_anchor() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)])
	var anchor: Card = game.board[Vector2i(2, 0)]
	anchor.stamp("anchor")
	game.score = game.target()
	game.settle()
	game.advance()
	Empty.clear(game)
	_check(game.board.size() == 1 and game.board[Vector2i(2, 0)] == anchor, "The anchor stays at its cell")
	_check(not game.deck.draw_pile.has(anchor) and not game.hand.has(anchor), "The anchor stays out of the draw pile")
	_check(game.can_place(game.hand[0], Vector2i.ZERO) and game.can_place(game.hand[0], Vector2i(3, 0)), "The first card goes on the start cell or next to the anchor")
	game.place(game.hand[0], Vector2i(3, 0))
	_check(not game.can_place(game.hand[0], Vector2i.ZERO), "The start cell closes after the first card")
	game.undo()
	_check(game.can_place(game.hand[0], Vector2i.ZERO), "Undoing back to the start reopens the start cell")
	game.place(game.hand[0], Vector2i(3, 0))
	game.dig(Vector2i(3, 0))
	_check(not game.can_place(game.hand[0], Vector2i.ZERO), "A board of anchors keeps the start cell closed")
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_check(game.board.is_empty(), "A new run starts with an empty board")

# 停在最後一關，結算不會過關。
func _game() -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.level = Rules.LEVEL_TARGETS.size()
	return game

# 從抽牌堆直接擺一張牌到場上，不算本次出牌。
func _put(game: RefCounted, cell: Vector2i) -> Card:
	var card: Card = game.deck.draw_pile.pop_back()
	game.board[cell] = card
	return card

# 依序放下手牌的前幾張，再改成同點數，讓它們組成牌型。
func _place(game: RefCounted, cells: Array) -> void:
	for cell in cells:
		game.place(game.hand[0], cell)
	for cell in cells:
		game.board[cell].rank = FIXTURE_RANK

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
