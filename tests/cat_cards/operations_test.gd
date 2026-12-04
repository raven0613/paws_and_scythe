extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
const Income = preload("res://src/service/cat_cards/cat_income.gd")
var failures := 0

func _init() -> void:
	_test_resources()
	_test_deck_size_cats()
	_test_sacrifice_copy()
	_test_culling()
	_test_locksmith()
	_test_late_bloomer()
	_test_handy()
	_test_demolition()
	_test_seasoned()
	_test_shifter()
	_test_save_point()
	_test_unhurried()
	_test_board_size()
	_test_impatient()
	_test_treasure_dig()
	_test_punctual()
	_test_rule_limits()
	_test_keen_eye()
	_test_deck_growth()
	print("Operation cats: %d failures" % failures)
	quit(1 if failures else 0)

func _test_resources() -> void:
	var board := Boards.line([8, 8])
	var raw := Scoring.evaluate(board, [])
	var state := {"discards_used": 2, "discards_left": Rules.DISCARDS - 2}
	var result := Boards.resolve(board, ["discarding", "frugal", "compact"], state)
	var subtotal: float = (raw.base + state.discards_used * Boards.value("discarding")) * Boards.value("compact")
	_check(result.total == subtotal * (raw.multiplier + state.discards_left * Boards.value("frugal")), "Resource effects apply to the intended stages")
	_check(Modifiers.board_limit(["compact"]) == Rules.BOARD_LIMIT + Catalog.CARDS.compact.rules.capacity_delta, "Capacity modifier comes from cat configuration")
	_check(Modifiers.board_limit([]) == Rules.BOARD_LIMIT, "Ordinary capacity remains the default")

# 精兵貓在整副牌少於標準牌庫時總分加倍；瘦身貓依少掉的張數讓每組得分牌型加分；獻祭貓依本局的永久刪除數加 Combo 倍率。
func _test_deck_size_cats() -> void:
	var board := Boards.pairs(2)
	var raw := Scoring.evaluate(board, [])
	var full := {"missing_cards": 0, "deletions": 0}
	var thin := {"missing_cards": 3, "deletions": 3}
	_check(Resolver.resolve(raw, board, ["elite"], full).total == raw.total, "A full deck keeps the total")
	_check(is_equal_approx(Resolver.resolve(raw, board, ["elite"], thin).total, raw.total * Catalog.CARDS.elite.value), "A thinner deck doubles the total")
	var slim: float = Catalog.CARDS.slim.value * thin.missing_cards
	_check(is_equal_approx(Resolver.resolve(raw, board, ["slim"], thin).total, (raw.base + slim * raw.combo) * raw.multiplier), "Each scoring group gains per missing card")
	var sacrifice: float = Catalog.CARDS.sacrifice.value * thin.deletions
	_check(is_equal_approx(Resolver.resolve(raw, board, ["sacrifice"], thin).total, raw.base * (raw.multiplier + sacrifice)), "Deletions raise the combo multiplier")

# Copy Cat 連續變成獻祭貓時，永久刪除從第一次變成它的那一關接著計算。
func _test_sacrifice_copy() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["sacrifice", "copy"])
	game.deck.delete(game.deck.draw_pile.back())
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.advance()
	game.deck.delete(game.deck.draw_pile.back())
	var state: Dictionary = game.cat_state()
	_check(state.deletions == 2 and state.copied_deletions == 2, "A Copy Cat that stays the same keeps counting deletions")

# 淘汰貓：每關第一次挖牌在確認後永久刪除挖掉的牌，撤銷時資格還原；第二次挖牌照常進入棄牌堆。
func _test_culling() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["culling"])
	game.level = Rules.LEVEL_TARGETS.size()
	for x in 3:
		game.place(game.hand[0], Vector2i(x, 0))
	var first: Card = game.board[Vector2i.ZERO]
	_check(game.dig_deletes() and game.dig(Vector2i.ZERO) and not game.dig_deletes(), "Only the first dig deletes")
	_check(game.undo() and game.dig_deletes(), "Undo returns the first dig")
	game.dig(Vector2i.ZERO)
	var second: Card = game.board[Vector2i.RIGHT]
	game.dig(Vector2i.RIGHT)
	game.settle()
	_check(not game.deck.cards.has(first) and game.deck.discard_pile.has(second), "The first dug card leaves the deck")
	_check(not game.dig_deletes(), "Later digs in the level keep the card")

