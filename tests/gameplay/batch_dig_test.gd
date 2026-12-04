extends SceneTree

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_validation()
	_test_batch()
	_test_culling()
	_test_payout()
	_test_item_selection()
	print("Batch dig tests: %d failures" % failures)
	quit(1 if failures else 0)

# 先選再按的挖牌：每格都要有可以挖的牌且互不重複，消耗額度的張數不超過剩餘挖牌次數；紙箱不消耗次數，鎖鏈讓整批無法挖。
func _test_validation() -> void:
	var game = _row(Config.DIGS + 1)
	var cells := _cells(Config.DIGS + 1)
	_check(not game.can_dig_cells([]), "An empty selection digs nothing")
	_check(not game.can_dig_cells([cells[0], cells[0]]), "Repeated cells are rejected")
	_check(not game.can_dig_cells([cells[0], Vector2i.DOWN]), "Empty cells are rejected")
	_check(not game.can_dig_cells(cells), "Paid digs cannot exceed the remaining quota")
	_check(game.can_dig_cells(cells.slice(0, Config.DIGS)), "The full quota fits in one batch")
	game.board[cells.back()].material = "box"
	_check(game.can_dig_cells(cells), "Boxes dig for free inside a batch")
	game.board[cells.front()].material = "chain"
	_check(not game.can_dig_cells(cells), "A chained card blocks the whole batch")
	_check(not game.dig_cells(cells) and game.board.size() == cells.size(), "A rejected batch leaves the board untouched")

# 一次挖掉多張：依選取順序逐張挖除，每張各算一次挖牌；一次撤銷還原整批，之後的單次挖牌各自撤銷。
func _test_batch() -> void:
	var game = _row(Config.DIGS + 1)
	var cells := _cells(Config.DIGS)
	var original: Dictionary = game.board.duplicate()
	var placed: int = game.history.size()
	_check(game.dig_cells(cells), "Dig the selected cards at once")
	_check(cells.all(func(cell: Vector2i): return not game.board.has(cell)) and game.digs_left() == 0, "Every selected card leaves and spends its own dig")
	var digs: Array = game.history.slice(placed)
	_check(digs.map(func(action: Dictionary): return action.cell) == cells, "Digs follow the selection order")
	_check(not digs[0].chained and digs.slice(1).all(func(action: Dictionary): return action.chained), "Later digs chain to the first")
	_check(game.last_operation().size() == cells.size(), "The next undo covers the whole batch")
	_check(game.undo() and game.board == original and game.digs_left() == Config.DIGS and game.history.size() == placed, "One undo restores the whole batch and its quota")
	_check(game.dig(cells[0]) and game.dig(cells[1]), "Single digs stay separate operations")
	_check(game.undo() and game.board.has(cells[1]) and not game.board.has(cells[0]), "Undo restores only the latest single dig")

# 淘汰貓讓本關第一次挖牌永久刪除：一次挖掉多張時只有第一張選取的牌。
func _test_culling() -> void:
	var game = _row(Config.DIGS, ["culling"])
	var placed: int = game.history.size()
	game.dig_cells(_cells(Config.DIGS))
	var digs: Array = game.history.slice(placed)
	_check(digs[0].delete and not digs.slice(1).any(func(action: Dictionary): return action.delete), "Only the first selected card is deleted")

# 挖掉的金礦兌現累積的金錢並記在該次挖牌，撤銷時退回金礦。
func _test_payout() -> void:
	var game = _row(Config.DIGS)
	var cells := _cells(Config.DIGS)
	var mine: Card = game.board[cells.back()]
	var amount: int = Materials.MATERIALS.gold.mine_cap
	game.ledger.nuggets[mine] = amount
	var money: int = game.money
	game.dig_cells(cells)
	var digs: Array = game.last_operation()
	_check(digs[0].paid == amount and digs[1].paid == 0 and game.money == money + amount, "Each dig records the money it cashed out")
	game.undo()
	_check(game.money == money and game.ledger.nuggets[mine] == amount, "Undo returns the cashed-out money to the mine")

# 先選再按使用：選取恰好一張這張轉換牌可以作用的牌時才能使用。
func _test_item_selection() -> void:
	var game = _row(2)
	game.items.append({"kind": "convert", "id": Converts.material_id("chain")})
	var cards: Array = game.board.values()
	_check(game.can_apply_item_to(0, [cards[0]]), "One fitting card receives the conversion")
	_check(not game.can_apply_item_to(0, []), "An empty selection does not apply the conversion")
	_check(not game.can_apply_item_to(0, cards), "More cards than the conversion accepts disable it")
	cards[0].material = "chain"
	_check(not game.can_apply_item_to(0, [cards[0]]), "A card the conversion cannot mark disables it")

# 從空盤在第一列由左到右放下 count 張手牌。
func _row(count: int, cats: Array = []) -> RefCounted:
	var game = Run.new()
	game.start(Config.TEST_SEED, cats)
	Empty.clear(game)
	for x in count:
		game.place(game.hand[0], Vector2i(x, 0))
	return game

func _cells(count: int) -> Array:
	var cells: Array = []
	for x in count:
		cells.append(Vector2i(x, 0))
	return cells

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
