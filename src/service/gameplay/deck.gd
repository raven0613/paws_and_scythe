extends RefCounted

const Config = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
# 整局持有的牌，包含場上、手牌、抽牌堆、棄牌堆與待確認的挖牌；永久刪除的牌離開這裡。
var cards: Array = []
var draw_pile: Array = []
var discard_pile: Array = []
var rng := RandomNumberGenerator.new()

# 新的一局建立標準 52 張牌，id 依花色與點數排序。
func build() -> void:
	cards = []
	for suit in Config.SUITS.size():
		for rank_value in range(1, Config.RANKS.size() + 1):
			cards.append(Card.new(rank_value, suit, cards.size()))

# 每關開始時整副牌洗成抽牌堆；kept 為留在場上的錨牌。
func shuffle_all(kept: Array = []) -> void:
	draw_pile = cards.filter(func(card: Card): return not kept.has(card))
	discard_pile.clear()
	_shuffle()

func draw(count: int) -> Array:
	var result: Array = []
	for i in count:
		if draw_pile.is_empty():
			draw_pile.assign(discard_pile)
			discard_pile.clear()
			_shuffle()
		if draw_pile.is_empty():
			break
		result.append(draw_pile.pop_back())
	return result

# 牌庫多於 DECK_FLOOR 張時才能永久刪除牌。
func can_delete() -> bool:
	return cards.size() > Config.DECK_FLOOR

func delete(card: Card) -> void:
	cards.erase(card)
	draw_pile.erase(card)
	discard_pile.erase(card)

func _shuffle() -> void:
	for i in range(draw_pile.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var card: Card = draw_pile[i]
		draw_pile[i] = draw_pile[j]
		draw_pile[j] = card