# 鎖匠貓：牌型中每張鎖鏈牌讓該組倍率增加。
func _test_locksmith() -> void:
	var board := Boards.line([8, 8, 8])
	board[Vector2i.ZERO].material = "chain"
	board[Vector2i.RIGHT].material = "chain"
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["locksmith"], {})
	_check(is_equal_approx(result.groups[0].score, raw.groups[0].score * (1 + Catalog.CARDS.locksmith.value * 2)), "Each locked card raises the group")

# 晚成貓：前三次結算總分減半，之後的結算加乘；上下舖的效益只放大超過 1 的部分，小於 1 時扣掉的部分除以效益。
func _test_late_bloomer() -> void:
	var card: Dictionary = Catalog.CARDS.late_bloomer
	var board := Boards.line([8, 8])
	var raw := Scoring.evaluate(board, [])
	for settled in Rules.SETTLEMENTS:
		var factor: float = card.early if settled < card.turns else card.late
		_check(is_equal_approx(Resolver.resolve(raw, board, ["late_bloomer"], {"settlements": settled}).total, raw.total * factor), "Phase %d uses its factor" % settled)
	_check(is_equal_approx(Effects.boost("multiply", 0.5, 2.0), 0.75) and is_equal_approx(Effects.boost("multiply", 0.5, 0.5), 0.0), "Penalties shrink with doubled potency and grow with halved potency")
	_check(is_equal_approx(Effects.boost("multiply", 2.5, 2.0), 4.0) and is_equal_approx(Effects.boost("multiply", 2.5, 0.5), 1.75), "Bonuses scale the part above one")

# 巧手貓：挖掉結算過的得分牌型中的牌、挖完後組數沒有減少時，本次結算的 Combo 倍率增加；撤銷時收回，結算後歸零；
# 挖掉不在結算過的牌型中的牌與讓組數減少的挖牌不算。
func _test_handy() -> void:
	var game := Boards.game(["handy"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)])
	Boards.stray(game, Vector2i(3, 0), Boards.FIXTURE_RANK + 3)
	game.settle()
	game.dig(Vector2i(3, 0))
	_check(game.cat_state().steady_digs == 0, "A card outside the settled groups does not count")
	game.dig(Vector2i(2, 0))
	_check(game.cat_state().steady_digs == 1, "Trimming a settled three to a pair counts")
	game.undo()
	_check(game.cat_state().steady_digs == 0, "Undo returns the dig")
	game.dig(Vector2i(2, 0))
	var value: float = Catalog.CARDS.handy.value
	_check(game.preview().events.any(func(e): return e.source == "handy" and e.target == "multiplier" and e.amount == value), "The dig raises this settlement's combo multiplier")
	Boards.stray(game, Vector2i(0, 1), Boards.FIXTURE_RANK + 3)
	game.settle()
	_check(game.cat_state().steady_digs == 0, "The count resets after the settlement")
	game.dig(Vector2i.RIGHT)
	_check(game.cat_state().steady_digs == 0, "Breaking the settled pair does not count")

