extends SceneTree

const Run = preload("res://src/service/gameplay/run_state.gd")
const Recorder = preload("res://src/service/run_records/run_recorder.gd")
const Delta = preload("res://src/service/run_records/state_delta.gd")
const Format = preload("res://src/service/run_records/record_json.gd")
const Store = preload("res://src/service/run_records/record_store.gd")
const RecordConfig = preload("res://src/configs/run_records/record_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const Shop = preload("res://src/service/shop/shop_state.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Treats = preload("res://src/configs/treats/treat_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Empty = preload("res://tests/support/empty_board.gd")
var failures := 0

func _init() -> void:
	_test_delta()
	_test_actions()
	_test_economy()
	_test_items()
	_test_conversions()
	_test_effects()
	_test_lifecycle()
	_test_observer()
	_test_storage()
	print("Run record tests: %d failures" % failures)
	quit(1 if failures else 0)

func _test_delta() -> void:
	var previous := {"list": [1, 2, 3], "map": {"a": 5, "b": 8, "c": 9, "d": 7}, "fixed": 10}
	var current := {"list": [1, 4, 3], "map": {"b": 10, "c": 9, "d": 7}, "fixed": 10}
	var changes := Delta.between(previous, current)
	_check(changes.splice.list == [1, 1, [4]], "Array delta retains the unchanged prefix and suffix")
	_check(changes.update.map == {"b": 10} and changes.remove.map == ["a"], "Dictionary delta contains only changed keys")
	_check(Delta.apply(previous, changes) == current and previous.map.has("a"), "Replay preserves the previous state")
	_check(Delta.between(current, current).is_empty(), "Unchanged state has an empty delta")

func _test_actions() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	var original: Array = log.document().initial_state.hand.duplicate()
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	game.swap(Vector2i.ZERO, Vector2i.RIGHT)
	game.undo()
	game.discard([game.hand[0]])
	var count: int = log.document().events.size()
	game.preview()
	game.preview()
	game.discard([])
	_check(log.document().events.size() == count, "Previews and rejected actions create no events")
	var result: Dictionary = game.settle()
	var doc: Dictionary = log.document()
	var event: Dictionary = doc.events.back()
	_check(event.kind == "settle" and event.detail.result.total == result.total, "Committed score is recorded exactly once")
	_check(_state_at(doc, event.id - 1).hand.size() < _state_at(doc, event.id).hand.size(), "Settlement preserves pre-refill hand")
	_check(doc.initial_state.hand == original, "Snapshots are immutable")
	_check(doc.summary.actions.swap.executed == 1 and doc.summary.actions.swap.retained == 0, "Undo excludes refunded operations from retained counts")
	_check(doc.events[4].detail.undo_event == doc.events[3].id, "Undo links to its operation")
	_check(not doc.events[1].has("before") and not doc.events[1].has("after"), "Action records contain only state changes")
	_check(doc.summary.levels[0].settlements == 1, "Summary counts actual settlements")

func _test_economy() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED, ["combo"], "test")
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	game.score = game.target()
	game.settle()
	game.open_shop()
	var id: String = game.shop.offers[0]
	game.sell("combo")
	game.money = Market.price(id)
	_check(game.buy(0), "Purchase fixture is affordable")
	game.sell(id)
	game.money = game.shop.reroll_cost()
	game.reroll()
	game.advance()
	Empty.clear(game)
	var doc: Dictionary = log.document()
	_check(doc.mode == "test", "Test runs are marked")
	_check(doc.events.filter(func(e): return e.kind == "shop_open").size() == 1, "Initial shop inventory is recorded")
	var sale: Dictionary = doc.events.filter(func(e): return e.kind == "sell")[0]
	_check(_state_at(doc, sale.id - 1).phase == "shop" and _state_at(doc, sale.id - 1).level == 1, "Sale retains shop and cleared level")
	_check(doc.summary.levels.size() == 2, "Started levels include unfinished levels")
	_check(doc.summary.levels[0].income.reward == game_reward(doc), "Reward breakdown is counted once")
	_check(doc.summary.money.purchase == Market.price(id), "Purchase expense is attributed")

