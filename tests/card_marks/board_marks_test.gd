extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
# 測試盤面上的牌統一改成這個點數，讓相鄰的牌組成同點數牌型。
const FIXTURE_RANK = 8
var failures := 0

func _init() -> void:
	_test_chain()
	_test_box_capacity()
	_test_box_operations()
	_test_piggy_saving()
	_test_piggy_release()
	_test_gold()
	print("Board marks: %d failures" % failures)
	quit(1 if failures else 0)

# 鎖鏈牌無法被挖牌或交換，場上只剩鎖鏈牌時無法操作。
func _test_chain() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var locked: Card = game.board[Vector2i.ZERO]
	locked.material = "chain"
	game.score = Rules.SWAP_COSTS[0] + Rules.DIG_COST
	_check(not game.can_dig_card(locked) and not game.dig(Vector2i.ZERO), "Chained cards cannot be dug")
	_check(not game.can_swap() and not game.swap(Vector2i.ZERO, Vector2i.RIGHT), "Swaps need two movable cards")
	_check(game.can_dig_card(game.board[Vector2i.RIGHT]) and game.dig(Vector2i.RIGHT), "Unchained cards stay diggable")
	_check(not game.can_dig(), "A board of chained cards cannot be dug")

# 紙箱不計入場上容量，場上已滿時仍可放下。
func _test_box_capacity() -> void:
	var game := _game()
	game.level = Rules.LEVEL_TARGETS.size()
	for i in Rules.BOARD_LIMIT:
		game.board[Vector2i(i, 0)] = game.deck.draw_pile.pop_back()
	var box: Card = game.hand[0]
	box.material = "box"
	_check(game.is_board_full() and not game.has_room(game.hand[1]), "A full board refuses counted cards")
	_check(game.place(box, Vector2i(Rules.BOARD_LIMIT, 0)), "A box fits on a full board")
	_check(game.board_count() == Rules.BOARD_LIMIT and game.board.size() == Rules.BOARD_LIMIT + 1, "Boxes stay out of the board count")

# 紙箱的免費次數記在每張紙箱上：挖掉或交換紙箱本身時免費，不花分數也不消耗額度；交換兩張紙箱時兩張都用掉，算一次交換。
# 撤銷退回同一張紙箱的次數，結算後重置。
func _test_box_operations() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0), Vector2i(3, 0)])
	var first: Card = game.board[Vector2i.ZERO]
	var second: Card = game.board[Vector2i.RIGHT]
	var plain: Card = game.board[Vector2i(2, 0)]
	first.material = "box"
	second.material = "box"
	_check(game.can_dig_card(first) and not game.can_dig_card(plain), "Without score only boxes can be dug")
	_check(game.swap_cost(first, plain) == 0 and game.can_swap_pair(first, plain), "A box funds the swaps it takes part in")
	_check(not game.can_swap_pair(plain, game.board[Vector2i(3, 0)]), "Plain cards still need score")
	_check(game.swap(Vector2i.ZERO, Vector2i.RIGHT) and game.swaps_used == 0 and game.score == 0, "Swapping two boxes is free")
	_check(not game.free_ready(first) and not game.free_ready(second) and game.operation_count("swap") == 1, "Both boxes spend their charge on one swap")
	_check(not game.can_dig() and not game.can_swap(), "Spent boxes leave paid operations only")
	_check(game.undo() and game.free_ready(first) and game.free_ready(second), "Undo restores both charges")
	_check(game.dig(Vector2i.RIGHT) and game.digs_used == 0 and game.free_ready(first), "A dug box uses its own charge")
	_check(game.cat_state().digs == 1 and game.cat_state().operations == 1, "Free operations still count as operations")
	game.score = game.target() - game.preview().total - 1
	game.settle()
	_check(game.free_ready(first) and game.free_used.is_empty(), "Box charges reset after settlement")

