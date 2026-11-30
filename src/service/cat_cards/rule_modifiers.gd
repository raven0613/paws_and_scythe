extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Layout = preload("res://src/service/cat_card_area/cat_card_layout.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")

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
