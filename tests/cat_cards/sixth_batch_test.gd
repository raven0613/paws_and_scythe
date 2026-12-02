extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
# 測試盤面上的牌統一改成這個點數，讓相鄰的牌組成同點數牌型。
const FIXTURE_RANK = 8
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_streaks()
	_test_steadfast()
	_test_steadfast_held()
	_test_aging()
	_test_locksmith()
	_test_late_bloomer()
	_test_handy()
	_test_demolition()
	_test_seasoned()
	_test_shifter()
	print("Sixth cat batch: %d failures" % failures)
	quit(1 if failures else 0)

# 同一組牌型的連續次數：得分一次加一；紮根貓依同一位置的連續次數加分，換位置時歸零。
func _test_streaks() -> void:
	var game := _game(["rooted"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	_stray(game, Vector2i.LEFT, 13)
	var group: Dictionary = game.preview().groups[0]
	_check(group.streak == 1 and group.stood == 1, "A settled pair keeps its streaks")
	_check(is_equal_approx(group.score, group.original_score + Catalog.CARDS.rooted.value), "The rooted bonus follows the position streak")
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	group = game.preview().groups[0]
	_check(group.streak == 1 and group.stood == 0 and group.score == group.original_score, "Swapping within the pair resets only the position streak")

# 守成貓：本關有牌型得分、每次結算都保留或升階上次結算的牌型時，過關後總分永久增加，之後的結算都加上；
# 拆散過結算的牌型或整關沒有得分牌型時不成立。
func _test_steadfast() -> void:
	var value: float = Catalog.CARDS.steadfast.value
	var game := _game(["steadfast"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	_stray(game, Vector2i(2, 0), FIXTURE_RANK)
	game.settle()
	_check(game.memory.clean(), "Upgrading a settled pair to three keeps the level clean")
	_stray(game, Vector2i(3, 0), FIXTURE_RANK + 5)
	_check(not game.preview().events.any(func(e): return e.source == "steadfast"), "The clearing settlement comes before the growth")
	_clear(game)
	_check(game.cat_state().clean_levels == 1 and game.clear_growth.cats == [{"id": "steadfast", "amount": value}], "A clean level grows once")
	_check(game.preview().events.any(func(e): return e.source == "steadfast" and e.amount == value), "Later settlements add the growth")
	game = _game(["steadfast"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	game.dig(Vector2i.RIGHT)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK + 5)
	game.settle()
	_stray(game, Vector2i(2, 0), FIXTURE_RANK + 3)
	_clear(game)
	_check(game.memory.broken and game.cat_state().clean_levels == 0 and game.clear_growth.cats.is_empty(), "Breaking a settled pair spoils the level")
	game = _game(["steadfast"])
	_stray(game, Vector2i.ZERO, FIXTURE_RANK)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK + 5)
	_clear(game)
	_check(game.cat_state().clean_levels == 0, "A level without scoring groups gives nothing")

# 守成貓只計算取得之後的過關：取得前的乾淨關卡照樣記入整局累積，但不算進守成貓；賣掉再取得時重新起算。
func _test_steadfast_held() -> void:
	var game := _game([])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	_clear(game)
	_check(game.cats.totals.clean_levels == 1 and game.clear_growth.cats.is_empty(), "Clean levels count without the cat")
	game.cats.add("steadfast")
	_check(game.cat_state().clean_levels == 0, "Levels before taking the cat do not count")
	game.cats.accrue({"clean_levels": 2})
	game.cats.remove("steadfast")
	game.cats.add("steadfast")
	_check(game.cat_state().clean_levels == 0, "Taking the cat again starts over")

# 老樹貓：得分牌型每連續得分一次，原始分數 x1.5，上下舖依排別調整倍數；牌型被破壞後從頭計算。
func _test_aging() -> void:
	var game := _game(["old_tree"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var base: float = game.preview().groups[0].original_score
	game.settle()
	_stray(game, Vector2i.LEFT, 13)
	game.settle()
	var aging: float = Catalog.CARDS.old_tree.value
	_check(is_equal_approx(game.preview().groups[0].original_score, base * aging * aging), "Two settlements compound the score")
	game.dig(Vector2i.RIGHT)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK)
	_check(game.preview().groups.all(func(g): return g.aging == 1.0), "A broken group starts over")
	var rows: Dictionary = Catalog.CARDS.bunk.rules.row_potency
	_check(is_equal_approx(Modifiers.aging(["old_tree", "bunk"]), Effects.boost("multiply", aging, rows.upper)), "The upper row raises the aging step")
	_check(is_equal_approx(Modifiers.aging(["bunk", "old_tree"]), Effects.boost("multiply", aging, rows.lower)), "The lower row lowers the aging step")

# 鎖匠貓：牌型中每張鎖鏈牌讓該組倍率增加。
func _test_locksmith() -> void:
	var board := _line([8, 8, 8])
	board[Vector2i.ZERO].material = "chain"
	board[Vector2i.RIGHT].material = "chain"
	var raw := Scoring.evaluate(board, [])
	var result := Resolver.resolve(raw, board, ["locksmith"], {})
	_check(is_equal_approx(result.groups[0].score, raw.groups[0].score * (1 + Catalog.CARDS.locksmith.value * 2)), "Each locked card raises the group")

# 晚成貓：前三次結算總分減半，之後的結算加乘；上下舖的效益只放大超過 1 的部分，小於 1 時扣掉的部分除以效益。
func _test_late_bloomer() -> void:
	var card: Dictionary = Catalog.CARDS.late_bloomer
	var board := _line([8, 8])
	var raw := Scoring.evaluate(board, [])
	for settled in Rules.SETTLEMENTS:
		var factor: float = card.early if settled < card.turns else card.late
		_check(is_equal_approx(Resolver.resolve(raw, board, ["late_bloomer"], {"settlements": settled}).total, raw.total * factor), "Phase %d uses its factor" % settled)
	_check(is_equal_approx(Effects.boost("multiply", 0.5, 2.0), 0.75) and is_equal_approx(Effects.boost("multiply", 0.5, 0.5), 0.0), "Penalties shrink with doubled potency and grow with halved potency")
	_check(is_equal_approx(Effects.boost("multiply", 2.5, 2.0), 4.0) and is_equal_approx(Effects.boost("multiply", 2.5, 0.5), 1.75), "Bonuses scale the part above one")

# 巧手貓：挖掉結算過的得分牌型中的牌、挖完後組數沒有減少時，本次結算的 Combo 倍率增加；撤銷時收回，結算後歸零；
# 挖掉不在結算過的牌型中的牌與讓組數減少的挖牌不算。
func _test_handy() -> void:
	var game := _game(["handy"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)])
	_stray(game, Vector2i(3, 0), FIXTURE_RANK + 3)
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
	_stray(game, Vector2i(0, 1), FIXTURE_RANK + 3)
	game.settle()
	_check(game.cat_state().steady_digs == 0, "The count resets after the settlement")
	game.dig(Vector2i.RIGHT)
	_check(game.cat_state().steady_digs == 0, "Breaking the settled pair does not count")

# 拆遷貓：挖牌讓結算過的牌型失效時，依失效前的原始分數累積；參與過的牌本關不再獎勵；撤銷時收回。
func _test_demolition() -> void:
	var game := _game(["demolition"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	var score: float = game.preview().groups[0].original_score
	game.dig(Vector2i.RIGHT)
	_check(is_equal_approx(game.cat_state().razed_score, score), "Breaking a settled group records its score")
	game.undo()
	_check(game.cat_state().razed_score == 0 and game.razed_cards.is_empty(), "Undo returns the reward")
	var kept: Card = game.board[Vector2i.ZERO]
	game.dig(Vector2i.RIGHT)
	_stray(game, Vector2i.LEFT, 13)
	game.settle()
	_check(is_equal_approx(game.cats.totals.razed_score, score) and game.razed_cards.has(kept), "Settling commits the reward and marks the cards")
	var result: Dictionary = game.preview()
	_check(result.events.any(func(e): return e.source == "demolition" and is_equal_approx(e.amount, score * Catalog.CARDS.demolition.value)), "The reward adds to the total")

# 歷練貓：過關時，場上本關交換過、也在牌型中得分過的牌永久加分，交換與得分的先後不拘；
# 撤銷的交換、只交換或只得分的牌，以及過關時不在場上的牌不加分。
func _test_seasoned() -> void:
	var game := _game(["seasoned"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	_stray(game, Vector2i(2, 0), FIXTURE_RANK + 3)
	_stray(game, Vector2i(3, 0), FIXTURE_RANK)
	_stray(game, Vector2i(0, 1), FIXTURE_RANK - 3)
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
	_stray(game, Vector2i(1, 1), FIXTURE_RANK + 4)
	game.settle()
	_check(game.swapped.has(c) and game.swapped.has(d) and not game.swapped.has(e), "Confirmed swaps record both cards and undone swaps record none")
	_check(a.bonus == 0, "Swaps grant nothing before the level clears")
	_stray(game, Vector2i(-1, 0), FIXTURE_RANK - 4)
	_clear(game)
	var bonus: int = Catalog.CARDS.seasoned.rules.swapped_bonus
	_check(a.bonus == bonus and b.bonus == bonus, "Cards that scored before their swap gain the bonus")
	_check(d.bonus == bonus, "A card that scored after its swap gains the bonus")
	_check(c.bonus == 0 and e.bonus == 0, "Cards that only swapped or only scored gain nothing")
	_check(game.clear_growth.cats == [{"id": "seasoned", "amount": bonus}] and game.clear_growth.cards.size() == 3, "The clear lists the cat and every trained card")
	game = _game(["seasoned"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var kept: Card = game.board[Vector2i.ZERO]
	var dug: Card = game.board[Vector2i.RIGHT]
	game.settle()
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	game.dig(Vector2i.ZERO)
	_stray(game, Vector2i.ZERO, FIXTURE_RANK + 3)
	_clear(game)
	_check(kept.bonus == bonus and dug.bonus == 0, "A trained card that left the board gains nothing")

# 挪移貓：上次結算時不存在、而且有牌換了位置的牌型分數加倍。
func _test_shifter() -> void:
	var game := _game(["shifter"])
	_stray(game, Vector2i.ZERO, FIXTURE_RANK)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK + 2)
	_stray(game, Vector2i(2, 0), FIXTURE_RANK)
	game.settle()
	game.swap(Vector2i.RIGHT, Vector2i(2, 0))
	var pair: Dictionary = game.preview().groups[0]
	_check(pair.fresh and pair.moved and is_equal_approx(pair.score, pair.original_score * Catalog.CARDS.shifter.value), "A pair formed by a swap doubles")

# 把分數補到目標後結算，讓這次結算過關。
func _clear(game: RefCounted) -> void:
	game.score = game.target()
	game.settle()

func _game(cats: Array) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, cats)
	Empty.clear(game)
	game.level = Rules.LEVEL_TARGETS.size()
	return game

func _place(game: RefCounted, cells: Array) -> void:
	for cell in cells:
		game.place(game.hand[0], cell)
	for cell in cells:
		game.board[cell].rank = FIXTURE_RANK

# 放下一張手牌並改成指定點數。
func _stray(game: RefCounted, cell: Vector2i, rank_value: int) -> void:
	game.place(game.hand[0], cell)
	game.board[cell].rank = rank_value

func _line(ranks: Array) -> Dictionary:
	var board := {}
	for x in ranks.size():
		board[Vector2i(x, 0)] = Card.new(ranks[x], x % Rules.SUITS.size())
	return board

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
