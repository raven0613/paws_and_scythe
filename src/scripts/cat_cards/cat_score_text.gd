extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Config = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const Numbers = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

# 發動標籤只顯示加分與倍率；最高分獨占沒有標籤。標示 badge_unit 的貓牌顯示效益調整後的單位數值。
# 名稱與單位數值讀取事件的 card，即發動貓牌目前的形態。
static func badge(event: Dictionary) -> String:
	if event.kind != "effect":
		return ""
	var card: Dictionary = Catalog.CARDS[event.card]
	if card.get("badge_unit", false):
		return _signed(event.op, Effects.boost(event.op, card.value, event.potency))
	return _signed(event.op, event.amount)

static func effect(event: Dictionary) -> String:
	return _signed(event.op, event.amount)

static func _signed(op: String, amount: float) -> String:
	return ("+" if op == "add" else "x") + Numbers.precise(amount)

static func flow(event: Dictionary) -> String:
	var name: String = Catalog.CARDS[event.card].name
	if event.kind == "selection":
		return Config.SELECTION_FLOW % name
	var destination: String = Config.TARGET_NAMES[event.target]
	return "%s -> %s %s  /  %s -> %s" % [name, destination,
		effect(event), Numbers.precise(event.before), Numbers.precise(event.after)]

static func breakdown(result: Dictionary, index: int) -> String:
	var group: Dictionary = result.groups[index]
	var lines: Array[String] = []
	var sum: String = Config.SUM_TEXT % [Numbers.precise(group.points), Numbers.precise(group.base_score - group.points - group.mark_add)]
	if group.mark_add > 0:
		sum += Config.MARK_ADD_TEXT % Numbers.precise(group.mark_add)
	var factors: Array[String] = []
	for boost in group.boosts:
		var name: String = (Materials.MATERIALS if boost.kind == "material" else Seals.SEALS)[boost.id].name
		factors.append(Config.BOOST_TEXT % [name, Numbers.precise(boost.value)])
	if group.aging > 1.0:
		factors.append(Config.AGING_TEXT % [Catalog.CARDS.old_tree.name, Numbers.precise(group.aging), group.streak])
	if factors.is_empty():
		lines.append(sum + Config.ORIGINAL_TEXT % Numbers.precise(group.original_score))
	else:
		lines.append(sum + Config.TOTAL_TEXT % Numbers.precise(group.base_score))
		lines.append(Config.BOOSTED_TEXT % ["、".join(factors), Numbers.precise(group.original_score)])
	if not group.scoring:
		lines.append(Config.EXCLUSION_TEXT % Catalog.CARDS[group.excluded_by].name)
	for event in result.events:
		if event.group == index and not event.source.is_empty():
			lines.append(flow(event))
	lines.append("此組合計：%s" % Numbers.precise(group.score))
	return "\n".join(lines)
