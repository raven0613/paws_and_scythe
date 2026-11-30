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
var failures := 0

func _init() -> void:
	_test_streaks()
	_test_steadfast()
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
	game.score = Rules.SWAP_COSTS[0]
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	group = game.preview().groups[0]
	_check(group.streak == 1 and group.stood == 0 and group.score == group.original_score, "Swapping within the pair resets only the position streak")

# 守成貓：上次結算的牌型全部保留或升階時，這次結算的總分永久增加；每關第一次結算、上次沒有牌型或牌型被拆散時不成立。
func _test_steadfast() -> void:
	var game := _game(["steadfast"])
	_stray(game, Vector2i.ZERO, FIXTURE_RANK)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK + 3)
	_check(game.cat_state().intact_settlements == 0, "The first settlement of a level has nothing to compare")
	game.settle()
	_stray(game, Vector2i(2, 0), FIXTURE_RANK + 5)
	_check(game.cat_state().intact_settlements == 0, "A settlement without groups gives nothing to keep")
	game.board[Vector2i.RIGHT].rank = FIXTURE_RANK
	game.settle()
	game.board[Vector2i(2, 0)].rank = FIXTURE_RANK
	_check(game.cat_state().intact_settlements == 1, "Upgrading a pair to three keeps it")
	var result: Dictionary = game.preview()
	_check(result.events.any(func(e): return e.source == "steadfast" and e.amount == Catalog.CARDS.steadfast.value), "The bonus counts in this settlement")
	_stray(game, Vector2i(3, 0), FIXTURE_RANK + 5)
	game.settle()
	game.score = Rules.DIG_COST
	game.dig(Vector2i(2, 0))
	_check(game.cat_state().intact_settlements == 1, "Breaking the three loses this settlement")
	game.undo()
	_check(game.cat_state().intact_settlements == 2, "Undo restores the kept groups")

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
	game.score = Rules.DIG_COST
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

# 巧手貓：挖掉不在牌型中的牌時組數沒有減少，Combo 倍率永久增加；撤銷時收回；挖掉牌型中的牌不算。
func _test_handy() -> void:
	var game := _game(["handy"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	_stray(game, Vector2i(2, 0), FIXTURE_RANK + 3)
	game.score = Rules.DIG_COST * Rules.DIGS
	game.dig(Vector2i(2, 0))
	_check(game.cat_state().steady_digs == 1, "Digging a stray card keeps the groups")
	game.undo()
	_check(game.cat_state().steady_digs == 0, "Undo returns the steady dig")
	game.dig(Vector2i(2, 0))
	game.dig(Vector2i.RIGHT)
	_check(game.cat_state().steady_digs == 1, "Breaking a pair does not count")
	game.settle()
	_check(game.cats.totals.steady_digs == 1, "Settling commits the steady digs")

# 拆遷貓：挖牌讓結算過的牌型失效時，依失效前的原始分數累積；參與過的牌本關不再獎勵；撤銷時收回。
func _test_demolition() -> void:
	var game := _game(["demolition"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	game.settle()
	var score: float = game.preview().groups[0].original_score
	game.score = Rules.DIG_COST * Rules.DIGS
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

# 歷練貓：被交換的兩張牌與被挖掉的牌永久加分，撤銷時收回。
func _test_seasoned() -> void:
	var game := _game(["seasoned"])
	_place(game, [Vector2i.ZERO, Vector2i.RIGHT])
	var a: Card = game.board[Vector2i.ZERO]
	var b: Card = game.board[Vector2i.RIGHT]
	var bonus: int = Catalog.CARDS.seasoned.rules.moved_bonus
	game.score = Rules.SWAP_COSTS[0] + Rules.DIG_COST
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	_check(a.bonus == bonus and b.bonus == bonus, "Swapped cards gain the bonus")
	game.dig(Vector2i.ZERO)
	_check(b.bonus == bonus * 2, "A dug card gains the bonus")
	game.undo()
	game.undo()
	_check(a.bonus == 0 and b.bonus == 0, "Undo returns the bonuses")

# 挪移貓：上次結算時不存在、而且有牌換了位置的牌型分數加倍。
func _test_shifter() -> void:
	var game := _game(["shifter"])
	_stray(game, Vector2i.ZERO, FIXTURE_RANK)
	_stray(game, Vector2i.RIGHT, FIXTURE_RANK + 2)
	_stray(game, Vector2i(2, 0), FIXTURE_RANK)
	game.settle()
	game.score = Rules.SWAP_COSTS[0]
	game.swap(Vector2i.RIGHT, Vector2i(2, 0))
	var pair: Dictionary = game.preview().groups[0]
	_check(pair.fresh and pair.moved and is_equal_approx(pair.score, pair.original_score * Catalog.CARDS.shifter.value), "A pair formed by a swap doubles")

func _game(cats: Array) -> RefCounted:
	var game = Run.new()
	game.start(Rules.TEST_SEED, cats)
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
