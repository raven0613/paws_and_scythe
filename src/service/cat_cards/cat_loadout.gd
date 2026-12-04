extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
# 整局已確認的累積計量：挖牌讓結算過的牌型失效時該組原始分數的合計 razed_score、
# 本關有牌型得分而且每次結算都保留上次結算牌型的過關次數 clean_levels、過關次數 cleared_levels，
# 以及每關第一次有新出的牌同時參與兩組不同種類得分牌型的次數 double_takes。重新開局時歸零，跨關保留。
const RUN_MEASURES = ["razed_score", "clean_levels", "cleared_levels", "double_takes"]
# 只計算取得貓牌之後的累積計量：取得時以當下的整局累積作為起點，賣掉再取得時重新起算；其餘計量追溯整局。
const HELD_MEASURES = ["clean_levels", "cleared_levels", "double_takes"]
var ids: Array = []
# Copy Cat 本關變成的對象，每關開始時依當下順序決定，關卡結束後清空。
var forms: Dictionary = {}
var settlements := 0
var totals := {}
# Copy Cat 開始變成目前這張貓牌時的整局累積，另記下 run_state 傳入的整局紀錄，例如當時的永久刪除數；
# copied 為 Copy Cat 上一關變成的貓牌，連續變成同一張時沿用同一個起點，變成別張或維持原樣時重新起算。
var form_starts := {}
var copied := ""
# 讀取 HELD_MEASURES 的貓牌取得時的整局累積。
var held_starts := {}
# 有次數的貓牌剩下的次數，以貓牌 ID 為 key，例如九命貓的命與挖寶貓的耐久；變成這張貓牌的 Copy Cat 與原牌共用同一份次數。
# 取得時補滿。
var charges := {}
# 貓牌自己的亂數：每關指定的項目與挖寶貓的錢袋金額，開局時由 run_state 設定種子。
var rng := RandomNumberGenerator.new()
# 每關依家族抽出的項目，例如懸賞貓的牌型 kind 與鍍金貓的材質 material；history 為各家族最近 PICK_MEMORY 關抽過的項目。
var picks := {}
var pick_history := {}

func select(selected: Array) -> bool:
	if not Catalog.valid_selection(selected):
		return false
	totals = _zero()
	form_starts = _zero()
	held_starts = _zero()
	copied = ""
	ids = []
	charges = {}
	picks = {}
	pick_history = {}
	for id in selected:
		add(id)
	forms = {}
	settlements = 0
	return true

func is_full() -> bool:
	return ids.size() >= Catalog.MAX_EQUIPPED

# 新取得的貓牌排在最後，沿用整局已確認的累積計量；讀取 HELD_MEASURES 的貓牌從取得時起算。
func add(id: String) -> bool:
	if not Catalog.valid_selection(ids + [id]):
		return false
	ids.append(id)
	var measure: String = Catalog.CARDS[id].get("measure", "")
	if HELD_MEASURES.has(measure):
		held_starts[measure] = totals[measure]
	var count: int = Catalog.CARDS[id].get("rules", {}).get("charges", 0)
	if count > 0:
		charges[id] = count
	return true

func remove(id: String) -> bool:
	if not ids.has(id):
		return false
	ids.erase(id)
	forms.erase(id)
	if Catalog.CARDS[id].get("rules", {}).has("copy"):
		copied = ""
	return true

func can_reorder(ordered: Array) -> bool:
	if ordered.size() != ids.size() or not Catalog.valid_selection(ordered):
		return false
	if not ordered.all(func(id): return ids.has(id)):
		return false
	return true

func reorder(ordered: Array) -> bool:
	if not can_reorder(ordered):
		return false
	ids = ordered.duplicate()
	return true

# starts 為本關開始時 run_state 的整局紀錄，例如本局已確認的永久刪除數，供 Copy Cat 從變身起計算。
func begin_level(starts: Dictionary) -> void:
	settlements = 0
	forms = Forms.assign(ids)
	var form: String = "" if forms.is_empty() else forms.values()[0]
	if not Forms.continues(form, copied):
		form_starts = totals.duplicate()
		form_starts.merge(starts, true)
	copied = form

# 目前形態是 card 的持有貓牌：原牌與變成它的 Copy Cat。
func holders(card: String) -> Array:
	return ids.filter(func(id: String): return Forms.card(id, forms) == card)

# 抽出本關的項目，結果記在 picks；pick(rng, excluded) 依家族自己的機率抽出一項，excluded 為這個家族前 PICK_MEMORY 關抽過的項目。
func draw(family: String, pick: Callable) -> void:
	var history: Array = pick_history.get(family, [])
	picks[family] = pick.call(rng, history)
	pick_history[family] = (history + [picks[family]]).slice(-Catalog.PICK_MEMORY)

# 每次結算後扣次數：charge_use 為 settlement 的貓牌每張持有各扣一次，bag 的貓牌依 bags 列出的這次兌現的錢袋數扣。
# 次數用完時原牌消失、變成它的 Copy Cat 變回原樣。回傳 charges 列出還有次數的貓牌、對應的卡池 ID 與剩下的次數，
# expired 為消失的貓牌，reverted 為變回原樣的 Copy Cat，previous 為扣次數前的持有順序。
func spend_charges(bags: Dictionary) -> Dictionary:
	var upkeep := {"charges": [], "expired": [], "reverted": [], "previous": ids.duplicate()}
	for card in charges:
		var owners := holders(card)
		var use: int = owners.size() if Catalog.CARDS[card].rules.charge_use == "settlement" else bags.get(card, 0)
		if owners.is_empty() or use == 0:
			continue
		charges[card] = maxi(0, charges[card] - use)
		for holder in owners:
			if charges[card] > 0:
				upkeep.charges.append({"id": holder, "card": card, "left": charges[card]})
			elif holder == card:
				ids.erase(card)
				upkeep.expired.append(card)
			else:
				forms.erase(holder)
				upkeep.reverted.append(holder)
	return upkeep

func finish_level() -> void:
	forms = {}

# gains 為這次結算確認的累積計量。
func commit(gains: Dictionary = {}) -> void:
	settlements += 1
	accrue(gains)

func accrue(gains: Dictionary) -> void:
	for key in gains:
		totals[key] += gains[key]

# 貓牌讀取的累積計量，pending 為本次結算待確認的部分；copied_ 開頭為 Copy Cat 從開始變成目前這張貓牌起的累積。
func measures(pending: Dictionary) -> Dictionary:
	var result := {}
	for key in RUN_MEASURES:
		var total: float = totals[key] + pending.get(key, 0)
		result[key] = total - held_starts[key]
		result["copied_" + key] = total - form_starts[key]
	return result

static func _zero() -> Dictionary:
	var zero := {}
	for key in RUN_MEASURES:
		zero[key] = 0
	return zero
