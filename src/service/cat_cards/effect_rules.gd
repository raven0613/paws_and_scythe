extends RefCounted

static func eligible(effect: Dictionary, context: Dictionary, index: int) -> bool:
	var count: int = context.scoring.size()
	match effect.condition:
		"always": return true
		"has_groups": return count > 0
		"untouched": return context.get("swaps", 0) == 0 and context.get("digs", 0) == 0
		"hole": return context.geometry.hole
		"islands": return context.geometry.islands > effect.threshold and context.geometry.all_islands_scoring
		"thin_deck": return context.get("missing_cards", 0) > 0
		"small": return context.longest <= effect.limit and context.lowest_points > effect.points
		"unique": return count >= effect.minimum and context.kinds.size() == count
		"highest": return index == context.highest
		"dragon": return index == context.dragon
		"relocated": return context.groups[index].fresh and context.groups[index].moved
		"longest": return context.groups[index].cells.size() == context.longest and context.longest > effect.threshold
		"kind": return context.groups[index].kind == effect.kind
		"no_strays": return context.geometry.strays == 0
		"crowded": return context.board_size >= effect.minimum
		"sparse": return context.board_size < effect.limit
		"recorded": return context.get("recorded_score", 0.0) > 0.0
		_: return context.facts[index][effect.condition]

# potency 為效益倍數，見 boost。
static func amount(effect: Dictionary, context: Dictionary, index: int, potency := 1.0) -> float:
	var result := boost(effect.op, _base(effect, context, index), potency)
	return 1.0 + result if effect.op == "scale" else result

# 遞減的數值從 value 起算，每單位減 fade，最低為 floor：獨奏貓依第二組起的得分牌型，熱血貓依取得後過關的次數。
# compound 為真的乘法以 value 的計量次方連乘；其餘效果為單位數值乘上計量。
static func _base(effect: Dictionary, context: Dictionary, index: int) -> float:
	match effect.measure:
		"fading": return maxf(effect.floor, effect.value - effect.fade * maxi(0, context.scoring.size() - 1))
		"cleared_levels": return maxf(effect.floor, effect.value - effect.fade * context.get("cleared_levels", 0))
	var units := 1.0
	match effect.measure:
		"discards_used", "discards_left", "deletions", "copied_deletions", "missing_cards", "steady_digs", \
				"razed_score", "copied_razed_score", "clean_levels", "copied_clean_levels", "double_takes", "copied_double_takes", \
				"treats_eaten", "copied_treats_eaten", "treat_kinds", "copied_treat_kinds", "turns_after", "free_slots", "recorded_score":
			units = context.get(effect.measure, 0)
		"kinds_reached": units = _reached(context)
		"copied_kinds_reached": units = _reached(context) - context.get("kinds_start", 0)
		"nested": units = context.facts[index].nested
		"crossings": units = context.crossings
		"stray_points": units = context.geometry.stray_points
		"lone_cards": units = context.geometry.lone_cards
		"sealed_cards": units = context.sealed_cards
		"savings": units = floori(context.get("money", 0) / float(effect.step))
		"stood": units = context.groups[index].stood
		"locked_cards": units = context.facts[index].locked
		"phase": return effect.early if context.get("settlements", 0) < effect.turns else effect.late
		"strays": units = context.geometry.strays
		"lone_islands": units = context.geometry.lone_islands
		"consecutive": units = context.facts[index].consecutive
		"cards": units = context.groups[index].cells.size()
		"extended_count":
			units = 0
			for kind in ["straight", "flush", "straight_flush"]:
				units += context.kinds.get(kind, 0)
		"kind_count": units = context.kinds.get(effect.kind, 0)
		"kinds": units = context.kinds.size()
		"combos": units = context.scoring.size()
		"extra_combos": units = maxi(0, context.scoring.size() - 1)
		"hand": units = context.get("hand_count", 0)
		"settlements": units = context.get("settlements", 0) + 1
		"excess_length": units = context.groups[index].cells.size() - effect.threshold
	return pow(effect.value, units) if effect.get("compound", false) else effect.value * units

# 整局達成過的牌型種類，加上本次得分的牌型。
static func _reached(context: Dictionary) -> int:
	var reached := {}
	for kind in context.get("reached_kinds", []):
		reached[kind] = true
	for kind in context.get("kinds", {}):
		reached[kind] = true
	return reached.size()

# 效益乘上 potency：加分與倍率加成直接相乘；乘法大於 1 時放大超過 1 的部分，因此 x1.5 加倍為 x2、減半為 x1.25；
# 小於 1 時扣掉的部分除以 potency，因此 x0.5 加倍為 x0.75、減半為 x0，最低為 x0。
static func boost(op: String, value: float, potency: float) -> float:
	match op:
		"add", "scale": return value * potency
		"multiply":
			if value >= 1.0:
				return 1.0 + (value - 1.0) * potency
			return maxf(0.0, 1.0 - (1.0 - value) / potency)
	return value

# 卡面數值隨效益調整；倍率隨計量變化的乘法維持卡面原值，由效益標示呈現加倍或減半。
static func shown_value(effect: Dictionary, potency: float) -> float:
	if effect.op == "multiply" and effect.measure != "one":
		return effect.value
	return boost(effect.op, effect.value, potency)

static func apply(before: float, effect: Dictionary, value: float) -> float:
	return before + value if effect.op == "add" else before * value
