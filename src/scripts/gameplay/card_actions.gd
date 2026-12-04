extends Node

# 點選與選牌模式的操作與演出：一般出牌時點擊切換手牌與場上的選取，只選取一張描圖紙時點擊場上的牌描圖；
# 挖牌、交換與轉換牌作用於先選好的牌，或在選牌模式中點選目標。gameplay 在可操作時轉交點擊、按鈕與空白處的點按；
# 選牌模式改變時送出 mode_changed，動作開始時送出 started，結束時送出 finished，deal 為真時接著發出補抽的牌。
signal mode_changed
signal started
signal finished(deal: bool)

const TargetMode = preload("res://src/scripts/gameplay/target_mode.gd")
const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const ActionConfig = preload("res://src/configs/playing_card/action_animation_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const BadgePalette = preload("res://src/service/cat_cards/activation/badge_palette.gd")

var targets := TargetMode.new()
var _game: RefCounted
var _views: Dictionary
var _hand: Control
var _board: Control
var _area: Control
var _animator: Node
var _economy: Node
var _cats: Control

func setup(game: RefCounted, views: Dictionary, hand: Control, board: Control, area: Control, animator: Node, economy: Node, cats: Control) -> void:
	_game = game
	_views = views
	_hand = hand
	_board = board
	_area = area
	_animator = animator
	_economy = economy
	_cats = cats

# 選取的手牌與場上的牌，手牌在前、各自依點選順序。
func picked_cards() -> Array:
	return _hand.get_selected_cards() + _board.get_selected_cards()

# 離開選牌模式並清除手牌與場上的選取；animated 為假時選取的場上牌立即回到原尺寸，供接著播放的卡牌動作使用。
func clear_all(animated := true) -> void:
	targets.clear()
	_hand.clear_selection()
	_board.clear_selection(animated)
	mode_changed.emit()

# 點按盤面空白處清除手牌與場上的選取，並離開轉換牌的選牌模式。
func tap_background() -> void:
	if targets.kind == &"item":
		targets.clear()
	_hand.clear_selection()
	_board.clear_selection()
	mode_changed.emit()

# 挖牌與交換按鈕可按：選牌模式中或沒有選取時依額度判定；先選再按時只能選場上的牌，
# 挖牌要能一次挖掉全部選取，交換要恰好兩張可以互換的牌。
func operation_ready(action_id: StringName) -> bool:
	var selected: Array = _hand.get_selected_cards()
	var picked: Array = _board.get_selected_cards()
	if targets.is_active() or (selected.is_empty() and picked.is_empty()):
		return _game.can_dig() if action_id == &"remove" else _game.can_swap()
	if not selected.is_empty():
		return false
	if action_id == &"remove":
		return _game.can_dig_cells(_cells(picked))
	return picked.size() == 2 and _game.can_swap_pair(picked[0], picked[1])

# 挖牌與交換：先選好場上的牌再按時，一次挖掉全部選取，或交換選取的兩張；沒有選取時進入選牌模式，
# 選牌模式中按同一顆離開、按另一顆切換。
func operate(action_id: StringName) -> void:
	if not operation_ready(action_id):
		return
	var picked: Array = _board.get_selected_cards()
	if targets.is_active() or picked.is_empty():
		var next_mode: StringName = &"" if targets.kind == action_id else action_id
		clear_all()
		targets.enter(next_mode)
		mode_changed.emit()
		return
	var cells := _cells(picked)
	if action_id == &"remove":
		await dig(cells)
	else:
		await swap(cells[0], cells[1])

# 按下轉換牌的使用：有選取時，「使用」按鈕已依選取判定，轉換牌直接作用在選好的牌上，貓跳台保留選好的牌、接著點選落點；
# 沒有選取時進入選牌模式，再點同一張轉換牌、點盤面空白處或按取消鍵離開。
func use_item(index: int) -> void:
	var picked := picked_cards()
	if not picked.is_empty() and not _game.can_apply_item_to(index, picked):
		return
	targets.use_item(index)
	if picked.is_empty() or targets.moves(_game):
		mode_changed.emit()
		return
	_hand.clear_selection()
	_board.clear_selection(false)
	await _apply(picked)

# 轉換牌模式點擊可以作用的牌即生效，貓跳台點選要移動的牌。一般出牌時點擊手牌或場上的牌切換選取，
# 只選取一張描圖紙時點擊場上的牌描圖；挖牌模式點擊即挖除，交換模式點選的第一張成為場上的選取，
# 再點能與它交換的牌即交換，點第一張取消。
func request(view: Control) -> void:
	var first: RefCounted = _first()
	if targets.kind == &"item":
		if not targets.allows(_game, view.card, first):
			return
		if targets.moves(_game):
			_board.select_card(view)
		else:
			await _apply([view.card])
		return
	if _game.hand.has(view.card):
		_hand.select_card(view)
		return
	var cell: Vector2i = _game.board.find_key(view.card)
	if not targets.is_active():
		var tracer: RefCounted = _tracer()
		if tracer != null and _game.can_trace(tracer, cell):
			await trace(_views[tracer], cell)
		else:
			_board.select_card(view)
		return
	if not targets.allows(_game, view.card, first):
		return
	if targets.kind == &"remove":
		await dig([cell])
	elif first == null or first == view.card:
		_board.select_card(view)
	else:
		await swap(_game.board.find_key(first), cell)

# 炸藥包與選好要移動的牌之後的貓跳台以待放格選取目標。
func picks_cell() -> bool:
	return targets.picks_cell(_game, _first())

# 點選待放格的範圍：貓跳台為場上的牌外圍幾圈，炸藥包為上下左右相鄰的空格。
func cell_rings() -> int:
	return targets.jump_rings(_game) if targets.moves(_game) else 0

# 貓跳台可以落在還沒被壓住的其他幽靈上，這些幽靈呼吸並作為落點。
func cell_covers() -> Array[Vector2i]:
	var covers: Array[Vector2i] = []
	var first: RefCounted = _first()
	if targets.moves(_game) and first != null:
		covers.assign(_game.jump_cells(targets.item_index, first).filter(func(cell: Vector2i): return _game.board.has(cell)))
	return covers

func request_cell(cell: Vector2i) -> void:
	var first: RefCounted = _first()
	if targets.picks_cell(_game, first) and targets.allows(_game, cell, first):
		await _apply([cell] if first == null else [first, cell])

# 挖掉 cells 的牌：選取的牌先回到原尺寸，依序間隔 BATCH_DIG_STAGGER 彈出，去除時兌現的金錢從各自的牌飛向金錢；
# 挖寶貓得到的錢袋同時從牌飛向貓牌，抵達時貓牌跳出錢袋 +1。
func dig(cells: Array) -> void:
	if not _game.can_dig_cells(cells):
		return
	var views: Array = cells.map(func(cell: Vector2i): return _views[_game.board[cell]])
	_board.clear_selection(false)
	_game.dig_cells(cells)
	var actions: Array = _game.last_operation()
	actions.reverse()
	started.emit()
	for index in actions.size():
		for holder in actions[index].get("bags", []):
			_toss_bag(views[index], _cats.get_card(holder), ActionConfig.BATCH_DIG_STAGGER * index)
	await _leave_board(views, actions.map(func(action: Dictionary): return action.paid), ActionConfig.BATCH_DIG_STAGGER)
	finished.emit(false)

func _toss_bag(view: Control, cat: Control, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var source: Vector2 = view.get_global_transform_with_canvas() * (view.size / 2)
	_economy.toss(source, cat.get_global_rect().get_center(), 1,
		func(_index: int, _count: int): cat.begin_feedback(Feedback.BAG_BADGE, BadgePalette.fills({"target": ""})))

# 交換 a 與 b 的牌：選取的牌先回到原尺寸，兩張沿弧線互換。
func swap(a: Vector2i, b: Vector2i) -> void:
	if not _game.can_swap_pair(_game.board[a], _game.board[b]):
		return
	var first: Control = _views[_game.board[a]]
	var second: Control = _views[_game.board[b]]
	_board.clear_selection(false)
	_game.swap(a, b)
	started.emit()
	await _animator.play_swap(first, second)
	finished.emit(false)

# 選牌模式中可以作用的牌維持原樣並在 Hover 顯示提示，其餘手牌與場上的牌變暗；拖曳手牌只在一般出牌時開放。
# 一般出牌時場上的牌都可以點選，選牌模式中只有可以作用的牌可以點選；可以疊放的幽靈可以點選，Hover 顯示疊放提示。
func refresh_views(active: bool) -> void:
	var first: RefCounted = _first()
	for card in _views:
		var view: Control = _views[card]
		var allowed := targets.allows(_game, card, first)
		view.draggable = active and not targets.is_active() and _game.hand.has(card)
		var on_board: bool = _game.board.values().has(card)
		view.dimmed = targets.is_active() and not allowed and not (targets.picks_cell(_game, first) and on_board)
		view.description_text = targets.hint(_game, card, first) if allowed else ""
	var tracer: RefCounted = _tracer()
	for cell in _game.board:
		var view: Control = _views[_game.board[cell]]
		var cover: bool = _board.cover_cell(view) != null
		view.selection_enabled = active and (not targets.is_active() or targets.allows(_game, _game.board[cell], first) or cover)
		if tracer != null and _game.can_trace(tracer, cell):
			view.description_text = UI.TRACE_HINT
		elif cover:
			view.description_text = UI.COVER_HINT
	for card in _views:
		var box := -1
		if card.free_operation() and _game.board.values().has(card):
			box = 1 if _game.free_ready(card) else 0
		_views[card].set_status(_game.ledger.savings.get(card, 0.0), _game.ledger.nuggets.get(card, 0), box)

# 轉換牌與目標一起生效：永久刪除的牌抬起後旋轉縮小，炸藥包去除的牌沿挖牌的拋物線退場，磁鐵牌飛回手牌，
# 貓跳台的牌升起後拍到落點，換花色與點數的牌依序翻面換上新的牌面，蓋上材質或印章的牌彈跳一次；
# 回收桶的收入與金礦的金錢從牌飛向金錢。貓抓板補抽的牌接著發到手上。
func _apply(chosen: Array) -> void:
	var index := targets.item_index
	var definition := Items.definition(_game.items[index])
	var views: Array = chosen.filter(func(target: Variant): return target is RefCounted).map(func(card: RefCounted): return _views[card])
	var blasted: Array = _game.blast_cells(chosen[0]).map(func(cell: Vector2i): return _views[_game.board[cell]]) if definition.target == "cell" else []
	var money: int = _game.money
	if not _game.apply_item(index, chosen):
		return
	targets.clear()
	_board.clear_selection(false)
	started.emit()
	var vanish: Tween = _area.get_view(index).play_vanish()
	_economy.collect_from((views + blasted).front(), _game.money - money)
	if definition.get("deletes", false):
		await _animator.play_delete(views[0], definition.target == "board")
		_views.erase(views[0].card)
		views[0].queue_free()
	elif definition.target == "cell":
		await _leave_board(blasted, blasted.map(func(_view: Control): return 0))
	elif definition.target == "move":
		await _animator.play_move(views[0], _board.card_destination(chosen[1]))
		_board.prepare_return(views[0], chosen[1])
	elif definition.get("face", false):
		await _reshape(views)
	else:
		views[0].refresh_marks()
		await _animator.play_pop(views[0])
	if vanish.is_running():
		await vanish.finished
	finished.emit(not _game.last_draw.is_empty())

# 換花色與點數的牌依點選順序每隔 FLIP_STAGGER 翻面，翻到側面時換上新的牌面，翻回後彈跳一次。
func _reshape(views: Array) -> void:
	var motions: Array = []
	for index in views.size():
		motions.append(_flip.bind(views[index], ActionConfig.FLIP_STAGGER * index))
	await _animator.play_together(motions)

func _flip(view: Control, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	await _animator.play_flip(view, view.set_card.bind(view.card))

# 離開場上的牌依序間隔 stagger 出發：回到手牌的磁鐵牌飛進手牌槽位，其餘沿挖牌的拋物線退場；paid 為各張去除時兌現的金錢，
# 出發時金幣從牌飛向金錢。全部完成後返回。
func _leave_board(views: Array, paid: Array, stagger := 0.0) -> void:
	var motions: Array = []
	for index in views.size():
		motions.append(_leave.bind(views[index], paid[index], stagger * index))
	await _animator.play_together(motions)

func _leave(view: Control, paid: int, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_economy.collect_from(view, paid)
	if _game.hand.has(view.card):
		await _animator.play_place(view, _hand.card_destination(_game.hand.find(view.card)))
	else:
		await _animator.play_dig(view)

# 交換與貓跳台選好的第一張：場上的選取。
func _first() -> RefCounted:
	var picked: Array = _board.get_selected_cards()
	return picked[0] if (targets.kind == &"swap" or targets.moves(_game)) and not picked.is_empty() else null

func _cells(cards: Array) -> Array:
	return cards.map(func(card: RefCounted): return _game.board.find_key(card))

# 只選取一張描圖紙、場上沒有選取時，場上的牌可以點選來描圖。
func _tracer() -> RefCounted:
	var selected: Array = _hand.get_selected_cards()
	if selected.size() != 1 or not _board.get_selected_cards().is_empty():
		return null
	return selected[0] if selected[0].material_rule("traces", false) else null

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
