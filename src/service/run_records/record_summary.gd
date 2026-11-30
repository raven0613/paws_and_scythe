extends RefCounted

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Items = preload("res://src/service/items/item_catalog.gd")

var _totals := {"settlements": 0, "patterns": {}, "cats": {}, "items": {},
	"actions": {}, "money": {"initial": 0, "reward": 0, "sale": 0, "conversion": 0, "purchase": 0, "reroll": 0}}
var _levels := {}
var _seen_groups := {}

func _init() -> void:
	for kind in Rules.HAND_NAMES:
		_totals.patterns[kind] = {"settlements": 0, "scoring_settlements": 0, "levels": 0,
			"valid_groups": 0, "scoring_groups": 0, "new_groups": 0}
	for id in Catalog.CARDS:
		_totals.cats[id] = _cat_stats()
	for item in Items.all():
		if not _totals.items.has(item.kind):
			_totals.items[item.kind] = {}
		_totals.items[item.kind][item.id] = {"bought": 0, "used": 0, "sold": 0}

func record(event: Dictionary, before: Dictionary, after: Dictionary, definitions: Array) -> void:
	var level: int = after.level if event.kind in ["start", "advance"] else before.level
	if not _levels.has(level):
		_levels[level] = {"level": level, "target": after.target, "settlements": 0,
			"gross_score": 0.0, "score_cost": 0.0, "score_refund": 0.0,
			"score": 0.0, "status": "playing", "patterns": [], "settlement_scores": [],
			"cats_start": after.cats, "cats_end": after.cats, "cats": {}, "actions": {},
			"income": {"reward": 0, "sale": 0, "conversion": 0, "components": {}}, "expenses": {"purchase": 0, "reroll": 0}}
	var row: Dictionary = _levels[level]
	row.score = after.score
	row.status = after.status
	row.cats_end = after.cats
	if event.kind in ["place", "swap", "dig", "discard", "undo"]:
		_action(_totals.actions, event.kind, 1, 1)
		_action(row.actions, event.kind, 1, 1)
	if event.kind in ["swap", "dig"]:
		row.score_cost += event.detail.cost
	if event.kind == "undo":
		_action(_totals.actions, event.detail.action.kind, 0, -1)
		_action(row.actions, event.detail.action.kind, 0, -1)
		row.score_refund += event.detail.action.get("cost", 0)
	_money(_totals.money, row, event, after)
	_items(_totals.items, event)
	if event.kind == "settle":
		_totals.settlements += 1
		row.settlements += 1
		row.gross_score += event.detail.result.total
		row.settlement_scores.append({"event": event.id, "earned": event.detail.result.total,
			"before": before.score, "after": after.score, "target": before.target})
		_patterns(_totals.patterns, row, event, definitions, _seen_groups)
		_cats(_totals.cats, event, before)
		_cats(row.cats, event, before)

func document() -> Dictionary:
	var result := _totals.duplicate(true)
	result.levels = _levels.values().duplicate(true)
	for row in result.levels:
		row.target_ratio = row.score / row.target
		row.deficit = maxf(0, row.target - row.score)
		for stats in row.cats.values():
			stats.effective_rate = _rate(stats.effective_settlements, stats.held_settlements)
	for stats in result.patterns.values():
		stats.settlement_rate = _rate(stats.settlements, result.settlements)
		stats.scoring_settlement_rate = _rate(stats.scoring_settlements, result.settlements)
		stats.level_rate = _rate(stats.levels, result.levels.size())
	for stats in result.cats.values():
		stats.effective_rate = _rate(stats.effective_settlements, stats.held_settlements)
	return result

static func _action(actions: Dictionary, kind: String, executed: int, retained: int) -> void:
	if not actions.has(kind):
		actions[kind] = {"executed": 0, "retained": 0}
	actions[kind].executed += executed
	actions[kind].retained += retained

static func _money(totals: Dictionary, row: Dictionary, event: Dictionary, after: Dictionary) -> void:
	match event.kind:
		"start": totals.initial = after.money
		"sell", "sell_item":
			totals.sale += event.detail.income
			row.income.sale += event.detail.income
		"use_item":
			totals.conversion += event.detail.get("income", 0)
			row.income.conversion += event.detail.get("income", 0)
		"buy", "buy_item", "gacha":
			totals.purchase += event.detail.cost
			row.expenses.purchase += event.detail.cost
		"reroll":
			totals.reroll += event.detail.cost
			row.expenses.reroll += event.detail.cost
		"settle":
			for entry in after.reward.get("entries", []):
				totals.reward += entry.amount
				row.income.reward += entry.amount
				row.income.components[entry.kind] = row.income.components.get(entry.kind, 0) + entry.amount

static func _items(items: Dictionary, event: Dictionary) -> void:
	if event.kind not in ["buy_item", "gacha", "use_item", "sell_item"]:
		return
	var stats: Dictionary = items[event.detail.item.kind][event.detail.item.id]
	match event.kind:
		"buy_item":
			stats.bought += 1
			stats.used += int(event.detail.used)
		"gacha": stats.bought += 1
		"use_item": stats.used += 1
		"sell_item": stats.sold += 1

static func _patterns(patterns: Dictionary, row: Dictionary, event: Dictionary, definitions: Array, seen: Dictionary) -> void:
	var present := {}
	var scored := {}
	for group in event.detail.result.groups:
		var kind: String = definitions[group.group_id].kind
		present[kind] = true
		patterns[kind].valid_groups += 1
		if group.scoring:
			patterns[kind].scoring_groups += 1
			scored[kind] = true
		var key := Vector2i(row.level, group.group_id)
		if not seen.has(key):
			seen[key] = true
			patterns[kind].new_groups += 1
	if event.detail.result.high > 0:
		present.high = true
		scored.high = true
	for kind in scored:
		patterns[kind].scoring_settlements += 1
	for kind in present:
		patterns[kind].settlements += 1
		if not row.patterns.has(kind):
			row.patterns.append(kind)
			patterns[kind].levels += 1

# 規則類依貓牌當次的形態判定，Copy Cat 變成規則類貓牌時同樣計入。
static func _cats(cats: Dictionary, event: Dictionary, before: Dictionary) -> void:
	var active := {}
	for id in before.cats:
		if not cats.has(id):
			cats[id] = _cat_stats()
		cats[id].held_settlements += 1
		if Forms.definition(id, before.cat_state.forms).has("rules"):
			cats[id].rule_settlements += 1
	for effect in event.detail.result.events:
		if effect.kind == "effect":
			active[effect.source] = true
			cats[effect.source].effect_rows += 1
	for id in active:
		cats[id].effective_settlements += 1

static func _rate(numerator: int, denominator: int) -> Variant:
	return float(numerator) / denominator if denominator > 0 else null

static func _cat_stats() -> Dictionary:
	return {"held_settlements": 0, "effective_settlements": 0, "effect_rows": 0, "rule_settlements": 0}