func _test_items() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	var market = Shop.new()
	var seed_value := Rules.TEST_SEED
	for offset in Rules.TEST_SAMPLES:
		seed_value = Rules.TEST_SEED + offset
		market.rng.seed = seed_value
		market.open([])
		if market.item_offers.all(func(item: Dictionary): return item.get("kind") == "treat"):
			break
	if not market.item_offers.all(func(item: Dictionary): return item.get("kind") == "treat"):
		_check(false, "Shop fixture needs two available treats")
		return
	var kept: Dictionary = market.item_offers[0]
	var eaten: Dictionary = market.item_offers[1]
	game.start(seed_value, [], "test", [kept])
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	game.score = game.target()
	game.settle()
	game.open_shop()
	var spent := ItemMarket.price(kept) + ItemMarket.price(eaten)
	game.buy_item(0, false)
	game.buy_item(1, true)
	game.advance()
	Empty.clear(game)
	game.use_item(0)
	game.sell_item(0)
	var doc: Dictionary = log.document()
	_check(doc.summary.money.purchase == spent, "Item purchases count as purchase expense")
	_check(doc.summary.money.sale == ItemMarket.sell_price(kept), "Item sales count as sale income")
	_check(doc.summary.items.treat[kept.id] == {"bought": 1, "used": 1, "sold": 1}, "Treats track purchases, uses and sales")
	_check(doc.summary.items.treat[eaten.id] == {"bought": 1, "used": 1, "sold": 0}, "Buying for immediate use counts as a use")
	var purchases: Array = doc.events.filter(func(event): return event.kind == "buy_item")
	var purchase: Dictionary = purchases.front()
	var immediate: Dictionary = purchases.back()
	var offered := _state_at(doc, purchase.id - 1)
	var bought := _state_at(doc, purchase.id)
	var used_now := _state_at(doc, immediate.id)
	_check(offered.item_offers[purchase.detail.slot].id == kept.id and purchase.detail.item == kept, "Purchase identifies the offer")
	_check(not purchase.detail.used and bought.items == [kept, kept], "Stored purchase adds one item")
	_check(immediate.detail.used and used_now.items == bought.items, "Immediate use preserves the full inventory")
	_check(used_now.hand_bonuses[eaten.id] == bought.hand_bonuses[eaten.id] + Treats.upgrade(eaten.id), "Immediate use applies the catalog upgrade")
	var final := _state_at(doc)
	_check(final.items.is_empty() and final.hand_bonuses == game.hand_bonuses, "Replay preserves inventory and upgrades across levels")
	_check(final.hand_bonuses[kept.id] == Rules.HAND_BONUSES[kept.id] + Treats.upgrade(kept.id), "Inventory use upgrades the recorded hand")

# 轉換牌記錄目標卡牌 ID、補抽與收入；整副牌的變動可從逐筆狀態還原。
func _test_conversions() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED, [], "test", [{"kind": "convert", "id": "scratch"}, {"kind": "convert", "id": "recycle"}])
	Empty.clear(game)
	var shredded: RefCounted = game.hand[0]
	game.apply_item(0, [shredded])
	game.place(game.hand[0], Vector2i.ZERO)
	var recycled: RefCounted = game.board[Vector2i.ZERO]
	game.apply_item(0, [recycled])
	var doc: Dictionary = log.document()
	var uses: Array = doc.events.filter(func(event): return event.kind == "use_item")
	_check(uses[0].detail.targets == [shredded.id] and uses[0].detail.draws.size() == 1, "Scratch records its targets and the replacement draw")
	_check(uses[1].detail.targets == [recycled.id] and uses[1].detail.draws.is_empty(), "Recycle records its targets without a draw")
	var final := _state_at(doc)
	var ids: Array = final.deck.map(func(card): return card.id)
	_check(final.deck.size() == Rules.DECK_SIZE - 2 and not ids.has(shredded.id) and not ids.has(recycled.id), "Replay removes deleted cards from the deck")
	_check(final.board.is_empty() and final.hand == game.hand.map(func(card): return card.id), "Replay keeps hand and board as card IDs")
	var income := Converts.recycle_income(recycled.points())
	_check(doc.summary.money.conversion == income and final.money == Rules.STARTING_MONEY + income, "Recycle income is tracked separately")
	_check(doc.summary.items.convert.scratch.used == 1 and doc.summary.items.convert.recycle.used == 1, "Conversion uses are counted per item")

func game_reward(doc: Dictionary) -> int:
	var settlement: Dictionary = doc.events.filter(func(e): return e.kind == "settle")[0]
	return _state_at(doc, settlement.id).reward.total

func _test_effects() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED, ["matching", "copy"])
	Empty.clear(game)
	# A pair uses the same rank across two suits.
	game.hand = [game.deck.cards[0], game.deck.cards[Rules.RANKS.size()]]
	game.place(game.hand[0], Vector2i.ZERO)
	game.place(game.hand[0], Vector2i.RIGHT)
	game.settle()
	var cats: Dictionary = log.document().summary.cats
	_check(cats.matching.held_settlements == 1 and cats.matching.effective_settlements == 1, "Effective settlements count each settlement once")
	_check(cats.matching.effect_rows == 1 and cats.copy.effect_rows == 1, "Copy Cat records its own rows in its copied form")
	_check(cats.copy.effective_settlements == 1 and cats.copy.rule_settlements == 0, "Copied numeric form counts as effective instead of a rule")
	_check(log.document().summary.patterns.pair.settlement_rate == 1.0, "Pattern occurrence uses settlement denominator")
	game.hand = [game.deck.cards[1]]
	game.place(game.hand[0], Vector2i.DOWN)
	game.settle()
	var patterns: Dictionary = log.document().summary.patterns
	_check(patterns.pair.settlements == 2 and patterns.pair.new_groups == 1, "Persistent pair scores twice but is formed once")
	_check(log.document().summary.levels[0].cats.matching.effective_settlements == 2, "Cat activation is available per level")
	var doc: Dictionary = log.document()
	var settles: Array = doc.events.filter(func(e): return e.kind == "settle")
	var first_group: Dictionary = settles.front().detail.result.groups[0]
	var next_group: Dictionary = settles.back().detail.result.groups[0]
	_check(first_group.group_id == next_group.group_id and doc.group_definitions.size() == 1, "Repeated settlements reference one group definition")
	var definition: Dictionary = doc.group_definitions[first_group.group_id]
	_check(definition.kind == "pair" and definition.cards == [0, Rules.RANKS.size()], "Group identity retains the ordered physical cards")
	var encoded: Dictionary = JSON.parse_string(Format.stringify(doc))
	_check(encoded == JSON.parse_string(JSON.stringify(doc, "", false, true)), "Nested Copy effects and all fields survive JSON export")


