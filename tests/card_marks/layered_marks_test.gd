extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_double_seal()
	_test_double_seal_effects()
	_test_tracing()
	_test_ghost()
	print("Layered marks: %d failures" % failures)
	quit(1 if failures else 0)

# 雙印章凹槽可以蓋兩枚不同的印章，蓋滿時取代較早蓋上的一枚；換掉材質時留下較晚蓋上的一枚。
func _test_double_seal() -> void:
	var card := Card.new(8, 0)
	card.set_material("double")
	card.stamp("piggy")
	card.stamp("train")
	_check(card.seals == ["piggy", "train"], "A double slot holds two seals")
	_check(card.stamp("battery") == ["piggy"] and card.seals == ["train", "battery"] and card.charges.battery == Seals.SEALS.battery.charges, "A full slot replaces the earliest seal")
	_check(card.set_material("frame") == ["train"] and card.seals == ["battery"], "A new material keeps the latest seal")
	var plain := Card.new(8, 1)
	plain.stamp("piggy")
	_check(plain.stamp("train") == ["piggy"] and plain.seals == ["train"], "A plain card keeps one seal")

# 兩枚印章的效果合併：天秤與沙漏各自加給對應方向的鄰牌；換掉撲滿時清掉它的儲存，保留撲滿時儲存照舊。
func _test_double_seal_effects() -> void:
	var board := {Vector2i.ZERO: Card.new(8, 0), Vector2i.RIGHT: Card.new(8, 1), Vector2i(2, 0): Card.new(8, 2), Vector2i(1, 1): Card.new(8, 3)}
	var center: Card = board[Vector2i.RIGHT]
	center.set_material("double")
	center.stamp("balance")
	center.stamp("hourglass")
	var side: int = Seals.SEALS.balance.side_bonus
	var groups: Array = Scoring.evaluate(board, []).groups
	var row: Dictionary = groups.filter(func(g): return g.direction == Vector2i.RIGHT)[0]
	var column: Dictionary = groups.filter(func(g): return g.direction == Vector2i.DOWN)[0]
	_check(row.mark_add == side * 2 and column.mark_add == side, "Each seal boosts its own neighbors")
	var piggy := {"kind": "convert", "id": Converts.seal_id("piggy")}
	var train := {"kind": "convert", "id": Converts.seal_id("train")}
	var game = Run.new()
	game.start(Rules.TEST_SEED, [], "human", [piggy, train, train.duplicate()])
	Empty.clear(game)
	var card: Card = game.hand[0]
	card.set_material("double")
	game.apply_item(0, [card])
	game.ledger.savings[card] = 10.0
	game.apply_item(0, [card])
	_check(card.seals == ["piggy", "train"] and game.ledger.savings.has(card), "Adding a second seal keeps the savings")
	card.unseal("train")
	card.set_material("")
	game.apply_item(0, [card])
	_check(card.seals == ["train"] and not game.ledger.savings.has(card), "Replacing the piggy clears its savings")

# 描圖紙打到場上的牌上，複製點數與花色後回到手上；出牌張數與結算資格維持原狀，出牌額度用完時同樣可以描圖；撤銷時恢復。
func _test_tracing() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	var target: Card = game.board[Vector2i.ZERO]
	var tracer: Card = game.hand[0]
	tracer.set_material("tracing")
	var rank := tracer.rank
	var suit := tracer.suit
	_check(not game.can_trace(game.hand[1], Vector2i.ZERO), "Only tracing paper can trace")
	_check(game.trace_cells(tracer) == [Vector2i.ZERO] and game.trace_cells(game.hand[1]).is_empty(), "Every board card is a tracing target")
	_check(game.trace(tracer, Vector2i.ZERO), "Tracing paper copies a board card")
	_check(tracer.rank == target.rank and tracer.suit == target.suit and game.hand.has(tracer) and game.played.size() == 1, "The copy returns to hand and keeps the play count")
	_check(game.undo() and tracer.rank == rank and tracer.suit == suit and game.played.size() == 1, "Undo restores the face")
	game.played.clear()
	_check(game.trace(tracer, Vector2i.ZERO) and not game.can_settle(), "Tracing alone cannot settle")
	_check(game.undo(), "Undo the lone trace")
	game.played.resize(Rules.MAX_PLAYS)
	_check(not game.can_play() and game.can_trace(tracer, Vector2i.ZERO), "Tracing works after the play quota is used")

# 幽靈：其他牌可以直接疊放，場上已滿時也可以；被壓住時不在場上，上方的牌被去除或移走時浮上來；撤銷時重新被壓住；換關時洗回牌庫。
func _test_ghost() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.level = Rules.LEVEL_TARGETS.size()
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	var ghost: Card = game.board[Vector2i.ZERO]
	ghost.set_material("ghost")
	var count: int = game.board_count()
	for i in Rules.BOARD_LIMIT - count:
		game.board[Vector2i(i + 2, 0)] = game.deck.draw_pile.pop_back()
	var top: Card = game.hand[0]
	_check(game.is_board_full() and game.can_place(top, Vector2i.ZERO), "A full board still takes a card on a ghost")
	game.place(top, Vector2i.ZERO)
	_check(game.board[Vector2i.ZERO] == top and game.buried[Vector2i.ZERO] == ghost and game.board_count() == Rules.BOARD_LIMIT, "The ghost leaves the board under the new card")
	_check(not game.can_place(game.hand[0], Vector2i.ZERO), "A cell holds two cards at most")
	_check(game.undo() and game.board[Vector2i.ZERO] == ghost and game.buried.is_empty(), "Undo uncovers the ghost")
	game.place(top, Vector2i.ZERO)
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	_check(game.buried[Vector2i.ZERO] == ghost and game.board[Vector2i.RIGHT] == top, "Swapping moves only the top card")
	game.dig(Vector2i.ZERO)
	_check(game.board[Vector2i.ZERO] == ghost and game.buried.is_empty(), "Removing the top card brings the ghost back")
	_check(game.undo() and game.buried[Vector2i.ZERO] == ghost, "Undoing the removal covers the ghost again")
	game.level = 1
	game.score = game.target()
	game.settle()
	game.advance()
	Empty.clear(game)
	_check(game.buried.is_empty() and (game.deck.draw_pile.has(ghost) or game.hand.has(ghost)), "A buried ghost returns to the deck at the next level")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
