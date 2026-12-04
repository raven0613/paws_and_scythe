extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Recipes = preload("res://src/configs/level_preset/preset_recipe_catalog.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const BoardRules = preload("res://src/service/board/board_rules.gd")
var failures := 0

func _init() -> void:
	_test_level_start()
	_test_first_play()
	_test_schedule()
	_test_anchors()
	print("Preset run: %d failures" % failures)
	quit(1 if failures else 0)

# 每關開始時預放牌從抽牌堆放上本關形狀，手牌照常抽滿；預放牌不算出牌，彼此沒有牌型，起始格收起。
func _test_level_start() -> void:
	for sample in Rules.TEST_SAMPLES:
		var game = Run.new()
		game.start(Rules.TEST_SEED + sample)
		var cells: Array = game.layouts[0].cells
		_check(game.presets.map(func(card): return game.board.find_key(card)) == cells and game.board.size() == cells.size(), "Presets fill the level's shape")
		_check(game.hand.size() == Rules.HAND_LIMIT and game.played.is_empty(), "The hand fills and presets are not played")
		_check(game.deck.draw_pile.size() + game.hand.size() + game.board.size() == game.deck.cards.size(), "Presets come out of the draw pile")
		_check(str(game.last_draw.slice(0, cells.size()).map(func(entry): return entry.get("cell"))) == str(cells), "Presets deal first onto their cells")
		_check(game.preset_recipe == Recipes.RANDOM or game.preview().groups.is_empty(), "Presets form no hand among themselves")
		_check(not game.start_open() and not game.can_settle() and game.preview().high_cards.is_empty(), "Presets close the start cell and score no high card")

# 從預放牌旁開始放牌；結算後各得分牌型的達成次數加一次，整局累積。
func _test_first_play() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	var occupied: Array[Vector2i] = []
	occupied.assign(game.board.keys())
	var spots := BoardRules.get_placements(occupied)
	_check(spots.all(func(cell): return game.can_place(game.hand[0], cell)), "Cards go beside the presets")
	game.place(game.hand[0], spots[0])
	var expected := {}
	for group in game.preview().groups:
		expected[group.kind] = expected.get(group.kind, 0) + 1
	game.settle()
	_check(game.hand_counts == expected, "Each scoring group counts once per settlement")
	game.place(game.hand[0], BoardRules.get_placements(_cells(game))[0])
	var groups: Array = game.preview().groups
	game.settle()
	for group in groups:
		expected[group.kind] = expected.get(group.kind, 0) + 1
	_check(game.hand_counts == expected, "Kept groups count again at the next settlement")
	game.start(Rules.TEST_SEED)
	_check(game.hand_counts.is_empty(), "A new run clears the counts")

# 形狀提前排定：本關與之後兩關；進入下一關時接續排定，最後幾關不再往後排。
func _test_schedule() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	_check(game.layouts.size() == ShapeCatalog.LOOKAHEAD + 1, "The run schedules this level and the next two")
	var next: Dictionary = game.layouts[1]
	_clear(game)
	_check(game.advance() and game.layouts[0] == next and game.layouts.size() == ShapeCatalog.LOOKAHEAD + 1, "Advancing keeps the schedule two levels ahead")
	_check(game.presets.map(func(card): return game.board.find_key(card)) == next.cells, "The scheduled shape becomes the presets")
	game.level = Rules.LEVEL_TARGETS.size() - 2
	game.layouts.resize(ShapeCatalog.LOOKAHEAD + 1)
	_clear(game)
	game.advance()
	_check(game.layouts.size() == ShapeCatalog.LOOKAHEAD, "The schedule stops at the final level")

# 錨牌壓在之後的預放格上時，那一格不放預放牌，其餘格子照常預放。
func _test_anchors() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED)
	var cell: Vector2i = game.layouts[1].cells[0]
	var anchor: Card = game.hand[0]
	anchor.stamp("anchor")
	game.board[cell] = anchor
	game.hand.erase(anchor)
	_clear(game)
	game.advance()
	_check(game.board[cell] == anchor and not game.presets.has(anchor), "An anchor keeps its cell")
	_check(game.presets.size() == game.layouts[0].cells.size() - 1, "The other cells still get presets")

func _clear(game: RefCounted) -> void:
	game.place(game.hand[0], BoardRules.get_placements(_cells(game))[0])
	game.score = game.target()
	game.settle()

func _cells(game: RefCounted) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(game.board.keys())
	return cells

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
