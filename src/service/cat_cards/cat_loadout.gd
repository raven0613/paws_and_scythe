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
# 本關開始時的整局累積，供 Copy Cat 從零計算本關的計量。
var level_starts := {}

func select(selected: Array) -> bool:
	if not Catalog.valid_selection(selected):
		return false
	totals = _zero()
	level_starts = _zero()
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

func begin_level() -> void:
	settlements = 0
	level_starts = totals.duplicate()
	forms = Forms.assign(ids)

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
