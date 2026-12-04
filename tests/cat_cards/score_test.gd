extends SceneTree

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Boards = preload("res://tests/support/cat_boards.gd")
var failures := 0

func _init() -> void:
	_test_nine_lives()
	_test_shared_lives()
	print("Score cats: %d failures" % failures)
	quit(1 if failures else 0)

# 九命貓：總分 x value，每次結算後少一條命，命用完時消失；重新取得時命補滿。
func _test_nine_lives() -> void:
	var board := Boards.pairs(1)
	var raw := Scoring.evaluate(board, [])
	_check(Boards.total(board, ["nine_lives"]) == raw.total * Boards.value("nine_lives"), "Nine lives multiplies the total")
	var lives: int = Catalog.CARDS.nine_lives.rules.charges
	var game := _game(["nine_lives"], lives)
	for count in lives - 1:
		Boards.stray(game, Vector2i(count, 0), Boards.FIXTURE_RANK)
		game.settle()
	_check(game.cats.ids == ["nine_lives"] and game.cat_upkeep.charges == [{"id": "nine_lives", "card": "nine_lives", "left": 1}], "One life remains before the last settlement")
	Boards.stray(game, Vector2i(lives - 1, 0), Boards.FIXTURE_RANK)
	game.settle()
	_check(game.cats.ids.is_empty() and game.cat_upkeep.expired == ["nine_lives"], "The cat leaves when its lives run out")
	game.cats.add("nine_lives")
	_check(game.cats.charges.nine_lives == lives, "Taking it again refills the lives")

# Copy Cat 變成九命貓時與原牌共用命，每次結算扣兩條；命用完時原牌消失、Copy Cat 變回原樣。
func _test_shared_lives() -> void:
	var lives: int = Catalog.CARDS.nine_lives.rules.charges
	var game := _game(["nine_lives", "copy"], lives)
	var settles := ceili(lives / 2.0)
	for count in settles:
		Boards.stray(game, Vector2i(count, 0), Boards.FIXTURE_RANK)
		game.settle()
	_check(game.cats.ids == ["copy"] and not game.cats.forms.has("copy"), "The original leaves and Copy Cat reverts")
	_check(game.cat_upkeep.expired == ["nine_lives"] and game.cat_upkeep.reverted == ["copy"], "The upkeep lists who left and who reverted")

# 結算次數足夠讓命用完的最終關。
func _game(cats: Array, settlements: int) -> RefCounted:
	var game := Boards.game(cats)
	game.turns_left = settlements
	return game

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