func _test_lifecycle() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	game.place(game.hand[0], Vector2i.ZERO)
	var first: String = log.document().run_id
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	_check(log.document().run_id != first, "Runs have distinct identities")
	_check(log.document().events.size() == 1 and log.document().outcome == "in_progress", "A new run starts a fresh record")
	game.turns_left = 1
	game.place(game.hand[0], Vector2i.ZERO)
	game.settle()
	_check(log.document().outcome == "lost", "Failure is retained")
	_check(_state_at(log.document()).loss_reason != "", "Loss reason survives export")
	var exported: Dictionary = log.document()
	exported.events.clear()
	_check(not log.document().events.is_empty(), "Consumers cannot mutate the recorder")
	var winner = Run.new()
	var winning_log = Recorder.new(winner)
	winner.start(Rules.TEST_SEED)
	Empty.clear(winner)
	winner.level = Rules.LEVEL_TARGETS.size()
	winner.score = winner.target()
	winner.place(winner.hand[0], Vector2i.ZERO)
	winner.settle()
	_check(winning_log.document().outcome == "won", "Final clear is a win")
	_check(winning_log.document().summary.money.reward == 0, "Final clear creates no reward")

func _test_observer() -> void:
	var observed = Run.new()
	var control = Run.new()
	var log = Recorder.new(observed)
	observed.start(Rules.TEST_SEED, ["combo", "compact"])
	Empty.clear(observed)
	control.start(Rules.TEST_SEED, ["combo", "compact"])
	Empty.clear(control)
	for game in [observed, control]:
		game.discard(game.hand.slice(0, Rules.MAX_DISCARD))
		game.place(game.hand[0], Vector2i.ZERO)
		game.settle()
		game.open_shop()
	var ids := func(cards: Array): return cards.map(func(card): return card.id)
	_check(ids.call(observed.hand) == ids.call(control.hand) and observed.deck.rng.state == control.deck.rng.state, "Recording preserves deck randomness")
	_check(observed.shop.offers == control.shop.offers and observed.shop.rng.state == control.shop.rng.state, "Recording preserves shop randomness")
	_check(observed.score == control.score, "Recording preserves scoring")
	observed.reorder_cats(["compact", "combo"])
	var event: Dictionary = log.document().events.back()
	_check(_state_at(log.document(), event.id - 1).cats == ["combo", "compact"] and _state_at(log.document()).cats == ["compact", "combo"], "Reordering captures both orders")
	_check(log.document().summary.cats.compact.rule_settlements == 1, "Passive rule presence is separate from numerical activation")

func _test_storage() -> void:
	var game = Run.new()
	var log = Recorder.new(game)
	game.start(Rules.TEST_SEED)
	Empty.clear(game)
	var directory: String = "/tmp/paws-record-tests-" + log.document().run_id
	_check(Store.save(log.document(), directory) == OK, "Checkpoint can be saved")
	game.place(game.hand[0], Vector2i.ZERO)
	_check(Store.save(log.document(), directory) == OK, "Checkpoint replaces the previous revision")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(RecordConfig.FILE_NAME)))
	_check(saved.events.size() == 2 and _state_at(saved).board.size() == 1, "Saved file contains the latest immutable state")
	_check(saved.rules_hash == log.document().rules_hash, "Saved rule version matches the run")
	game.start(Rules.TEST_SEED)
	_check(Store.save(log.document(), directory) == OK, "The next run can be saved")
	saved = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(RecordConfig.FILE_NAME)))
	_check(DirAccess.get_files_at(directory) == PackedStringArray([RecordConfig.FILE_NAME]) and saved.run_id == log.document().run_id, "A new run replaces the previous run's file")

func _state_at(doc: Dictionary, event_id: int = -1) -> Dictionary:
	var state: Dictionary = doc.initial_state
	var count: int = doc.events.size() if event_id < 0 else event_id
	for index in range(1, count):
		state = Delta.apply(state, doc.events[index].changes)
	return state

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
