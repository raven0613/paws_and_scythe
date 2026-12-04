extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Loadout = preload("res://src/service/cat_cards/cat_loadout.gd")
const ClearGrowth = preload("res://src/service/cat_cards/clear_growth.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_assign()
	_test_upcoming()
	_test_definition()
	_test_rules()
	_test_loadout()
	_test_level_cycle()
	_test_level_growth()
	print("Copy Cat: %d failures" % failures)
	quit(1 if failures else 0)

func _test_assign() -> void:
	_check(Forms.assign(["matching", "copy"]) == {"copy": "matching"}, "Copy Cat becomes the previous cat")
	_check(Forms.assign(["copy", "matching"]).is_empty(), "The first position keeps Copy Cat unchanged")
	_check(Forms.assign(["peace", "matching", "copy", "combo", "growth"]).copy == "matching", "The first lower card copies the last upper card")
	_check(Forms.card("copy", {"copy": "matching"}) == "matching" and Forms.card("matching", {}) == "matching", "Card IDs follow the current form")

# 維持原樣的 Copy Cat 列出下一關的形態：排在第一位時沒有對象，與上一關變成的貓牌相同時維持；變身中的 Copy Cat 不列出。
func _test_upcoming() -> void:
	_check(Forms.upcoming(["copy", "matching"], {}, "") == {"copy": {"form": "", "same": false}}, "The first position has no next form")
	_check(Forms.upcoming(["matching", "copy"], {}, "matching").copy == {"form": "matching", "same": true}, "The same cat keeps the form")
	_check(Forms.upcoming(["combo", "copy"], {}, "matching").copy == {"form": "combo", "same": false}, "Another cat changes the form")
	_check(Forms.upcoming(["matching", "copy"], {"copy": "matching"}, "matching").is_empty(), "A transformed Copy Cat lists nothing")
	_check(Forms.upcoming(["matching", "combo"], {}, "").is_empty(), "Other cats list nothing")

func _test_definition() -> void:
	var forms := {"copy": "demolition"}
	var copied := Forms.definition("copy", forms)
	_check(copied.measure == "copied_razed_score" and copied.value == Catalog.CARDS.demolition.value, "Copied run growth counts from the copy's start")
	_check(Forms.definition("demolition", forms).measure == "razed_score", "The original keeps its run total")
	_check(Forms.definition("copy", {}) == Catalog.CARDS.copy, "Without a form Copy Cat keeps its own definition")
	var board := {Vector2i.ZERO: Card.new(9, 0), Vector2i.RIGHT: Card.new(9, 1)}
	var raw := Scoring.evaluate(board, [])
	var state := {"razed_score": 50.0, "copied_razed_score": 10.0, "forms": forms}
	var result := Resolver.resolve(raw, board, ["demolition", "copy"], state)
	var subtotal: float = raw.base + Catalog.CARDS.demolition.value * (state.razed_score + state.copied_razed_score)
	_check(is_equal_approx(result.total, subtotal * raw.multiplier), "Copied growth starts from this level's total")

# 規則類效果逐張疊加：容量再減一次，王牌貓的得分資格沿用第一張。
func _test_rules() -> void:
	var ids := ["compact", "copy"]
	var forms := Forms.assign(ids)
	_check(Modifiers.board_limit(ids, forms) == Rules.BOARD_LIMIT + 2 * Catalog.CARDS.compact.rules.capacity_delta, "Copied capacity rules stack")
	ids = ["sixfold", "copy"]
	_check(Modifiers.extended_min(ids, Forms.assign(ids)) == Catalog.CARDS.sixfold.rules.extended_min, "Copied minimum length keeps the same threshold")
	ids = ["champion", "copy"]
	_check(Modifiers.selection_source(ids, Forms.assign(ids)) == "champion", "Selection uses the first champion")
	ids = ["seasoned", "copy"]
	var card := Card.new(5, 0)
	var growth := ClearGrowth.plan(ids, Forms.assign(ids), {Vector2i.ZERO: card}, {card: true}, {card: true}, false)
	var bonus: int = Catalog.CARDS.seasoned.rules.swapped_bonus
	_check(growth.cats.size() == 2 and growth.cards == [{"card": card, "amount": 2 * bonus}], "Copied seasoned bonuses stack")

func _test_loadout() -> void:
	var cats = Loadout.new()
	cats.select(["demolition", "copy"])
	cats.commit({"razed_score": 3.0})
	cats.begin_level({"deletions": 0})
	_check(cats.forms == {"copy": "demolition"} and cats.form_starts.razed_score == 3.0, "The first form starts from the run total")
	cats.commit({"razed_score": 2.0})
	cats.finish_level()
	_check(cats.forms.is_empty(), "Finishing a level reverts Copy Cat")
	cats.begin_level({"deletions": 0})
	_check(cats.form_starts.razed_score == 3.0, "The same form keeps counting across levels")
	cats.reorder(["copy", "demolition"])
	cats.begin_level({"deletions": 0})
	cats.reorder(["demolition", "copy"])
	cats.begin_level({"deletions": 0})
	_check(cats.form_starts.razed_score == 5.0, "A broken streak starts the count again")
	cats.commit({"razed_score": 4.0})
	cats.finish_level()
	cats.reorder(["copy", "demolition"])
	cats.reorder(["demolition", "copy"])
	cats.begin_level({"deletions": 0})
	_check(cats.form_starts.razed_score == 5.0, "Reordering between levels keeps the count when the final form matches")
	cats.remove("copy")
	_check(cats.forms.is_empty(), "Selling Copy Cat removes its form")

# 開局變身、過關變回原樣，下一關依當時的順序重新決定。
func _test_level_cycle() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["matching", "copy"])
	Empty.clear(game)
	_check(game.cat_state().forms == {"copy": "matching"}, "A run starts with Copy Cat transformed")
	game.hand = [Card.new(1, 0), Card.new(1, 1)]
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	var raw := Scoring.evaluate(game.board, game.played)
	var bonus: float = Catalog.CARDS.matching.value * game.board.size()
	_check(is_equal_approx(game.preview().total, (raw.base + 2 * bonus) * raw.multiplier), "Copied matching adds its bonus again")
	game.score = game.target()
	game.settle()
	_check(game.status == Run.Status.LEVEL_CLEARED and game.cat_state().forms.is_empty(), "Clearing a level reverts Copy Cat")
	game.reorder_cats(["copy", "matching"])
	game.advance()
	Empty.clear(game)
	_check(game.cat_state().forms.is_empty(), "Copy Cat moved to the first position stays unchanged")
	game.score = game.target()
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	game.reorder_cats(["matching", "copy"])
	game.advance()
	Empty.clear(game)
	_check(game.cat_state().forms == {"copy": "matching"}, "The next level copies the previous cat again")

# Copy Cat 變成守成貓時一起成長，連續變成守成貓時累積接著計算。
func _test_level_growth() -> void:
	var game = Run.new()
	game.start(Rules.TEST_SEED, ["steadfast", "copy"])
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	game.board[Vector2i.RIGHT].rank = game.board[Vector2i.ZERO].rank
	game.score = game.target()
	game.settle()
	_check(game.clear_growth.cats.map(func(entry: Dictionary): return entry.id) == ["steadfast", "copy"], "Copy Cat grows with the cat it copies")
	game.advance()
	Empty.clear(game)
	var state: Dictionary = game.cat_state()
	_check(state.clean_levels == 1 and state.copied_clean_levels == 1, "The same form keeps its copied count in the next level")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
