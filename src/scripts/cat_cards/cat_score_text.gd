extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Config = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const Numbers = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")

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

static func breakdown(result: Dictionary, index: int, board: Dictionary) -> String:
	var group: Dictionary = result.groups[index]
	var points := 0
	for cell in group.cells:
		points += board[cell].score()
	var lines: Array[String] = ["牌點 %s + 牌型達成 %s = 原始分數 %s" % [
		Numbers.precise(points), Numbers.precise(group.original_score - points), Numbers.precise(group.original_score)]]
	if not group.scoring:
		lines.append(Config.EXCLUSION_TEXT % Catalog.CARDS[group.excluded_by].name)
	for event in result.events:
		if event.group == index and not event.source.is_empty():
			lines.append(flow(event))
	lines.append("此組合計：%s" % Numbers.precise(group.score))
	return "\n".join(lines)
