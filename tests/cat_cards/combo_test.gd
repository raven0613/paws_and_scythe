extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
const CatLoadout = preload("res://src/service/cat_cards/cat_loadout.gd")
var failures := 0

func _init() -> void:
	_test_combo_growth()
	_test_hot_blood()
	print("Combo cats: %d failures" % failures)
	quit(1 if failures else 0)

# 連環貓讓第二組起每組 Combo 再加倍率，雪球貓依 Combo 數加倍率；王牌貓只留一組 Combo。
func _test_combo_growth() -> void:
	var chain: float = Catalog.CARDS.chain.value
	var snowball: float = Catalog.CARDS.snowball.value
	for count in range(1, 5):
		var board := Boards.pairs(count)
		var raw := Scoring.evaluate(board, [])
		_check(is_equal_approx(Boards.total(board, ["chain"]), raw.base * (raw.multiplier + chain * (count - 1))), "Chain adds from the second combo: %d" % count)
		_check(is_equal_approx(Boards.total(board, ["snowball"]), raw.base * (raw.multiplier + snowball * count)), "Snowball adds every combo: %d" % count)
		_check(is_equal_approx(Boards.total(board, ["chain", "snowball"]), raw.base * (raw.multiplier + chain * (count - 1) + snowball * count)), "Both combo cats stack: %d" % count)
	var board := Boards.pairs(3)
	var champion := Boards.total(board, ["champion"])
	_check(Boards.total(board, ["champion", "chain"]) == champion, "A single kept combo leaves chain at zero")
	_check(is_equal_approx(Boards.total(board, ["champion", "snowball"]), champion * (1 + snowball)), "A single kept combo gives snowball one step")
	var scattered := Boards.line([9, 11])
	var high := Scoring.evaluate(scattered, scattered.values())
	_check(Resolver.resolve(high, scattered, ["chain", "snowball"], {}).total == high.total, "High cards without combos receive no combo bonus")

# 熱血貓：Combo 倍率從 value 起，取得後每過一關減 fade，最低 floor；取得前的過關不算，Copy Cat 讀原牌目前的數值。
func _test_hot_blood() -> void:
	var card: Dictionary = Catalog.CARDS.hot_blood
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	for cleared in [0, 3, 20]:
		var expected: float = maxf(card.floor, card.value - card.fade * cleared)
		_check(is_equal_approx(Boards.total(board, ["hot_blood"], {"cleared_levels": cleared}), raw.base * (raw.multiplier + expected)), "Hot blood cools by level: %d" % cleared)
	var cats = CatLoadout.new()
	cats.select([])
	cats.accrue({"cleared_levels": 2})
	cats.add("hot_blood")
	cats.accrue({"cleared_levels": 1})
	_check(cats.measures({}).cleared_levels == 1, "Only levels cleared after taking the card count")
	_check(Catalog.COPY_MEASURES.get("cleared_levels", "cleared_levels") == "cleared_levels", "Copy Cat reads the original's current value")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
