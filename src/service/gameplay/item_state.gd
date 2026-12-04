extends "res://src/service/gameplay/level_state.gd"

# 持有的道具：轉換牌區的道具依取得順序排列，各牌型目前的達成分數由貓點心提高，兩者跨關保留、開局時由 run_state.gd 重置。
# 這裡判定道具的賣出與使用資格、轉換牌的作用對象，並套用貓點心與各轉換牌的效果；購買與抽卡機見 run_state.gd。
const Items = preload("res://src/service/items/item_catalog.gd")
const Converts = preload("res://src/configs/convert_cards/convert_catalog.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const TreatRules = preload("res://src/service/treats/treat_rules.gd")

var items: Array = []
var hand_bonuses: Dictionary = Config.HAND_BONUSES
# 本局吃過的貓點心，依品項記錄次數，開局時由 run_state.gd 重置。
var eaten: Dictionary = {}

func items_full() -> bool:
	return items.size() >= Config.ITEM_LIMIT

# 操作階段與商店期間都可賣出持有的道具。
func can_handle_item(index: int) -> bool:
	return status in [Status.PLAYING, Status.LEVEL_CLEARED] and index >= 0 and index < items.size()

func sell_item(index: int) -> bool:
	if not can_handle_item(index):
		return false
	var income := ItemMarket.sell_price(items[index])
	transaction_started.emit("sell_item", {"index": index, "item": items[index], "income": income})
	items.remove_at(index)
	money += income
	transaction_completed.emit()
	return true

# 沒有作用對象的道具在操作階段與商店期間按下使用即生效，並保留至本輪結束。
func can_use_item(index: int) -> bool:
	return can_handle_item(index) and Items.target(items[index]).is_empty()

func use_item(index: int) -> bool:
	if not can_use_item(index):
		return false
	transaction_started.emit("use_item", {"index": index, "item": items[index]})
	_eat(items.pop_at(index))
	transaction_completed.emit()
	return true

func _eat(item: Dictionary) -> void:
	hand_bonuses = TreatRules.upgrade(hand_bonuses, item.id)
	eaten[item.id] = eaten.get(item.id, 0) + 1

# 有作用對象的轉換牌只在操作階段使用；會永久刪除牌的轉換牌在牌庫達下限時停用。
func can_target_item(index: int) -> bool:
	return status == Status.PLAYING and can_handle_item(index) and not Items.target(items[index]).is_empty() \
		and not blocked_by_floor(items[index])

func blocked_by_floor(item: Dictionary) -> bool:
	return Items.definition(item).get("deletes", false) and not deck.can_delete()

# 單一目標的判定：target 為作用的牌，炸藥包為場上的空格，貓跳台為要移動、還有落點的場上牌。
func can_apply_item(index: int, target: Variant) -> bool:
	if not can_target_item(index):
		return false
	var definition := Items.definition(items[index])
	match definition.target:
		"hand":
			return target is Card and hand.has(target)
		"board":
			return target is Card and board.values().has(target)
		"card":
			return target is Card and (hand.has(target) or board.values().has(target)) and _can_convert(definition, target)
		"cell":
			return target is Vector2i and not board.has(target) and not blast_cells(target).is_empty()
		"move":
			return target is Card and board.values().has(target) and not target.locked() and not jump_cells(index, target).is_empty()
	return false

# 先選牌再按使用：選取一至 limit 張互不重複、這張轉換牌都可以作用的牌；貓跳台選取要移動的一張牌，落點接著點選。
func can_apply_item_to(index: int, targets: Array) -> bool:
	if targets.is_empty() or not can_target_item(index):
		return false
	var limit: int = Items.definition(items[index]).get("limit", 1)
	return targets.size() <= limit and targets.all(func(target: Variant): return targets.count(target) == 1 and can_apply_item(index, target))

# 貓跳台的落點：場上的牌外圍 rings 圈以內的空格，以及還沒被壓住的其他幽靈。
func jump_cells(index: int, card: Card) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	occupied.assign(board.keys())
	var cells := BoardRules.get_placements(occupied, Items.definition(items[index]).rings)
	for cell in board:
		if board[cell] != card and coverable(cell):
			cells.append(cell)
	return cells

# 已有相同材質、印章或花色的牌不能再換；場上的紙箱換成計入容量的材質時，場上需要有空位；點數 +1 作用於任何牌。
func _can_convert(definition: Dictionary, card: Card) -> bool:
	if definition.has("seal"):
		return not card.has_seal(definition.seal)
	if definition.has("suit"):
		return card.suit != definition.suit
	if not definition.has("material"):
		return true
	if card.material == definition.material:
		return false
	var counted: bool = not Materials.MATERIALS[definition.material].get("uncounted", false)
	return not (board.values().has(card) and card.uncounted() and counted and is_board_full())

# 炸藥包放在空格時去除的牌：上下左右相鄰、沒有上鎖的牌。
func blast_cells(cell: Vector2i) -> Array:
	var cells: Array = []
	for direction in NEIGHBORS:
		var neighbor: Vector2i = cell + direction
		if board.has(neighbor) and not board[neighbor].locked():
			cells.append(neighbor)
	return cells

# 轉換牌生效，用掉後無法撤銷：targets 為作用的牌，炸藥包為 [空格]，貓跳台為 [要移動的牌, 落點]。
# 作用到場上時先確認前面的放牌、交換與挖牌。
func apply_item(index: int, targets: Array) -> bool:
	if not _can_apply(index, targets):
		return false
	var item: Dictionary = items[index]
	var definition := Items.definition(item)
	var detail := {"index": index, "item": item, "targets": targets}
	if item.id == "recycle":
		detail.income = Converts.recycle_income(targets[0].points())
	if definition.target == "cell":
		detail.removed = blast_cells(targets[0]).map(func(cell: Vector2i): return board[cell])
	transaction_started.emit("use_item", detail)
	items.remove_at(index)
	last_draw.clear()
	if definition.target in ["board", "cell", "move"] or targets.any(func(target: Variant): return board.values().has(target)):
		_confirm_history()
	match definition.target:
		"cell":
			for cell in blast_cells(targets[0]):
				_discard_removed(_remove(cell))
		"move":
			_jump(targets[0], targets[1])
		_:
			for card in targets:
				_convert(item.id, definition, card)
	transaction_completed.emit()
	return true

func _can_apply(index: int, targets: Array) -> bool:
	if not can_target_item(index):
		return false
	match Items.target(items[index]):
		"cell":
			return targets.size() == 1 and can_apply_item(index, targets[0])
		"move":
			return targets.size() == 2 and can_apply_item(index, targets[0]) and jump_cells(index, targets[0]).has(targets[1])
	return can_apply_item_to(index, targets)

# 作用在一張牌上的效果：換材質、蓋印章、換花色、點數 +1（K 接 A），或貓抓板與回收桶的永久刪除。
func _convert(id: String, definition: Dictionary, card: Card) -> void:
	if definition.has("material"):
		ledger.drop_material(card)
		ledger.drop_seals(card, card.set_material(definition.material))
	elif definition.has("seal"):
		ledger.drop_seals(card, card.stamp(definition.seal))
	elif definition.has("suit"):
		card.suit = definition.suit
	else:
		match id:
			"climb":
				card.rank = card.rank % Config.RANKS.size() + 1
			"scratch":
				_scratch(card)
			"recycle":
				deck.delete(_remove(board.find_key(card)))
				money += Converts.recycle_income(card.points())

# 貓抓板：永久刪除手牌，並在原槽位補抽一張。
func _scratch(card: Card) -> void:
	var index := hand.find(card)
	deck.delete(card)
	var drawn := _draw(1)
	if drawn.is_empty():
		hand.remove_at(index)
	else:
		hand[index] = drawn[0]

# 貓跳台：牌移到 cell，原格底下壓著的幽靈浮上來，落在幽靈上時把它壓住；移動不算去除，撲滿與金礦的帳跟著牌走。
func _jump(card: Card, cell: Vector2i) -> void:
	var from: Vector2i = board.find_key(card)
	board.erase(from)
	_surface(from)
	if board.has(cell):
		buried[cell] = board[cell]
	board[cell] = card
