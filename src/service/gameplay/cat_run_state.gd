extends "res://src/service/gameplay/item_state.gd"

# 貓牌在一局中的狀態與觸發：持有的貓牌與它們修改的規則、貓牌讀取的整局與本關紀錄、挖牌的計量與錢袋、
# 每關開始的門神貓、工匠貓與眼尖貓、結算時給的錢與扣的次數、違建貓的費用，以及過關時的成長、鍍金貓與廚師貓的贈與。
# run_state.gd 繼承本檔，在開局、結算與過關的流程中呼叫這些觸發。
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const CatLoadout = preload("res://src/service/cat_cards/cat_loadout.gd")
const CatRules = preload("res://src/service/cat_cards/rule_modifiers.gd")
const CatIncome = preload("res://src/service/cat_cards/cat_income.gd")
const ClearGrowth = preload("res://src/service/cat_cards/clear_growth.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Marks = preload("res://src/service/shop/mark_pick.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")

var cats = CatLoadout.new()
# 整局各牌型的達成次數：每次結算每一組得分牌型加一次，重新開始時歸零。
var hand_counts: Dictionary = {}
# 本關給貓牌讀取的紀錄：第 2 次結算的得分 second_score、本關是否已雙響 double_done，以及本關各牌型的得分次數 kind_counts。
var level_records: Dictionary = {}
# 本關開始時貓牌的發動，每筆為 {"id", "kind"}：placed 另有放下的印章牌 card，blocked 另有被擋住的格子 cell，
# crafted 另有加入手牌的材質牌 card，drawn 另有先抽的張數 count 與第一張 card。
var cat_openings: Array = []
# 最近一次結算後的貓牌變化：cat_upkeep 為扣次數，格式見 cat_loadout.gd 的 spend_charges；cat_income 為立即給的錢，格式見 cat_income.gd；
# sprawl_fees 為違建貓的費用，每筆為 {"id", "paid", "removed"}，removed 為錢不夠時拆除的牌。
var cat_upkeep: Dictionary = {}
var cat_income: Array = []
var sprawl_fees: Array = []
# 本關過關時的貓牌成長，格式見 clear_growth.gd；cat_gifts 為過關時的贈與，每筆為 {"id", "kind"}：
# gild 另有加上材質的牌 card 與材質 material，treat 另有產生的點心 item 與是否直接吃掉 eaten。進入下一關時清空。
var clear_growth: Dictionary = {}
var cat_gifts: Array = []

func board_limit() -> int:
	return CatRules.board_limit(cats.ids, cats.forms)

func settlement_limit() -> int:
	return CatRules.settlement_limit(cats.ids, cats.forms)

func discard_limit() -> int:
	return CatRules.discard_limit(cats.ids, cats.forms)

func swap_limit() -> int:
	return CatRules.swap_limit(cats.ids, cats.forms)

func dig_limit() -> int:
	return CatRules.dig_limit(cats.ids, cats.forms)

func mine_rate() -> int:
	return CatRules.mine_rate(cats.ids, cats.forms)

func ignores_capacity() -> bool:
	return CatRules.has_rule(cats.ids, cats.forms, "ignore_capacity")

func lone_uncounted() -> bool:
	return CatRules.has_rule(cats.ids, cats.forms, "lone_uncounted")

# 每關開始：貓牌依當下順序變身並記下起點，清空本關的紀錄與變化，抽出懸賞貓的牌型與鍍金貓的材質，手牌上限依貓牌規則決定。
func _begin_cats() -> void:
	cats.begin_level(_tallies())
	level_records = {"second_score": 0.0, "double_done": false, "kind_counts": {}}
	cats.draw("kind", _pick_kind)
	cats.draw("material", _pick_material)
	cat_openings = []
	cat_upkeep = {}
	cat_income = []
	sprawl_fees = []
	clear_growth = {}
	cat_gifts = []
	hand_limit = CatRules.hand_limit(cats.ids, cats.forms)

# 懸賞貓的牌型從八種牌型平均抽出；鍍金貓的材質依抽卡機的材質機率抽出。excluded 為前幾關抽過的項目。
static func _pick_kind(rng: RandomNumberGenerator, excluded: Array) -> String:
	var weights := {}
	for kind in Config.HAND_ORDER:
		if not excluded.has(kind):
			weights[kind] = 1
	return Weighted.pick(rng, weights)

static func _pick_material(rng: RandomNumberGenerator, excluded: Array) -> String:
	return Converts.DEFINITIONS[Marks.pick(rng, "material", excluded.map(func(material: String): return Converts.material_id(material)))].material

# 貓牌讀取的整局紀錄：本局的永久刪除數，連同待確認的部分，達成過的牌型種類數，以及吃過的貓點心個數與種類數。
func _tallies() -> Dictionary:
	var treats := 0
	for count in eaten.values():
		treats += count
	return {"deletions": deck.deleted + pending_deletions(), "kinds_reached": hand_counts.size(), "treats_eaten": treats, "treat_kinds": eaten.size()}

# 待確認的操作、累積計量與永久刪除也計入；missing_cards 為整副牌比標準牌庫少的張數，整副牌多於標準牌庫時為 0。
# steady_digs 為巧手貓本次計入的挖牌次數；整局累積的計量見 cat_loadout.gd。copied_ 開頭為 Copy Cat 從變身起的部分，
# reached_kinds 與 kinds_start 讓集郵貓連同本次新達成的牌型一起計算。
func cat_state() -> Dictionary:
	var tallies := _tallies()
	var state := {
		"hand_count": hand.size(), "settlements": cats.settlements,
		"swaps": operation_count("swap"), "digs": operation_count("dig"), "steady_digs": turn_gains.steady_digs,
		"discards_used": discard_limit() - discards_left, "discards_left": discards_left,
		"missing_cards": maxi(0, Config.DECK_SIZE - deck.cards.size() + pending_deletions()),
		"turns_after": turns_left - 1, "free_slots": maxi(0, board_limit() - board_count()),
		"recorded_score": level_records.second_score, "double_done": level_records.double_done,
		"played": played.duplicate(), "presets": presets.duplicate(),
		"reached_kinds": hand_counts.keys(), "kinds_start": cats.form_starts.kinds_reached,
		"money": money, "bounty_kind": cats.picks.kind, "gild_material": cats.picks.material, "favorite_kind": _favorite_kind(),
		"bags": _pending_bags().size(), "charges": cats.charges.duplicate(), "forms": cats.forms.duplicate(),
	}
	for key in ["deletions", "treats_eaten", "treat_kinds"]:
		state[key] = tallies[key]
		state["copied_" + key] = tallies[key] - cats.form_starts[key]
	state.merge(cats.measures({"razed_score": turn_gains.razed_score}))
	return state

# 貓牌說明讀取的狀態：cat_state 加上 preview 中編織貓計算的交錯牌數 weave_cards，以及過關後到下一關開始前為真的
# between_levels，此時只看本關的說明隱藏，避免商店顯示上一關的數值。
func cat_display(preview: Dictionary) -> Dictionary:
	var state := cat_state()
	state.weave_cards = CatIncome.crossings(preview.groups)
	state.between_levels = status == Status.LEVEL_CLEARED
	return state

# 依目前的貓牌規則與牌型記憶辨識 layout 上的牌型；流浪貓讓場上所有的牌都可以觸發高牌保底分。
func _evaluate(layout: Dictionary) -> Dictionary:
	return Scoring.evaluate(layout, CatRules.high_sources(cats.ids, cats.forms, layout, played), CatRules.extended_min(cats.ids, cats.forms), hand_bonuses, memory, CatRules.aging(cats.ids, cats.forms))

# 淘汰貓：每關第一次挖牌時，確認後永久刪除挖掉的牌；牌庫達下限時照常進入棄牌堆。
func dig_deletes() -> bool:
	return CatRules.has_rule(cats.ids, cats.forms, "first_dig_deletes") and deletion_room() > 0 \
		and level_digs == 0 and not history.any(func(action: Dictionary): return action.kind == "dig")

# 挖牌前後比較有效牌型：挖掉的牌屬於結算過的得分牌型、挖完後組數沒有減少時 steady 為真；
# 結算過的牌型因這次挖牌失效時，依失效前的原始分數記入 razed，參與過已獎勵牌型的牌不再獎勵。
func _dig_outcome(cell: Vector2i) -> Dictionary:
	var rest := board.duplicate()
	rest.erase(cell)
	var before: Array = _evaluate(board).groups
	var after: Array = _evaluate(rest).groups
	var kept := {}
	for group in after:
		kept[Memory.lineage(group, rest)] = true
	var razed: Array = []
	for group in before:
		var cards: Array = group.cells.map(func(spot: Vector2i): return board[spot])
		if group.streak > 0 and not kept.has(Memory.lineage(group, board)) and not cards.any(func(card: Card): return razed_cards.has(card)):
			razed.append({"amount": group.score, "cards": cards})
	var settled: bool = before.any(func(group: Dictionary): return group.streak > 0 and group.cells.has(cell))
	return {"steady": settled and after.size() >= before.size(), "razed": razed, "bags": _bags()}

# 這次挖牌得到的錢袋：每張挖寶貓與變成它的 Copy Cat 各一袋，列出得到錢袋的持有貓牌；待兌現的錢袋不超過剩下的耐久。
func _bags() -> Array:
	var bags: Array = []
	var pending := _pending_bags()
	for card in cats.charges:
		if Catalog.CARDS[card].rules.charge_use == "bag":
			var room: int = cats.charges[card] - pending.filter(func(id: String): return Forms.card(id, cats.forms) == card).size()
			bags.append_array(cats.holders(card).slice(0, maxi(0, room)))
	return bags

func _pending_bags() -> Array:
	var bags: Array = []
	for action in history:
		bags.append_array(action.get("bags", []))
	return bags

# 持有的貓牌中規則有 key 的，依持有順序排列。
func _holding(key: String) -> Array:
	return cats.ids.filter(func(id: String): return Forms.definition(id, cats.forms).get("rules", {}).has(key))

# 每關開始、預放之前的貓牌，依門神貓、工匠貓、眼尖貓的順序發動：門神貓在起始格放一張新的印章牌，算開局預放的牌，
# 起始格已有牌時記為被擋住；工匠貓在手牌加入一張新的材質牌；眼尖貓從抽牌堆頂端往下，先抽有材質或印章的牌。
# 新的牌點數與花色隨機，印章依稀有度、材質依抽卡機的機率抽出，永久加入整副牌；放上與抽到的牌依序記入 last_draw。
func _open_level() -> void:
	var cell: Vector2i = BoardConfig.INITIAL_CELL
	for id in _holding("gate"):
		if board.has(cell):
			cat_openings.append({"id": id, "kind": "blocked", "cell": cell})
			continue
		var card := _new_card()
		card.stamp(Converts.DEFINITIONS[Marks.pick(cats.rng, "seal", [])].seal)
		board[cell] = card
		presets.append(card)
		last_draw.append({"card": card, "remaining": deck.draw_pile.size(), "cell": cell})
		cat_openings.append({"id": id, "kind": "placed", "card": card})
	for id in _holding("craft"):
		var card := _new_card()
		card.set_material(_pick_material(cats.rng, []))
		hand.append(card)
		last_draw.append({"card": card, "remaining": deck.draw_pile.size()})
		cat_openings.append({"id": id, "kind": "crafted", "card": card})
	for id in _holding("marked_draw"):
		var marked: Array = deck.draw_pile.filter(func(card: Card): return not card.material.is_empty() or not card.seals.is_empty())
		marked.reverse()
		marked = marked.slice(0, Forms.definition(id, cats.forms).rules.marked_draw)
		for card in marked:
			deck.draw_pile.erase(card)
			hand.append(card)
			last_draw.append({"card": card, "remaining": deck.draw_pile.size()})
		if not marked.is_empty():
			cat_openings.append({"id": id, "kind": "drawn", "count": marked.size(), "card": marked[0]})

func _new_card() -> Card:
	return deck.create(cats.rng.randi_range(1, Config.RANKS.size()), cats.rng.randi_range(0, Config.SUITS.size() - 1))

# 結算時的貓牌：確認拆遷與雙響的累積，記下第 2 次結算的得分與各牌型的得分次數，兌現錢袋並給錢，扣有次數的貓牌的次數。
func _settle_cats(result: Dictionary) -> void:
	var double_take: bool = result.get("double_take", false)
	cats.commit({"razed_score": turn_gains.razed_score, "double_takes": 1 if double_take else 0})
	level_records.double_done = level_records.double_done or double_take
	if cats.settlements == 2:
		level_records.second_score = result.total
	for group in result.groups:
		if group.scoring:
			hand_counts[group.kind] = hand_counts.get(group.kind, 0) + 1
			level_records.kind_counts[group.kind] = level_records.kind_counts.get(group.kind, 0) + 1
	var bags := _cash_bags()
	cat_income = CatIncome.settlement(cats.ids, cats.forms, result, board, cats.picks.kind) + bags.incomes
	for income in cat_income:
		money += income.amount
	cat_upkeep = cats.spend_charges(bags.used)

# 兌現這次結算待確認的錢袋：還持有的挖寶貓每袋依自己的範圍擲出金額，賣掉的貓牌的錢袋消失；回傳各張的收入與各卡池 ID 用掉的錢袋數。
func _cash_bags() -> Dictionary:
	var cashed := {"incomes": [], "used": {}}
	var amounts := {}
	for id in _pending_bags():
		if not cats.ids.has(id):
			continue
		var card := Forms.card(id, cats.forms)
		var rules: Dictionary = Catalog.CARDS[card].rules
		amounts[id] = amounts.get(id, 0) + cats.rng.randi_range(rules.bag_min, rules.bag_max)
		cashed.used[card] = cashed.used.get(card, 0) + 1
	for id in amounts:
		cashed.incomes.append({"id": id, "amount": amounts[id]})
	return cashed

# 違建貓：結算後計入容量的牌每超過上限一張收 fee 元；錢不夠時不收，改為從計入容量、沒有上鎖的牌中隨機拆除超出的張數，
# 拆除屬於去除，照常釋放撲滿、兌現金礦並讓磁鐵回到手牌。Copy Cat 變成違建貓時依當下的張數再收一次。
func _charge_sprawl() -> void:
	sprawl_fees = []
	for id in _holding("ignore_capacity"):
		var excess := board_count() - board_limit()
		if excess <= 0:
			continue
		var fee: int = excess * Forms.definition(id, cats.forms).rules.fee
		if money >= fee:
			money -= fee
			sprawl_fees.append({"id": id, "paid": fee, "removed": []})
			continue
		var cells: Array = board.keys().filter(func(spot: Vector2i): return not board[spot].locked() and not board[spot].uncounted())
		var removed: Array = []
		for index in mini(excess, cells.size()):
			var card := _remove(cells.pop_at(cats.rng.randi_range(0, cells.size() - 1)))
			_discard_removed(card)
			removed.append(card)
		sprawl_fees.append({"id": id, "paid": 0, "removed": removed})

# 過關時的成長：守成貓與歷練貓依本關判定，見 clear_growth.gd；同時累計過關次數。
func _grow_cats() -> void:
	var clean: bool = memory.clean()
	cats.accrue({ClearGrowth.CLEAN_MEASURE: 1 if clean else 0, "cleared_levels": 1})
	clear_growth = ClearGrowth.plan(cats.ids, cats.forms, board, swapped, memory.scored, clean)
	for entry in clear_growth.cards:
		entry.card.bonus += entry.amount

# 過關後進入商店前的貓牌：鍍金貓與廚師貓的贈與，Copy Cat 變回原樣；回傳過關時給的錢，列入過關獎勵的貓牌列。
func _clear_cats(result: Dictionary) -> Array:
	_bestow()
	var incomes := CatIncome.clear(cats.ids, cats.forms, result, board, hand_counts, turns_left, ledger.nuggets, mine_rate())
	cats.finish_level()
	return incomes

# 鍍金貓從沒有材質的單張孤島牌中隨機選一張加上本關的材質，每張鍍金貓各選一張不同的牌；
# 廚師貓產生本關得分次數最多的牌型的貓點心，同樣多時取階級高的，轉換牌區已滿時直接吃掉。
func _bestow() -> void:
	var lone: Array = board.keys().filter(func(cell: Vector2i): return _alone(board, cell) and board[cell].material.is_empty()) \
		.map(func(cell: Vector2i): return board[cell])
	var favorite := _favorite_kind()
	for id in cats.ids:
		var rules: Dictionary = Forms.definition(id, cats.forms).get("rules", {})
		if rules.has("gild") and not lone.is_empty():
			var card: Card = lone.pop_at(cats.rng.randi_range(0, lone.size() - 1))
			ledger.drop_material(card)
			ledger.drop_seals(card, card.set_material(cats.picks.material))
			cat_gifts.append({"id": id, "kind": "gild", "card": card, "material": cats.picks.material})
		if rules.has("cook") and not favorite.is_empty():
			var item := {"kind": "treat", "id": favorite}
			var eaten := items_full()
			if eaten:
				_eat(item)
			else:
				items.append(item)
			cat_gifts.append({"id": id, "kind": "treat", "item": item, "eaten": eaten})

# 本關得分次數最多的牌型，同樣多時取階級高的；本關沒有得分牌型時為空字串。
func _favorite_kind() -> String:
	var counts: Dictionary = level_records.kind_counts
	var best := ""
	for kind in Config.HAND_ORDER:
		if counts.get(kind, 0) > counts.get(best, 0):
			best = kind
	return best