# 撲滿每次結算儲存扣除釋放後的本次得分，同時在場上的撲滿各自儲存。
func _test_piggy_saving() -> void:
	var game := _game()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.board[Vector2i.ZERO].stamp("piggy")
	game.board[Vector2i.RIGHT].stamp("golden_piggy")
	var earned: float = game.preview().total
	game.settle()
	_check(is_equal_approx(game.ledger.savings[game.board[Vector2i.ZERO]], earned * Seals.SEALS.piggy.saving), "A piggy saves its share")
	_check(is_equal_approx(game.ledger.savings[game.board[Vector2i.RIGHT]], earned * Seals.SEALS.golden_piggy.saving), "A golden piggy saves its larger share")

# 去除撲滿時釋放儲存的分數，撤銷挖牌時收回；下一次結算在所有倍率之後入帳，不算 Combo，也不受王牌貓影響。
func _test_piggy_release() -> void:
	var game := _game(["champion"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var piggy: Card = game.board[Vector2i.ZERO]
	piggy.stamp("piggy")
	game.settle()
	var saved: float = game.ledger.savings[piggy]
	game.score = Rules.DIG_COST
	game.dig(Vector2i.ZERO)
	_check(game.ledger.releases.size() == 1 and is_equal_approx(game.ledger.releases[0].amount, saved) and not game.ledger.savings.has(piggy), "Removal releases the savings")
	_check(game.undo() and game.ledger.releases.is_empty() and is_equal_approx(game.ledger.savings[piggy], saved), "Undo returns the savings")
	game.dig(Vector2i.ZERO)
	game.place(game.hand[0], Vector2i(2, 0))
	game.place(game.hand[0], Vector2i(3, 0))
	var preview: Dictionary = game.preview()
	var release_events: Array = preview.events.filter(func(event): return event.kind == "release")
	_check(release_events.size() == 1 and preview.events.back() == release_events[0], "The release comes after every multiplier")
	_check(is_equal_approx(preview.total, release_events[0].before + saved), "The release adds its savings to the total")
	_check(preview.combo == preview.groups.filter(func(group): return group.scoring).size(), "Releases do not count as combos")
	var before: float = game.score
	game.settle()
	_check(is_equal_approx(game.score, before + preview.total) and game.ledger.releases.is_empty(), "The next settlement credits the release once")
	game.score = game.target()
	game.place(game.hand[0], Vector2i(4, 0))
	game.settle()
	game.advance()
	_check(game.ledger.savings.is_empty() and game.ledger.releases.is_empty(), "A new level starts without savings")

# 金礦每次參與得分累積金錢，影子讓它累積兩次，達上限後停止；從場上去除時立即入帳，撤銷時退回，換關時清空。
func _test_gold() -> void:
	var game := _game()
	game.level = Rules.LEVEL_TARGETS.size()
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var gold: Card = game.board[Vector2i.ZERO]
	gold.material = "gold"
	gold.stamp("shadow")
	var mine: int = Materials.MATERIALS.gold.mine
	var cap: int = Materials.MATERIALS.gold.mine_cap
	game.settle()
	_check(game.ledger.nuggets[gold] == mine * 2, "A shadowed gold mine collects twice")
	game.ledger.nuggets[gold] = cap - 1
	game.place(game.hand[0], Vector2i(-1, 0))
	game.settle()
	_check(game.ledger.nuggets[gold] == cap, "Gold stops at its cap")
	var money: int = game.money
	game.score = Rules.DIG_COST
	game.dig(Vector2i.ZERO)
	_check(game.money == money + cap and not game.ledger.nuggets.has(gold), "Removing a gold mine pays at once")
	_check(game.undo() and game.money == money and game.ledger.nuggets[gold] == cap, "Undo returns the payout")
	game.level = 1
	game.score = game.target()
	game.place(game.hand[0], Vector2i(-2, 0))
	game.settle()
	game.advance()
	_check(game.ledger.nuggets.is_empty(), "A new level starts without gold")

func _game(cats: Array = []) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, cats)
	return game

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