# 拆遷貓：挖牌讓結算過的牌型失效時，依失效前的原始分數累積；參與過的牌本關不再獎勵；撤銷時收回。
func _test_demolition() -> void:
	var game := Boards.game(["demolition"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	var score: float = game.preview().groups[0].original_score
	game.dig(Vector2i.RIGHT)
	_check(is_equal_approx(game.cat_state().razed_score, score), "Breaking a settled group records its score")
	game.undo()
	_check(game.cat_state().razed_score == 0 and game.razed_cards.is_empty(), "Undo returns the reward")
	var kept: Card = game.board[Vector2i.ZERO]
	game.dig(Vector2i.RIGHT)
	Boards.stray(game, Vector2i.LEFT, 13)
	game.settle()
	_check(is_equal_approx(game.cats.totals.razed_score, score) and game.razed_cards.has(kept), "Settling commits the reward and marks the cards")
	var result: Dictionary = game.preview()
	_check(result.events.any(func(e): return e.source == "demolition" and is_equal_approx(e.amount, score * Catalog.CARDS.demolition.value)), "The reward adds to the total")

# 歷練貓：過關時，場上本關交換過、也在牌型中得分過的牌永久加分，交換與得分的先後不拘；
# 撤銷的交換、只交換或只得分的牌，以及過關時不在場上的牌不加分。
func _test_seasoned() -> void:
	var game := Boards.game(["seasoned"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	Boards.stray(game, Vector2i(2, 0), Boards.FIXTURE_RANK + 3)
	Boards.stray(game, Vector2i(3, 0), Boards.FIXTURE_RANK)
	Boards.stray(game, Vector2i(0, 1), Boards.FIXTURE_RANK - 3)
	var a: Card = game.board[Vector2i.ZERO]
	var b: Card = game.board[Vector2i.RIGHT]
	var c: Card = game.board[Vector2i(2, 0)]
	var d: Card = game.board[Vector2i(3, 0)]
	var e: Card = game.board[Vector2i(0, 1)]
	game.settle()
	game.swap(Vector2i(2, 0), Vector2i(3, 0))
	game.swap(Vector2i.ZERO, Vector2i(0, 1))
	game.undo()
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	Boards.stray(game, Vector2i(1, 1), Boards.FIXTURE_RANK + 4)
	game.settle()
	_check(game.swapped.has(c) and game.swapped.has(d) and not game.swapped.has(e), "Confirmed swaps record both cards and undone swaps record none")
	_check(a.bonus == 0, "Swaps grant nothing before the level clears")
	Boards.stray(game, Vector2i(-1, 0), Boards.FIXTURE_RANK - 4)
	Boards.clear(game)
	var bonus: int = Catalog.CARDS.seasoned.rules.swapped_bonus
	_check(a.bonus == bonus and b.bonus == bonus, "Cards that scored before their swap gain the bonus")
	_check(d.bonus == bonus, "A card that scored after its swap gains the bonus")
	_check(c.bonus == 0 and e.bonus == 0, "Cards that only swapped or only scored gain nothing")
	_check(game.clear_growth.cats == [{"id": "seasoned", "amount": bonus}] and game.clear_growth.cards.size() == 3, "The clear lists the cat and every trained card")
	game = Boards.game(["seasoned"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var kept: Card = game.board[Vector2i.ZERO]
	var dug: Card = game.board[Vector2i.RIGHT]
	game.settle()
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	game.dig(Vector2i.ZERO)
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK + 3)
	Boards.clear(game)
	_check(kept.bonus == bonus and dug.bonus == 0, "A trained card that left the board gains nothing")

# 挪移貓：上次結算時不存在、而且有牌換了位置的牌型分數加倍。
func _test_shifter() -> void:
	var game := Boards.game(["shifter"])
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	Boards.stray(game, Vector2i.RIGHT, Boards.FIXTURE_RANK + 2)
	Boards.stray(game, Vector2i(2, 0), Boards.FIXTURE_RANK)
	game.settle()
	game.swap(Vector2i.RIGHT, Vector2i(2, 0))
	var pair: Dictionary = game.preview().groups[0]
	_check(pair.fresh and pair.moved and is_equal_approx(pair.score, pair.original_score * Catalog.CARDS.shifter.value), "A pair formed by a swap doubles")

# 存檔貓：記下本關第 2 次結算的得分，之後每次結算在所有倍率之後加上該分數 x value。
func _test_save_point() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	var recorded := 1000.0
	var solo: float = Boards.value("solo")
	_check(is_equal_approx(Boards.total(board, ["save_point", "solo"], {"recorded_score": recorded}), raw.total * solo + recorded * Boards.value("save_point")), "The record is added after every multiplier")
	_check(Boards.total(board, ["save_point"], {"recorded_score": 0.0}) == raw.total, "Nothing is added before the second settlement")
	var game := Boards.game(["save_point"])
	for cell in [Vector2i.ZERO, Vector2i.RIGHT]:
		Boards.stray(game, cell, Boards.FIXTURE_RANK)
		game.settle()
	var second: float = game.level_records.second_score
	Boards.stray(game, Vector2i(2, 0), Boards.FIXTURE_RANK)
	var before: Dictionary = Boards.Resolver.resolve(game._evaluate(game.board), game.board, [], game.cat_state())
	_check(second > 0.0 and is_equal_approx(game.preview().total, before.total + second * Boards.value("save_point")), "The second settlement is recorded and added later")

# 從容貓：本關每次尚未使用的結算機會，不含本次，Combo 倍率加一次。
func _test_unhurried() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	var left := Rules.SETTLEMENTS - 1
	_check(is_equal_approx(Boards.total(board, ["unhurried"], {"turns_after": left}), raw.base * (raw.multiplier + left * Boards.value("unhurried"))), "Remaining settlements raise the combo multiplier")
	var game := Boards.game([])
	_check(game.cat_state().turns_after == Rules.SETTLEMENTS - 1, "The current settlement is excluded")

# 熱鬧貓與清爽貓依場上的牌數，紙箱也算。
func _test_board_size() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	_check(is_equal_approx(Boards.total(board, ["sparse"]), raw.total * Boards.value("sparse")) and Boards.total(board, ["crowded"]) == raw.total, "A small board is sparse")
	for index in Catalog.CARDS.crowded.minimum - board.size():
		board[Vector2i(index * 2, 9)] = Card.new(2 + index % 12, index % Rules.SUITS.size())
	raw = Scoring.evaluate(board, [])
	_check(is_equal_approx(Boards.total(board, ["crowded"]), raw.total * Boards.value("crowded")) and Boards.total(board, ["sparse"]) == raw.total, "A full board is crowded")

# 急性子貓：每關結算次數減少，最少一次；Copy Cat 變成急性子貓時再減一次。
func _test_impatient() -> void:
	var delta: int = Catalog.CARDS.impatient.rules.settlement_delta
	_check(Modifiers.settlement_limit(["impatient"]) == Rules.SETTLEMENTS + delta, "The settlement count drops")
	_check(Modifiers.settlement_limit(["impatient", "copy"], {"copy": "impatient"}) == maxi(1, Rules.SETTLEMENTS + delta * 2), "Copy Cat drops it again")
	var game := Boards.game(["impatient"])
	_check(game.turns_left == Rules.SETTLEMENTS + delta, "Each level starts with fewer settlements")

# 挖寶貓：每次挖牌得到一個錢袋，撤銷時收回；結算時每袋兌現 bag_min～bag_max 並扣耐久，耐久用完時消失；待兌現的錢袋不超過耐久。
func _test_treasure_dig() -> void:
	var rules: Dictionary = Catalog.CARDS.treasure_dig.rules
	var game := Boards.game(["treasure_dig"])
	Boards.place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)])
	_check(game.dig(Vector2i(2, 0)) and game.history.back().bags == ["treasure_dig"], "A dig earns a bag")
	_check(game.undo() and game.cat_state().bags == 0, "Undo takes the bag back")
	game.dig_cells([Vector2i.RIGHT, Vector2i(2, 0)])
	var money: int = game.money
	game.settle()
	var earned: int = game.money - money
	_check(earned >= rules.bag_min * 2 and earned <= rules.bag_max * 2 and game.cats.charges.treasure_dig == rules.charges - 2, "Settling cashes both bags and spends durability")
	game.cats.charges.treasure_dig = 1
	Boards.place(game, [Vector2i.RIGHT, Vector2i(2, 0)])
	game.dig_cells([Vector2i.RIGHT, Vector2i(2, 0)])
	_check(game.cat_state().bags == 1, "Pending bags stop at the remaining durability")
	game.settle()
	_check(game.cat_upkeep.expired == ["treasure_dig"] and game.cats.ids.is_empty(), "The cat leaves when its durability runs out")

# 準時貓：過關時每次剩下的結算機會給錢，列入過關獎勵的貓牌列。
func _test_punctual() -> void:
	var rules: Dictionary = Catalog.CARDS.punctual.rules
	_check(Income.clear(["punctual"], {}, {"groups": []}, {}, {}, 2, {}, 1) == [{"id": "punctual", "amount": 2 * rules.punctual}], "Remaining settlements pay")
	var game = Boards.Run.new()
	game.start(Rules.TEST_SEED, ["punctual"])
	Boards.Empty.clear(game)
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	game.score = game.target()
	game.settle()
	var row: Array = game.reward.entries.filter(func(entry: Dictionary): return entry.kind == "cat")
	_check(row.size() == 1 and row[0].detail == "punctual" and row[0].amount == game.turns_left * rules.punctual, "The reward lists the cat row")

# 勤勞貓、千手貓與擴建貓修改額度、棄牌次數、手牌上限與容量；Copy Cat 再修改一次。
func _test_rule_limits() -> void:
	var game := Boards.game(["diligent", "many_hands", "extension"])
	var rules: Dictionary = Catalog.CARDS.many_hands.rules
	_check(game.swaps_left() == Rules.SWAPS + Catalog.CARDS.diligent.rules.swap_delta and game.digs_left() == Rules.DIGS + Catalog.CARDS.diligent.rules.dig_delta, "Swap and dig quotas grow")
	_check(game.hand_limit == Rules.HAND_LIMIT + rules.hand_delta and game.hand.size() == game.hand_limit and game.discards_left == Rules.DISCARDS + rules.discard_delta, "The hand limit and discards grow")
	_check(game.board_limit() == Rules.BOARD_LIMIT + Catalog.CARDS.extension.rules.capacity_delta, "Capacity grows")
	_check(Modifiers.hand_limit(["many_hands", "copy"], {"copy": "many_hands"}) == mini(Rules.MAX_HAND_LIMIT, Rules.HAND_LIMIT + rules.hand_delta * 2), "Copy Cat grows the hand limit again")

# 眼尖貓：每關開局從抽牌堆頂端往下，先抽最多 marked_draw 張有材質或印章的牌，算在手牌上限內。
func _test_keen_eye() -> void:
	var game = Boards.Run.new()
	game.start(Rules.TEST_SEED, ["keen_eye"])
	Boards.Empty.clear(game)
	for card in game.deck.cards.slice(0, 3):
		card.material = "frame"
	Boards.stray(game, Vector2i.ZERO, Boards.FIXTURE_RANK)
	game.score = game.target()
	game.settle()
	game.advance()
	var limit: int = Catalog.CARDS.keen_eye.rules.marked_draw
	var marked: Array = game.hand.filter(func(card: Card): return card.material == "frame")
	_check(marked.size() >= limit and game.hand.size() == game.hand_limit, "Marked cards are drawn first within the hand limit")
	_check(game.cat_openings == [{"id": "keen_eye", "kind": "drawn", "count": limit, "card": game.hand[0]}], "The opening lists the early draws")
	_check(marked.has(game.hand[0]), "The opening points at the first early draw")

# 整副牌會因產生的牌變多：獻祭貓讀取另外記下的永久刪除數，瘦身貓與精兵貓只在整副牌少於標準牌庫時生效。
func _test_deck_growth() -> void:
	var game := Boards.game(["sacrifice", "slim"])
	var created: Card = game.deck.create(2, 0)
	_check(created.id >= Rules.DECK_SIZE and game.deck.cards.size() == Rules.DECK_SIZE + 1, "New cards join the deck with fresh ids")
	game.deck.delete(game.deck.cards[0])
	var state: Dictionary = game.cat_state()
	_check(state.deletions == 1 and state.missing_cards == 0, "Deletions are counted even when the deck is full size")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
