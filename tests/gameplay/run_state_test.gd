extends SceneTree

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	var game = Run.new()
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	_check(game.hand.size() == Config.HAND_LIMIT, "Deal full opening hand")
	_check(game.deck.draw_pile.size() == Config.DECK_SIZE - Config.HAND_LIMIT, "Opening draw removes cards")
	_check(not game.can_settle(), "Require a newly played card")
	_check(game.settle().is_empty(), "Invalid settle preserves turn")
	_check_unique(game)
	var original: Array = game.hand.duplicate()
	_check(game.place(original[0], Vector2i.ZERO), "Place first card")
	_check(not game.place(original[1], Vector2i.ONE), "Reject diagonal placement")
	_check(game.place(original[1], Vector2i.RIGHT), "Place neighbor")
	_check(game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swap")
	_check(game.dig(Vector2i.ZERO), "Dig")
	_check(game.score == 0, "Swaps and digs leave the score untouched")
	var discarded: Card = game.hand[0]
	_check(game.discard([discarded]), "Discard mid-turn")
	var replacement: Card = game.hand[0]
	_check(game.undo() and game.board[Vector2i.ZERO] == original[1], "Undo dig restores swapped card")
	_check(game.undo() and game.board[Vector2i.ZERO] == original[0], "Undo swap restores content")
	_check(game.swaps_left() == Config.SWAPS and game.digs_left() == Config.DIGS, "Undo restores the quotas")
	_check(game.undo() and game.undo(), "Undo placements")
	_check(game.hand[0] == original[0] and game.hand[1] == original[1] and game.hand[2] == replacement, "Restore hand order while keeping irreversible discard")
	_check(game.discards_left == Config.DISCARDS - 1 and not game.undo(), "Discard stays spent and has no undo record")
	_check_unique(game)
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	for i in Config.MAX_PLAYS:
		_check(game.place(game.hand[0], Vector2i(i, 0)), "Up to maximum plays")
	var preview: Dictionary = game.preview()
	var report: Dictionary = game.settle()
	_check(report.total == preview.total, "Preview equals settlement")
	_check(game.board.size() == Config.MAX_PLAYS, "Scoring preserves all cards")
	_check(game.hand.size() == Config.HAND_LIMIT, "Refill after settlement")
	_check(game.turns_left == Config.SETTLEMENTS - 1 and game.history.is_empty(), "Settlement consumes turn and commits history")
	_check(game.played.is_empty(), "Fallback eligibility resets")
	_check_unique(game)
	_test_operations()
	_test_limits()
	_test_levels()
	_test_capacity()
	_test_reserved_recycling()
	print("Run state tests: %d failures" % failures)
	quit(1 if failures else 0)

# 交換與挖牌只消耗額度：開局分數為 0 也能操作，無效目標保留狀態，撤銷依後進先出歸還額度，結算只加入本次得分。
func _test_operations() -> void:
	var game = Run.new()
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	var original: Dictionary = game.board.duplicate()
	var history: Array = game.history.duplicate(true)
	_check(game.can_dig() and game.can_swap(), "Opening score allows swaps and digs")
	_check(not game.swap(Vector2i.ZERO, Vector2i.ZERO), "Self-swap is rejected")
	_check(not game.swap(Vector2i.ZERO, Vector2i.DOWN) and not game.dig(Vector2i.DOWN), "Missing targets are rejected")
	_check(game.board == original and game.history == history, "Rejected actions leave state untouched")
	_check(game.digs_used == 0 and game.swaps_used == 0, "Rejected actions preserve quotas")
	for i in Config.SWAPS:
		_check(game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swaps within quota")
	_check(not game.can_swap() and not game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swap quota enforced")
	for i in Config.SWAPS:
		_check(game.undo(), "Undo each swap")
	_check(game.swaps_left() == Config.SWAPS and game.board == original, "Undo restores swap quota and cards")
	_check(game.dig(Vector2i.ZERO) and game.digs_left() == Config.DIGS - 1, "A dig spends one quota")
	_check(game.undo() and game.board == original and game.digs_left() == Config.DIGS, "Undo dig restores card and quota")
	game.score = game.target()
	_check(game.dig(Vector2i.ZERO), "Dig before settlement")
	var balance: float = game.score
	var preview: Dictionary = game.preview()
	game.settle()
	_check(game.score == balance + preview.total, "Settlement only credits new earnings")
	_check(not game.undo(), "Committed operations cannot be undone")

func _test_limits() -> void:
	var game = Run.new()
	game.hand_limit = Config.MAX_HAND_LIMIT
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	for i in Config.MAX_PLAYS:
		game.place(game.hand[0], Vector2i(i, 0))
	_check(not game.place(game.hand[0], Vector2i(Config.MAX_PLAYS, 0)), "Play quota enforced with remaining hand cards")
	_check(game.discard([game.hand[0]]), "Discard remains available at play limit")
	_check_unique(game)
	game.hand_limit = Config.HAND_LIMIT
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	for i in Config.SWAPS:
		_check(game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swap within quota")
	_check(not game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swap quota enforced")
	for cell in game.board.keys():
		_check(game.dig(cell), "Dig within quota")
	_check(game.digs_left() == 0, "Dig quota spent")
	_check_unique(game)
	game.settle()
	_check(game.swaps_left() == Config.SWAPS and game.digs_left() == Config.DIGS, "Quotas reset after settlement")
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	_check(not game.discard([]), "Empty discard rejected")
	_check(not game.discard(game.hand.slice(0, Config.MAX_DISCARD + 1)), "Oversized discard rejected")
	for i in Config.DISCARDS:
		_check(game.discard([game.hand[0]]), "Discard within quota")
	_check(not game.discard([game.hand[0]]), "Discard quota enforced")
	_check_unique(game)

func _test_levels() -> void:
	for i in range(1, Config.LEVEL_TARGETS.size()):
		_check(Config.LEVEL_TARGETS[i] > Config.LEVEL_TARGETS[i - 1], "Targets strictly increase")
	var game = Run.new()
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	game.turns_left = 1
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	_check(game.status == Run.Status.LOST, "Turns exhausted loses")
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	for level in range(1, Config.LEVEL_TARGETS.size() + 1):
		game.score = game.target()
		game.turns_left = 1
		game.place(game.hand[0], Vector2i.ZERO)
		game.settle()
		if level < Config.LEVEL_TARGETS.size():
			_check(game.status == Run.Status.LEVEL_CLEARED, "Pass takes priority over exhausted turns")
			_check(game.advance(), "Continue to next level")
			_check(game.score == 0 and game.board.keys() == Array(game.presets) and game.hand.size() == Config.HAND_LIMIT, "New level resets the board to its presets")
			_check_unique(game)
			Empty.clear(game)
		else:
			_check(game.status == Run.Status.WON and not game.advance(), "Final target ends the run")

func _test_capacity() -> void:
	var game := _full_board_game()
	_check(game.board.size() == game.board_limit(), "The last free slot accepts a card")
	_check(not game.can_place(game.hand[0], Vector2i.LEFT), "Full board rejects further placement")
	_check(game.undo() and game.can_place(game.hand[0], Vector2i.RIGHT), "Undo reopens the last slot")
	game.place(game.hand[0], Vector2i.RIGHT)
	_check(game.dig(Vector2i(2, 0)) and game.can_place(game.hand[0], Vector2i(2, 0)), "Digging frees a slot for placement")
	# 結算後滿格：還有可以挖的牌時繼續，場上全是鎖鏈時敗北；達標仍優先判定。
	var cases := [
		{"chained": false, "score": 0, "status": Run.Status.PLAYING, "message": "Full board continues while a card can be dug"},
		{"chained": true, "score": 0, "status": Run.Status.LOST, "message": "Full board of chained cards loses"},
		{"chained": true, "score": Config.LEVEL_TARGETS[-1], "status": Run.Status.WON, "message": "Reaching the target takes priority over a full board"},
	]
	for case in cases:
		game = _full_board_game()
		if case.chained:
			for card in game.board.values():
				card.set_material("chain")
		game.score = case.score - game.preview().total
		game.settle()
		_check(game.status == case.status, case.message)
		_check_unique(game)

# 最終關的盤面差一張達上限，再由手牌放入最後一張。
func _full_board_game() -> RefCounted:
	var game = Run.new()
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	game.level = Config.LEVEL_TARGETS.size()
	for i in Config.BOARD_LIMIT - 1:
		game.board[Vector2i(i * 2, 0)] = game.deck.draw_pile.pop_back()
	game.place(game.hand[0], Vector2i.RIGHT)
	return game

func _test_reserved_recycling() -> void:
	var game = Run.new()
	game.start(Config.TEST_SEED)
	Empty.clear(game)
	var index := 0
	while not game.deck.draw_pile.is_empty():
		game.board[Vector2i(index, 0)] = game.deck.draw_pile.pop_back()
		index += 1
	var dug: Card = game.board[Vector2i.ZERO]
	game.dig(Vector2i.ZERO)
	game.discard(game.hand.slice(0, Config.MAX_DISCARD))
	_check(not game.hand.has(dug), "Recycling excludes reversible dug cards")
	_check(game.undo() and game.board[Vector2i.ZERO] == dug, "Dig restores after discard pile recycled")
	_check_unique(game)

func _check_unique(game) -> void:
	var all: Array = game.hand + game.board.values() + game.deck.draw_pile + game.deck.discard_pile + game.reserved_cards() + game.buried.values()
	var unique := {}
	for card in all:
		unique[card] = game.deck.cards.has(card)
	var owned: int = game.deck.cards.size()
	_check(all.size() == owned and unique.size() == owned and unique.values().all(func(held): return held), "All owned cards exist in exactly one location")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
