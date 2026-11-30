extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Layout = preload("res://src/service/cat_card_area/cat_card_layout.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")

# 規則依每張貓牌目前的形態判定；forms 為 Copy Cat 本關變成的對象。
# 每張持有貓牌的效益倍數；上下舖依貓牌區的實際排別，讓上排其他數值類貓牌乘上 upper、下排乘上 lower。
# 多個上下舖的倍數相乘，上下舖本身屬於規則類，不受其他上下舖影響。
static func potency(ids: Array, forms: Dictionary = {}) -> Dictionary:
	var result := {}
	for id in ids:
		result[id] = 1.0
	var upper := Layout.upper_count(ids.size())
	for source in ids:
		var rows: Dictionary = Forms.definition(source, forms).get("rules", {}).get("row_potency", {})
		if rows.is_empty():
			continue
		for index in ids.size():
			var id: String = ids[index]
			if id != source and Forms.definition(id, forms).stage in Catalog.NUMERIC_STAGES:
				result[id] *= rows.upper if index < upper else rows.lower
	return result

static func extended_min(ids: Array, forms: Dictionary = {}) -> int:
	var minimum: int = Rules.EXTENDED_MIN
	for id in ids:
		minimum = maxi(minimum, Forms.definition(id, forms).get("rules", {}).get("extended_min", minimum))
	return minimum

# 容量修正逐張相加，Copy Cat 變成緊湊貓時再減一次。
static func board_limit(ids: Array, forms: Dictionary = {}) -> int:
	var limit: int = Rules.BOARD_LIMIT
	for id in ids:
		limit += Forms.definition(id, forms).get("rules", {}).get("capacity_delta", 0)
	return limit

# 只修改規則、沒有數值的貓牌，例如淘汰貓的 first_dig_deletes。
static func has_rule(ids: Array, forms: Dictionary, key: String) -> bool:
	return ids.any(func(id): return Forms.definition(id, forms).get("rules", {}).get(key, false))

# 可以觸發高牌保底分的牌：本次新出的牌；持有流浪貓時為場上所有的牌，未參與牌型的牌每次結算都觸發。
static func high_sources(ids: Array, forms: Dictionary, board: Dictionary, played: Array) -> Array:
	return board.values() if has_rule(ids, forms, "strays_high") else played

# 規則數值逐張相加，例如歷練貓的 moved_bonus；Copy Cat 變成同一張時再加一次。
static func rule_sum(ids: Array, forms: Dictionary, key: String) -> int:
	var total := 0
	for id in ids:
		total += Forms.definition(id, forms).get("rules", {}).get(key, 0)
	return total

# 老樹貓每連續得分一次乘上的倍數，依各張的效益調整後相乘。
static func aging(ids: Array, forms: Dictionary = {}) -> float:
	var potencies := potency(ids, forms)
	var factor := 1.0
	for id in ids:
		var definition: Dictionary = Forms.definition(id, forms)
		if definition.stage == "original":
			factor *= Effects.boost(definition.op, definition.value, potencies[id])
	return factor

static func selection_source(ids: Array, forms: Dictionary = {}) -> String:
	for id in ids:
		if Forms.definition(id, forms).get("rules", {}).get("selection") == "highest":
			return id
	return ""

static func highest(groups: Array) -> int:
	var index := -1
	var best := -INF
	for i in groups.size():
		if groups[i].score > best:
			best = groups[i].score
			index = i
	return index
