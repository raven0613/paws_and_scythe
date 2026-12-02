extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const CLEAN_MEASURE = "clean_levels"

# 過關時的貓牌成長，依過關當下的盤面與形態決定：clean 為本關乾淨時，讀取 clean_levels 的貓牌（守成貓）各自增加一次累積；
# 歷練貓讓場上本關交換過、也在牌型中得分過的牌永久加分，Copy Cat 變成歷練貓時再加一次。
# cats 列出成長的貓牌與增加的數值，cards 列出加分的牌與分數；沒有符合的牌時歷練貓不發動。
static func plan(ids: Array, forms: Dictionary, board: Dictionary, swapped: Dictionary, scored: Dictionary, clean: bool) -> Dictionary:
	var growth := {"cats": [], "cards": []}
	var potency := Modifiers.potency(ids, forms)
	var trained: Array = board.values().filter(func(card): return swapped.has(card) and scored.has(card))
	var bonus := 0
	for id in ids:
		var definition: Dictionary = Forms.definition(id, forms)
		if clean and Catalog.CARDS[Forms.card(id, forms)].get("measure") == CLEAN_MEASURE:
			growth.cats.append({"id": id, "amount": Effects.boost(definition.op, definition.value, potency[id])})
		var gain: int = definition.get("rules", {}).get("swapped_bonus", 0)
		if gain > 0 and not trained.is_empty():
			growth.cats.append({"id": id, "amount": gain})
			bonus += gain
	if bonus > 0:
		for card in trained:
			growth.cards.append({"card": card, "amount": bonus})
	return growth
