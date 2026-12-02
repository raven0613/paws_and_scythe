extends SceneTree

const Shapes = preload("res://src/service/level_preset/preset_shapes.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Recipes = preload("res://src/configs/level_preset/preset_recipe_catalog.gd")
const Fill = preload("res://src/service/level_preset/preset_fill.gd")
const Planner = preload("res://src/service/level_preset/preset_planner.gd")
const Deck = preload("res://src/service/gameplay/deck.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
var failures := 0

func _init() -> void:
	_test_recipes()
	_test_applicability()
	_test_modified_deck()
	_test_cells()
	_test_hand_play()
	_test_fallback()
	print("Preset fill: %d failures" % failures)
	quit(1 if failures else 0)

func _shape(id: String) -> Array[Vector2i]:
	return Shapes.center(Shapes.orient(ShapeCatalog.SHAPES[id].cells, 0))

func _fill(recipe: String, shape: Array[Vector2i], pool: Array) -> Dictionary:
	var conditions := Fill.checks(Recipes.RECIPES[recipe], Shapes.lines(shape), shape, shape)
	return Fill.fill(shape, conditions, pool, Rules.EXTENDED_MIN)

func _pool(seed_value: int) -> Array:
	var deck = Deck.new()
	deck.rng.seed = seed_value
	deck.build()
	deck.shuffle_all()
	return deck.draw_pile

# 各種半成品在適合的形狀上成立各自的條件，預放牌彼此沒有牌型。
func _test_recipes() -> void:
	for sample in Rules.TEST_SAMPLES:
		var pool := _pool(Rules.TEST_SEED + sample)
		var row := _shape("row")
		var straight := _fill("straight", row, pool)
		_check(_distinct_run(straight.values()) and _plain(straight), "A straight draw holds four ranks of one run")
		var flush := _fill("flush", row, pool)
		_check(flush.values().all(func(card): return card.suit == flush[row[0]].suit) and _plain(flush), "A flush draw shares one suit")
		var suited := _fill("straight_flush", _shape("gap_row"), pool)
		_check(_distinct_run(suited.values()) and suited.values().all(func(card): return card.suit == suited.values()[0].suit), "A straight flush draw is both")
		var square := _shape("square")
		var checker := _fill("alternating", square, pool)
		_check(checker[square[0]].is_red() == checker[square[3]].is_red() and checker[square[0]].is_red() != checker[square[1]].is_red() \
			and checker[square[1]].is_red() == checker[square[2]].is_red() and _plain(checker), "Red and black alternate like a checkerboard")
		var cross := _shape("hollow_cross")
		var gapped := _fill("gapped_three", cross, pool)
		var up: Card = gapped[Vector2i.UP]
		var left: Card = gapped[Vector2i.LEFT]
		_check(up.rank == gapped[Vector2i.DOWN].rank and left.rank == gapped[Vector2i.RIGHT].rank and _plain(gapped), "Cards across each gap share a rank")
	var spaced := _shape("spaced_row")
	var pairs := Fill.checks(Recipes.RECIPES.gapped_three, Shapes.lines(spaced), spaced, spaced)
	_check(pairs.size() == 2 and pairs[0].cells == [spaced[0], spaced[1]] and pairs[1].cells == [spaced[2], spaced[3]], "Gap pairs never share a card")

# 順子與同花需要三張以上的線；形狀沒有符合的線時這一種不成立，斜對角只放散牌。
func _test_applicability() -> void:
	var square := _shape("square")
	_check(Fill.checks(Recipes.RECIPES.straight, Shapes.lines(square), square, square).is_empty(), "Two-card lines take no straight draw")
	var tee := _shape("tee")
	_check(not Fill.checks(Recipes.RECIPES.flush, Shapes.lines(tee), tee, tee).is_empty(), "A three-card line takes a flush draw")
	var diagonal := _shape("diagonal")
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	var plan := Planner.plan(diagonal, {}, _pool(Rules.TEST_SEED), diagonal.size(), rng, Rules.EXTENDED_MIN)
	_check(plan.recipe == Recipes.SCATTER and plan.cards.size() == diagonal.size(), "A diagonal holds scattered cards")

# 依實際的牌池挑牌：刪掉的點數不會出現，湊不出來時換下一種。
func _test_modified_deck() -> void:
	var pool := _pool(Rules.TEST_SEED).filter(func(card): return card.rank in [1, 7, 13])
	_check(_fill("straight", _shape("row"), pool).is_empty(), "Missing ranks leave no straight draw")
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	var row := _shape("row")
	var plan := Planner.plan(row, {}, pool, row.size(), rng, Rules.EXTENDED_MIN)
	_check(plan.recipe != "straight" and plan.recipe != "straight_flush" and plan.cards.size() == row.size(), "Another recipe fills the row")
	_check(plan.cards.values().all(func(card): return pool.has(card)), "Every preset comes from the pile")

# 錨牌佔住的格子不放牌，張數依形狀順序截到 count。
func _test_cells() -> void:
	var row := _shape("row")
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	var anchored := {row[1]: Card.new(5, 0)}
	var plan := Planner.plan(row, anchored, _pool(Rules.TEST_SEED), row.size(), rng, Rules.EXTENDED_MIN)
	_check(plan.cards.keys() == [row[0], row[2], row[3]], "An anchored cell gets no preset")
	plan = Planner.plan(row, {}, _pool(Rules.TEST_SEED), 2, rng, Rules.EXTENDED_MIN)
	_check(plan.cards.keys() == [row[0], row[1]], "The count cuts the shape in order")
	_check(Planner.plan(row, {}, _pool(Rules.TEST_SEED), 0, rng, Rules.EXTENDED_MIN).cards.is_empty(), "No room places nothing")

# 黑洞、空降與描圖紙在其他牌足夠時不預放，不夠時才補上。
func _test_hand_play() -> void:
	var pool := _pool(Rules.TEST_SEED)
	for index in pool.size() - 2:
		pool[index].set_material("tracing")
	var square := _shape("square")
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	var two := Planner.plan(square, {}, pool, 2, rng, Rules.EXTENDED_MIN)
	_check(not two.cards.values().any(Planner.hand_play), "Other cards fill the shape first")
	var four := Planner.plan(square, {}, pool, square.size(), rng, Rules.EXTENDED_MIN)
	_check(four.cards.size() == square.size() and four.cards.values().any(Planner.hand_play), "Hand-play cards fill in when the others run short")
	var hole := Card.new(4, 0)
	hole.stamp("black_hole")
	var drop := Card.new(4, 1)
	drop.stamp("airdrop")
	_check(Planner.hand_play(hole) and Planner.hand_play(drop) and not Planner.hand_play(Card.new(4, 2)), "Black holes and airdrops play from the hand")

# 散牌也湊不出來時隨機放牌，此時預放牌可以成牌型。
func _test_fallback() -> void:
	var sevens: Array = []
	for suit in Rules.SUITS.size():
		sevens.append(Card.new(7, suit))
	var row := _shape("row")
	var rng := RandomNumberGenerator.new()
	rng.seed = Rules.TEST_SEED
	var plan := Planner.plan(row, {}, sevens, row.size(), rng, Rules.EXTENDED_MIN)
	_check(plan.recipe == Recipes.RANDOM and plan.cards.size() == row.size(), "Unavoidable pairs fall back to random cards")

func _distinct_run(cards: Array) -> bool:
	return Fill._in_run(cards) and cards.size() == 4

func _plain(cards: Dictionary) -> bool:
	return cards.size() == 4 and Scoring.evaluate(cards, []).groups.is_empty()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
