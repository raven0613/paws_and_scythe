extends RefCounted

const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Card = preload("res://src/service/gameplay/card.gd")

static func capture(game: RefCounted, phase: String) -> Dictionary:
	var board: Array = []
	for cell in game.board:
		board.append({"cell": cell, "card": game.board[cell]})
	var offers: Array = []
	var item_offers: Array = []
	if phase == "shop":
		for slot in game.shop.offers.size():
			var id: String = game.shop.offers[slot]
			offers.append({"cat": id, "can_buy": game.can_buy(slot)})
		for slot in game.shop.item_offers.size():
			var item: Dictionary = game.shop.item_offers[slot]
			item_offers.append({"kind": item.get("kind", ""), "id": item.get("id", ""),
				"can_buy": game.can_buy_item(slot, false), "can_buy_and_use": game.can_buy_item(slot, true)})
	return json_value({
		"level": game.level, "target": game.target(), "score": game.score,
		"phase": phase, "status": game.Status.keys()[game.status].to_lower(),
		"loss_reason": game.loss_reason, "money": game.money,
		"turns_left": game.turns_left, "discards_left": game.discards_left,
		"swaps_used": game.swaps_used, "digs_used": game.digs_used,
		"free_used": game.free_used.keys(), "free_counts": game.free_counts, "level_digs": game.level_digs, "level_places": game.level_places,
		"savings": game.ledger.savings.keys().map(func(card: Card): return {"card": card.id, "amount": game.ledger.savings[card]}),
		"releases": game.ledger.releases, "buried": game.buried,
		"nuggets": game.ledger.nuggets.keys().map(func(card: Card): return {"card": card.id, "amount": game.ledger.nuggets[card]}),
		"turn_gains": game.turn_gains, "razed_cards": game.razed_cards.keys(), "swapped": game.swapped.keys(),
		"group_memory": {"lineages": game.memory.lineages, "positions": game.memory.positions,
			"scored": game.memory.scored.keys(), "broken": game.memory.broken},
		"board_limit": game.board_limit(), "hand_limit": game.hand_limit,
		"extended_min": Modifiers.extended_min(game.cats.ids, game.cats.forms),
		"cats": game.cats.ids, "cat_state": game.cat_state(), "board": board,
		"presets": game.presets, "preset_recipe": game.preset_recipe, "layouts": game.layouts,
		"hand": game.hand, "played": game.played, "history": game.history,
		"deck": game.deck.cards.map(func(card: Card): return card.record()),
		"draw_pile_count": game.deck.draw_pile.size(), "discard_pile": game.deck.discard_pile,
		"deck_rng_state": str(game.deck.rng.state),
		"shop_rng_state": str(game.shop.rng.state), "offers": offers, "item_offers": item_offers,
		"items": game.items, "hand_bonuses": game.hand_bonuses, "hand_counts": game.hand_counts,
		"rerolls": game.shop.rerolls if phase == "shop" else 0,
		"reroll_cost": game.shop.reroll_cost() if phase == "shop" else 0,
		"reward": game.reward,
	})

# Copy into JSON-native values; coordinates remain numeric pairs and cards become their run-wide IDs.
static func json_value(value: Variant) -> Variant:
	if value is Card:
		return value.id
	if value is Dictionary:
		var result := {}
		for key in value:
			result[str(key)] = json_value(value[key])
		return result
	if value is Array or value is PackedStringArray:
		var result: Array = []
		for item in value:
			result.append(json_value(item))
		return result
	if value is Vector2i or value is Vector2:
		return [value.x, value.y]
	if value is Color:
		return value.to_html()
	if value is StringName:
		return str(value)
	return value
