extends Node

# 選牌模式的操作與演出：挖牌、交換、描圖，以及轉換牌作用在牌或空格上。gameplay 在可操作時轉交點擊；
# 動作開始時送出 started，結束時送出 finished，deal 為真時接著補牌；交換選好第一張時送出 selection_changed。
signal started
signal finished(deal: bool)
signal selection_changed

const TargetMode = preload("res://src/scripts/gameplay/target_mode.gd")
const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")

var targets := TargetMode.new()
var _game: RefCounted
var _views: Dictionary
var _hand: Control
var _area: Control
var _animator: Node
var _economy: Node

func setup(game: RefCounted, views: Dictionary, hand: Control, area: Control, animator: Node, economy: Node) -> void:
	_game = game
	_views = views
	_hand = hand
	_area = area
	_animator = animator
	_economy = economy

# 轉換牌模式點擊可以作用的牌即生效；其餘時候點擊手牌切換選取，選取描圖紙時點擊場上的牌描圖，挖牌與交換作用於場上可以作用的牌。
func request(view: Control) -> void:
	if targets.kind == &"item":
		if targets.allows(_game, view.card):
			await _apply(view.card, view)
		return
	if _game.hand.has(view.card):
		_hand.select_card(view)
		return
	var cell: Vector2i = _game.board.find_key(view.card)
	var tracer: RefCounted = _tracer()
	if not targets.is_active() and tracer != null and _game.can_trace(tracer, cell):
		await trace(_views[tracer], cell)
		return
	if not targets.allows(_game, view.card):
		return
	if targets.kind == &"remove":
		var money: int = _game.money
		if _game.dig(cell):
			started.emit()
			_collect(view, money)
			await _leave_board([view])
			finished.emit(false)
	elif targets.swap_first == null:
		targets.swap_first = cell
		selection_changed.emit()
	elif targets.swap_first == cell:
		targets.swap_first = null
		selection_changed.emit()
	else:
		var first: Control = _views[_game.board[targets.swap_first]]
		var swapped: bool = _game.swap(targets.swap_first, cell)
		targets.swap_first = null
		if swapped:
			started.emit()
			await _animator.play_swap(first, view)
			finished.emit(false)
		else:
			selection_changed.emit()

# 作用於空格的轉換牌點選待放格生效。
func request_cell(cell: Vector2i) -> void:
	if targets.picks_cell(_game) and targets.allows(_game, cell):
		await _apply(cell, null)

# 選牌模式中可以作用的牌維持原樣並在 Hover 顯示提示，其餘手牌與場上的牌變暗；拖曳手牌只在一般出牌時開放。
func refresh_views(active: bool) -> void:
	for card in _views:
		var view: Control = _views[card]
		var allowed := targets.allows(_game, card)
		view.draggable = active and not targets.is_active() and _game.hand.has(card)
		var on_board: bool = _game.board.values().has(card)
		view.dimmed = targets.is_active() and not allowed and not (targets.picks_cell(_game) and on_board)
		view.description_text = targets.hint(_game, card) if allowed else ""
	var tracer: RefCounted = _tracer()
	for cell in _game.board:
		var view: Control = _views[_game.board[cell]]
		var traceable: bool = not targets.is_active() and tracer != null and _game.can_trace(tracer, cell)
		view.selection_enabled = active and (targets.allows(_game, _game.board[cell]) or traceable)
		if traceable:
			view.description_text = UI.TRACE_HINT
	for card in _views:
		var box := -1
		if card.free_operation() and _game.board.values().has(card):
			box = 1 if _game.free_ready(card) else 0
		_views[card].set_status(_game.ledger.savings.get(card, 0.0), _game.ledger.nuggets.get(card, 0), box)

# 轉換牌與目標一起消失或生效：永久刪除的牌抬起後旋轉縮小，炸藥包去除的牌沿挖牌的拋物線退場，磁鐵牌飛回手牌，
# 蓋上材質或印章的牌彈跳一次；回收桶的收入與金礦的金錢從牌飛向金錢。作用於手牌時接著補牌。
func _apply(target: Variant, view: Control) -> void:
	var index := targets.item_index
	var definition := Items.definition(_game.items[index])
	var deal: bool = target is RefCounted and _game.hand.has(target)
	var blasted: Array = _game.blast_cells(target).map(func(cell: Vector2i): return _views[_game.board[cell]]) if target is Vector2i else []
	var money: int = _game.money
	if not _game.apply_item(index, target):
		return
	targets.clear()
	started.emit()
	var vanish: Tween = _area.get_view(index).play_vanish()
	_collect(view if view != null else blasted.front(), money)
	if definition.get("deletes", false):
		await _animator.play_delete(view)
		_views.erase(view.card)
		view.queue_free()
	elif not blasted.is_empty():
		await _leave_board(blasted)
	else:
		view.refresh_marks()
		await _animator.play_pop(view)
	if vanish.is_running():
		await vanish.finished
	finished.emit(deal)

# 離開場上的牌：回到手牌的磁鐵牌飛進手牌槽位，其餘沿挖牌的拋物線退場，全部完成後返回。
func _leave_board(views: Array) -> void:
	var motions: Array = []
	for view in views:
		if _game.hand.has(view.card):
			motions.append(_animator.play_place.bind(view, _hand.card_destination(_game.hand.find(view.card))))
		else:
			motions.append(_animator.play_dig.bind(view))
	await _animator.play_together(motions)

# 金錢增加時，金幣從來源牌飛向金錢。
func _collect(source: Control, before: int) -> void:
	_economy.collect_from(source, _game.money - before)

# 恰好選取一張描圖紙時，場上的牌可以點選來描圖。
func _tracer() -> RefCounted:
	var selected: Array = _hand.get_selected_cards()
	return selected[0] if selected.size() == 1 and selected[0].material_rule("traces", false) else null

# 描圖紙到 cell 的牌上描圖再回到手牌原本的槽位，整段由手牌排版交給動作接手。點選時從選取時抬高的位置飛過去，
# 拖曳時 release 為放開時的高度 lift 與角度 tilt；觸到目標時換上對方的點數與花色。
func trace(view: Control, cell: Vector2i, release := {}) -> void:
	if not _game.trace(view.card, cell):
		return
	_hand.hold(view)
	started.emit()
	_hand.clear_selection()
	var target: Transform2D = _views[_game.board[cell]].get_global_transform_with_canvas()
	var slot: Transform2D = _hand.card_destination(_game.hand.find(view.card))
	await _animator.play_trace(view, target, slot, view.set_card.bind(view.card), release)
	_hand.hold(null)
	finished.emit(false)
