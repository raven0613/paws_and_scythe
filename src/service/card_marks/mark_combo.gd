extends RefCounted

const Marks = preload("res://src/service/card_marks/mark_scoring.gd")

# 霓虹框：本牌參與得分時，Combo 倍率增加，每張每次結算一次，影子讓它再加一次。
# 在各組入帳之後、貓牌的整次效果之前依閱讀順序作用，每張牌一個 mark 事件，cell 為發動的牌。
static func apply(result: Dictionary, board: Dictionary) -> void:
	for cell in Marks.participants(result):
		var card: RefCounted = board[cell]
		var bonus: float = card.material_rule("combo_add", 0.0) * Marks.times(card)
		if bonus <= 0.0:
			continue
		var before: float = result.multiplier
		result.multiplier += bonus
		result.events.append({"kind": "mark", "source": "", "target": "multiplier", "group": -1,
			"op": "add", "amount": bonus, "before": before, "after": result.multiplier,
			"cell": cell, "material": card.material})
