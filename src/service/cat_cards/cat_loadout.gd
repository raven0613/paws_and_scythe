extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
# 整局已確認的累積計量：成功的交換與挖牌 operations、有效牌型組數沒有減少的挖牌 steady_digs、
# 挖牌讓結算過的牌型失效時該組原始分數的合計 razed_score、上次結算的牌型全部保留或升階的結算 intact_settlements、
# 觸發高牌保底分的牌 high_triggers。重新開局時歸零，跨關保留。
const RUN_MEASURES = ["operations", "steady_digs", "razed_score", "intact_settlements", "high_triggers"]
var ids: Array = []
# Copy Cat 本關變成的對象，每關開始時依當下順序決定，關卡結束後清空。
var forms: Dictionary = {}
var settlements := 0
var totals := {}
# Copy Cat 開始變成目前這張貓牌時的整局累積，另以 deletions 記下當時的永久刪除數；
# copied 為 Copy Cat 上一關變成的貓牌，連續變成同一張時沿用同一個起點，變成別張或維持原樣時重新起算。
var form_starts := {}
var copied := ""

func select(selected: Array) -> bool:
	if not Catalog.valid_selection(selected):
		return false
	totals = _zero()
	form_starts = _zero()
	copied = ""
	ids = selected.duplicate()
	forms = {}
	settlements = 0
	return true

func is_full() -> bool:
	return ids.size() >= Catalog.MAX_EQUIPPED

# 新取得的貓牌排在最後，沿用整局已確認的累積計量。
func add(id: String) -> bool:
	if not Catalog.valid_selection(ids + [id]):
		return false
	ids.append(id)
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

# deletions 為本關開始時本局已確認的永久刪除數。
func begin_level(deletions: int) -> void:
	settlements = 0
	forms = Forms.assign(ids)
	var form: String = "" if forms.is_empty() else forms.values()[0]
	if not Forms.continues(form, copied):
		form_starts = totals.duplicate()
		form_starts.deletions = deletions
	copied = form

func finish_level() -> void:
	forms = {}

# gains 為這次結算確認的累積計量。
func commit(gains: Dictionary = {}) -> void:
	settlements += 1
	for key in gains:
		totals[key] += gains[key]

static func _zero() -> Dictionary:
	var zero := {}
	for key in RUN_MEASURES:
		zero[key] = 0
	return zero
