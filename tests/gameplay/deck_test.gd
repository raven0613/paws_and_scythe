extends SceneTree

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Deck = preload("res://src/service/gameplay/deck.gd")
var failures := 0

func _init() -> void:
	_test_standard_deck()
	_test_recycling()
	_test_deletion()
	print("Deck tests: %d failures" % failures)
	quit(1 if failures else 0)

func _test_standard_deck() -> void:
	var deck = Deck.new()
	deck.rng.seed = Config.TEST_SEED
	deck.build()
	_check(deck.cards.size() == Config.DECK_SIZE, "A run starts with the standard deck")
	var faces := {}
	for index in deck.cards.size():
		var card = deck.cards[index]
		faces[Vector2i(card.rank, card.suit)] = true
		_check(card.id == index and card.bonus == 0, "Cards carry run-wide IDs and no bonus")
	_check(faces.size() == Config.DECK_SIZE, "Every rank and suit appears once")
	deck.shuffle_all()
	var all: Array = deck.draw(Config.DECK_SIZE)
	_check(all != deck.cards, "Deck is shuffled")
	_check(all.all(func(card): return deck.cards.has(card)) and _unique(all), "Drawing yields each owned card once")
	_check(deck.draw(1).is_empty(), "Exhaustion returns actual available count")
	var second = Deck.new()
	second.rng.seed = Config.TEST_SEED
	second.build()
	second.shuffle_all()
	var ids: Array = second.draw(Config.DECK_SIZE).map(func(card): return card.id)
	_check(ids == all.map(func(card): return card.id), "Seeded shuffle is reproducible")

func _test_recycling() -> void:
	var deck = Deck.new()
	deck.rng.seed = Config.TEST_SEED
	deck.build()
	deck.shuffle_all()
	var all: Array = deck.draw(Config.DECK_SIZE)
	var discarded: Array = all.slice(0, Config.MAX_DISCARD)
	deck.discard_pile.append_array(discarded)
	var recycled: Array = deck.draw(Config.HAND_LIMIT)
	_check(recycled.size() == discarded.size() and recycled.all(func(card): return discarded.has(card)) and deck.discard_pile.is_empty(), "Only discarded cards recycle")
	deck.shuffle_all()
	_check(deck.draw_pile.size() == Config.DECK_SIZE and deck.discard_pile.is_empty(), "Each level shuffles the whole deck")

# 永久刪除的牌離開整副牌與兩個牌堆，下一關不再洗回；牌庫只能刪到 DECK_FLOOR 張。
func _test_deletion() -> void:
	var deck = Deck.new()
	deck.rng.seed = Config.TEST_SEED
	deck.build()
	deck.shuffle_all()
	var drawn: Array = deck.draw(1)
	deck.discard_pile.append(deck.draw(1)[0])
	var removed = drawn[0]
	var discarded = deck.discard_pile[0]
	var pending = deck.draw_pile[0]
	for card in [removed, discarded, pending]:
		deck.delete(card)
	_check(deck.cards.size() == Config.DECK_SIZE - 3, "Deletion shrinks the deck")
	_check(not deck.discard_pile.has(discarded) and not deck.draw_pile.has(pending), "Deletion removes cards from both piles")
	deck.shuffle_all()
	_check(not deck.draw_pile.has(removed) and deck.draw_pile.size() == deck.cards.size(), "Deleted cards never return")
	while deck.can_delete():
		deck.delete(deck.cards[0])
	_check(deck.cards.size() == Config.DECK_FLOOR, "Deletion stops at the deck floor")

func _unique(cards: Array) -> bool:
	var seen := {}
	for card in cards:
		if seen.has(card):
			return false
		seen[card] = true
	return true

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
