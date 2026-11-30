extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
var ids: Array = []
# Copy Cat 本關變成的對象，每關開始時依當下順序決定，關卡結束後清空。
var forms: Dictionary = {}
var settlements := 0
var operations := 0
# 本關開始時整局已確認的操作數，供 Copy Cat 從零計算本關操作。
var level_start := 0

func select(selected: Array) -> bool:
	if not Catalog.valid_selection(selected):
		return false
	operations = 0
	level_start = 0
	ids = selected.duplicate()
	forms = {}
	settlements = 0
	return true

func is_full() -> bool:
	return ids.size() >= Catalog.MAX_EQUIPPED

# 新取得的貓牌排在最後，沿用整局已確認的操作累積。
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
	level_start = operations
	forms = Forms.assign(ids)

func finish_level() -> void:
	forms = {}

func commit(confirmed_operations: int = 0) -> void:
	settlements += 1
	operations += confirmed_operations
