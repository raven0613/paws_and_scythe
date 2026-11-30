extends RefCounted

const Config = preload("res://src/configs/gameplay/game_rules.gd")

# 回傳連續格子的合法牌型與分數，分組器依牌型階級選取；bonuses 為各牌型目前的達成分數。
# 牌型分數取每張牌提供的分數，即點數加永久加分。判定時每張牌依 rank_options 可視為多個點數、依 wild_suit 當作任何花色，
# 每個候選另附 ranks，為成立該牌型時各張牌採用的點數，同花依原點數。
static func candidates(cards: Array, extended_min: int = Config.EXTENDED_MIN, bonuses: Dictionary = Config.HAND_BONUSES) -> Array:
	var options: Array = cards.map(func(card): return card.rank_options())
	var card_points := 0
	for card in cards:
		card_points += card.score()
	var kinds := {}
	var common := _shared(options, 0, cards.size())
	if not common.is_empty():
		var same: Array = []
		same.resize(cards.size())
		same.fill(common[0])
		if cards.size() == 2:
			kinds["pair"] = same
		elif cards.size() == 3:
			kinds["three"] = same
		elif cards.size() >= Config.FOUR_SIZE:
			kinds["four"] = same
	if cards.size() == 4:
		_add_runs(kinds, "two_pair", options, [[2, 2]])
	elif cards.size() == 5:
		_add_runs(kinds, "full_house", options, [[3, 2], [2, 3]])
	if cards.size() >= extended_min:
		var straight := _straight(options)
		var suited := _same_suit(cards)
		if not straight.is_empty():
			kinds["straight"] = straight
		if suited:
			kinds["flush"] = cards.map(func(card): return card.rank)
		if suited and not straight.is_empty():
			kinds["straight_flush"] = straight
	var result: Array = []
	for kind in kinds:
		var bonus: float = bonuses[kind]
		if kind in ["straight", "flush", "straight_flush"]:
			bonus *= 1 + (cards.size() - Config.EXTENDED_MIN) * Config.LENGTH_BONUS
		elif kind == "four":
			bonus *= 1 + (cards.size() - Config.FOUR_SIZE) * Config.FOUR_LENGTH_BONUS
		result.append({"kind": kind, "score": bonus + card_points, "ranks": kinds[kind]})
	return result

# 兩段同點數的牌連排，兩段的點數相異，例如兩對的 aabb 與葫蘆的 aaabb、aabbb。
static func _add_runs(kinds: Dictionary, kind: String, options: Array, layouts: Array) -> void:
	for layout in layouts:
		var first := _shared(options, 0, layout[0])
		var second := _shared(options, layout[0], options.size())
		for a in first:
			for b in second:
				if a != b:
					var ranks: Array = []
					for index in options.size():
						ranks.append(a if index < layout[0] else b)
					kinds[kind] = ranks
					return

# options 在 [start, end) 範圍內所有牌都能視為的點數，依點數由小到大。
static func _shared(options: Array, start: int, end: int) -> Array:
	var shared: Array = options[start].duplicate()
	for index in range(start + 1, end):
		shared = shared.filter(func(rank_value): return options[index].has(rank_value))
	shared.sort()
	return shared

# 每個點數在同一順子使用一次，依環狀連號從每個起點嘗試，為各張牌配對不重複的點數；回傳各張牌採用的點數，不成立時為空陣列。
static func _straight(options: Array) -> Array:
	var rank_count := Config.RANKS.size()
	if options.size() > rank_count:
		return []
	for start in range(1, rank_count + 1):
		var window := {}
		for offset in options.size():
			window[(start - 1 + offset) % rank_count + 1] = true
		var owner := {}
		var matched := true
		for index in options.size():
			if not _match(index, options, window, owner, {}):
				matched = false
				break
		if matched:
			var ranks: Array = []
			ranks.resize(options.size())
			for rank_value in owner:
				ranks[owner[rank_value]] = rank_value
			return ranks
	return []

static func _match(index: int, options: Array, window: Dictionary, owner: Dictionary, visited: Dictionary) -> bool:
	for rank_value in options[index]:
		if not window.has(rank_value) or visited.has(rank_value):
			continue
		visited[rank_value] = true
		if not owner.has(rank_value) or _match(owner[rank_value], options, window, owner, visited):
			owner[rank_value] = index
			return true
	return false

static func _same_suit(cards: Array) -> bool:
	var suit := -1
	for card in cards:
		if card.wild_suit():
			continue
		if suit < 0:
			suit = card.suit
		elif card.suit != suit:
			return false
	return true
