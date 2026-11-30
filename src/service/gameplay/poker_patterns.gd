extends RefCounted

const Config = preload("res://src/configs/gameplay/game_rules.gd")

# 回傳連續格子的合法牌型與分數，分組器依牌型階級選取；bonuses 為各牌型目前的達成分數。
# 牌型分數取每張牌提供的分數，即點數加永久加分。
static func candidates(cards: Array, extended_min: int = Config.EXTENDED_MIN, bonuses: Dictionary = Config.HAND_BONUSES) -> Array:
	var counts := {}
	var same_suit := true
	var card_points := 0
	var rank_runs := 0
	var previous_rank := -1
	for card in cards:
		if card.rank != previous_rank:
			rank_runs += 1
		previous_rank = card.rank
		card_points += card.score()
		counts[card.rank] = counts.get(card.rank, 0) + 1
		same_suit = same_suit and card.suit == cards[0].suit
	var frequencies: Array = counts.values()
	frequencies.sort()
	var kinds: Array = []
	match frequencies:
		[2]: kinds.append("pair")
		[2, 2]:
			if rank_runs == 2:
				kinds.append("two_pair")
		[3]: kinds.append("three")
		[2, 3]:
			if rank_runs == 2:
				kinds.append("full_house")
	if counts.size() == 1 and cards.size() >= Config.FOUR_SIZE:
		kinds.append("four")
	if cards.size() >= extended_min:
		var straight := _is_straight(counts, cards.size())
		if straight:
			kinds.append("straight")
		if same_suit:
			kinds.append("flush")
		if straight and same_suit:
			kinds.append("straight_flush")
	var result: Array = []
	for kind in kinds:
		var bonus: float = bonuses[kind]
		if kind in ["straight", "flush", "straight_flush"]:
			bonus *= 1 + (cards.size() - Config.EXTENDED_MIN) * Config.LENGTH_BONUS
		elif kind == "four":
			bonus *= 1 + (cards.size() - Config.FOUR_SIZE) * Config.FOUR_LENGTH_BONUS
		result.append({"kind": kind, "score": bonus + card_points})
	return result

static func _is_straight(counts: Dictionary, length: int) -> bool:
	if counts.size() != length:
		return false
	var rank_count := Config.RANKS.size()
	for start in counts:
		var continuous := true
		for offset in length:
			if not counts.has((start - 1 + offset) % rank_count + 1):
				continuous = false
				break
		if continuous:
			return true
	return false
