extends RefCounted

const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Context = preload("res://src/service/cat_cards/effect_context.gd")
const Effects = preload("res://src/service/cat_cards/effect_rules.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const MarkCombo = preload("res://src/service/card_marks/mark_combo.gd")

# 純計算：結果及事件共用完整精度，預覽與演出讀取相同快照。
# 事件依演出順序排列：得分資格、高牌保底與高牌保底分的倍率、得分牌型亮相、各組貓牌加成、依序入帳、霓虹框的 Combo 倍率、
# 整次與總分效果，最後是本次結算最後加上的分數。double_take 為這次結算讓雙響成立，由 run_state 在結算時確認。
# 效益依持有位置的效益倍數調整，數值類事件以 potency 記錄套用的倍數。
# 每張貓牌依目前形態發動；事件的 source 為發動的持有貓牌，card 為該牌目前形態的卡池 ID。
static func resolve(raw: Dictionary, board: Dictionary, ids: Array, state: Dictionary) -> Dictionary:
	var result: Dictionary = raw.duplicate(true)
	var forms: Dictionary = state.get("forms", {})
	var selection := Modifiers.selection_source(ids, forms)
	var scoring: Array = range(raw.groups.size())
	if not selection.is_empty() and not scoring.is_empty():
		scoring = [Modifiers.highest(raw.groups)]
	var context := Context.build(raw, board, state, scoring, Modifiers.extended_min(ids, forms))
	context.potency = Modifiers.potency(ids, forms)
	context.cards = {}
	for id in ids:
		context.cards[id] = Forms.definition(id, forms)
	result.events = []
	result.subtotal = raw.high
	result.base = 0.0
	result.combo = scoring.size()
	result.multiplier = Scoring.combo_multiplier(result.combo)
	result.original_multiplier = result.multiplier
	if not selection.is_empty() and not scoring.is_empty():
		var event := _event("selection", selection, "group", 0, 0, context.highest)
		event.excluded = []
		for index in raw.groups.size():
			if not scoring.has(index):
				event.excluded.append(index)
		result.events.append(event)
	if raw.high > 0:
		var high := _event("high", "", "subtotal", 0, raw.high)
		high.cards = raw.high_cards.duplicate(true)
		result.events.append(high)
	for id in _ordered(ids, "high", context):
		if Effects.eligible(context.cards[id], context, -1):
			_apply_global(result, context.cards[id], context, id)
	if not scoring.is_empty():
		var reveal := _event("reveal", "", "group", 0, 0)
		reveal.groups = scoring.duplicate()
		result.events.append(reveal)
	for index in result.groups.size():
		var group: Dictionary = result.groups[index]
		group.original_score = raw.groups[index].score
		group.scoring = scoring.has(index)
		group.excluded_by = "" if group.scoring else Forms.card(selection, forms)
		if not group.scoring:
			group.score = 0.0
	result.events.append_array(_group_pass(result, context, ids, scoring))
	for index in scoring:
		_award_group(result, context, index)
	MarkCombo.apply(result, board)
	for id in _ordered(ids, "settlement", context):
		var effect: Dictionary = context.cards[id]
		if Effects.eligible(effect, context, -1):
			_apply_global(result, effect, context, id)
	var before: float = result.subtotal
	result.total = before * result.multiplier
	result.events.append(_event("combo_apply", "", "total", before, result.total, -1, "multiply", result.multiplier))
	for stage in ["final", "closing"]:
		for id in _ordered(ids, stage, context):
			var effect: Dictionary = context.cards[id]
			if Effects.eligible(effect, context, -1):
				_apply_global(result, effect, context, id)
	result.double_take = context.fresh_double
	for event in result.events:
		event.card = Forms.card(event.source, forms)
	return result

# 同一階段先發動加分、再發動乘法，同類依貓牌位置；加乘先後與排列位置無關。
static func _ordered(ids: Array, stage: String, context: Dictionary) -> Array:
	var staged := ids.filter(func(id): return context.cards[id].stage == stage)
	var adds := staged.filter(func(id): return context.cards[id].op == "add")
	return adds + staged.filter(func(id): return not adds.has(id))

# 逐組貓牌依發動順序作用，每張讓所有符合的組從目前分數套用；activation 相同的事件屬於同一次發動。
static func _group_pass(result: Dictionary, context: Dictionary, ids: Array, indices: Array) -> Array:
	var current := {}
	for index in indices:
		current[index] = result.groups[index].original_score
	var events: Array = []
	var activation := 0
	for id in _ordered(ids, "group", context):
		var effect: Dictionary = context.cards[id]
		var emitted := false
		for index in indices:
			if not Effects.eligible(effect, context, index):
				continue
			var amount := Effects.amount(effect, context, index, context.potency[id])
			var after := Effects.apply(current[index], effect, amount)
			if after == current[index]:
				continue
			var event := _event("effect", id, "group", current[index], after, index, effect.op, amount)
			event.activation = activation
			event.potency = context.potency[id]
			events.append(event)
			current[index] = after
			emitted = true
		if emitted:
			activation += 1
	for index in indices:
		result.groups[index].score = current[index]
	return events

# 每個得分組入帳一次，同時推進 Combo 組數與基本倍率。
static func _award_group(result: Dictionary, context: Dictionary, index: int) -> void:
	var group: Dictionary = result.groups[index]
	var before: float = result.subtotal
	result.subtotal += group.score
	result.base += group.score
	var event := _event("group_award", "", "subtotal", before, result.subtotal, index)
	event.combo_count = context.scoring.find(index) + 1
	event.multiplier = Scoring.combo_multiplier(event.combo_count)
	result.events.append(event)

static func _apply_global(result: Dictionary, effect: Dictionary, context: Dictionary, id: String) -> void:
	var before: float = result[effect.target]
	var amount := Effects.amount(effect, context, -1, context.potency[id])
	var after := Effects.apply(before, effect, amount)
	if before == after:
		return
	result[effect.target] = after
	var event := _event("effect", id, effect.target, before, after, -1, effect.op, amount)
	event.potency = context.potency[id]
	result.events.append(event)

static func _event(kind: String, source: String, target: String, before: float, after: float, group := -1, op := "", amount := 0.0) -> Dictionary:
	return {"kind": kind, "source": source, "target": target, "before": before,
		"after": after, "group": group, "op": op, "amount": amount}
