extends Control

const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const ComboEntries = preload("res://src/scripts/gameplay/combo_entries.gd")
const CardScene = preload("res://src/scenes/playing_card.tscn")
const Dealer = preload("res://src/scripts/hand_area/hand_dealer.gd")
const TestPicker = preload("res://src/scenes/test_entry/test_picker.tscn")
const Presenter = preload("res://src/scripts/gameplay/settlement_presenter.gd")
const GroupPresenter = preload("res://src/scripts/gameplay/group_feedback_presenter.gd")
const CardAnimator = preload("res://src/scripts/playing_card/card_action_animator.gd")
const ActionConfig = preload("res://src/configs/playing_card/action_animation_config.gd")
const Economy = preload("res://src/scripts/gameplay/economy_presenter.gd")
const Items = preload("res://src/scripts/gameplay/item_presenter.gd")
const CoinFlight = preload("res://src/scripts/money/coin_flight.gd")
const TestEntry = preload("res://src/configs/test_entry/test_entry_config.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")
const CardDrag = preload("res://src/scripts/hand_area/card_drag.gd")
const CardActions = preload("res://src/scripts/gameplay/card_actions.gd")

var game = Run.new()
var _views: Dictionary = {}
var _reserve := Node2D.new()
var _presenter := Presenter.new()
var _dealer := Dealer.new()
var _card_animator := CardAnimator.new()
var _group_presenter := GroupPresenter.new()
var _economy := Economy.new()
var _items := Items.new()
var _coins := CoinFlight.new()
var _drag := CardDrag.new()
var _actions := CardActions.new()
var _feedback_active := false
var _busy := false
var _preview: Dictionary = {}
var _picker: Control
var _settlement_snapshot: Dictionary = {}

func _ready() -> void:
	$record_export.setup(game)
	_reserve.name = "card_reserve"
	_reserve.visible = false
	add_child(_reserve)
	add_child(_dealer)
	add_child(_card_animator)
	add_child(_actions)
	_actions.setup(game, _views, $hand_area, $convert_card_area, _card_animator, _economy)
	_actions.started.connect(_begin_card_action)
	_actions.finished.connect(_on_card_action_finished)
	_actions.selection_changed.connect(_refresh)
	add_child(_group_presenter)
	_group_presenter.setup($combo)
	_group_presenter.started.connect(_begin_group_feedback)
	_group_presenter.completed.connect(_finish_group_feedback)
	_dealer.completed.connect(_finish_deal)
	_dealer.card_emitted.connect($resources_display.set_deck_count)
	add_child(_presenter)
	_presenter.setup($settlement_score, $combo, $level_board, $cat_card_area, $board, self)
	_presenter.completed.connect(_complete_settlement)
	$hand_area.clear_preview()
	$hand_area.selection_changed.connect(_on_hand_selection_changed)
	$board.placement_requested.connect(_place_selected_card)
	$board.background_tapped.connect(_cancel_item_target)
	add_child(_drag)
	_drag.setup($board)
	_drag.released.connect(_drop_card)
	$action_buttons.action_requested.connect(_on_action_requested)
	$combo.group_hovered.connect(_on_group_hovered)
	$camera_controls.auto_changed.connect($board.set_auto_follow)
	$camera_controls.zoom_requested.connect($board.zoom_center)
	$camera_controls.reset_requested.connect($board.fit_all_cards)
	var camera_overlays: Array[Control] = [
		$level_board, $action_buttons, $combo, $cat_card_area, $hand_area,
		$convert_card_area, $boss, $camera_controls, $resources_display,
	]
	$board.configure_view($gameplay_frame, camera_overlays)
	$gameplay_hud.restart_requested.connect(_start_run)
	$cat_card_area.order_changed.connect(_on_cat_order_changed)
	add_child(_coins)
	add_child(_economy)
	_economy.setup(game, $level_reward, $shop, $cat_card_area, $convert_card_area, $resources_display, _coins)
	_economy.loadout_changed.connect(_refresh)
	_economy.busy_changed.connect(_on_economy_busy)
	_economy.next_level_requested.connect(_next_level)
	add_child(_items)
	_items.setup(game, _economy, $shop, $convert_card_area)
	_items.items_changed.connect(_on_items_changed)
	_items.target_requested.connect(_enter_item_target)
	$convert_card_area.target_cancelled.connect(_cancel_item_target)
	_items.hands_upgraded.connect(func(): _refresh(not _economy.shop_open))
	_picker = TestPicker.instantiate()
	add_child(_picker)
	_picker.confirmed.connect(_start_test_run)
	_picker.cancelled.connect(_close_picker)
	$test_entry.visible = TestEntry.SHOW_TEST_ENTRY
	$test_entry.text = TestEntry.BUTTON_TEXT
	BoxStyle.apply_button($test_entry, TestEntry.BUTTON_FONT_SIZE)
	$test_entry.pressed.connect(_open_picker)
	_start_run()

# 測試入口：開啟選擇畫面，確認後以所選的道具與貓牌重新開始，取消則回到目前的遊戲。
func _open_picker() -> void:
	_busy = true
	_update_input()
	_picker.open(game.cats.ids, game.items)

func _close_picker() -> void:
	_busy = false
	_update_input()

func _on_economy_busy(busy: bool) -> void:
	_busy = busy
	_update_input()

func _on_cat_order_changed(ids: Array) -> void:
	if not _busy and not _feedback_active and game.reorder_cats(ids):
		_refresh()

func _start_test_run(selected_cats: Array, selected_items: Array) -> void:
	_start_run(selected_cats, selected_items, "test")

func _start_run(selected_cats: Array = [], selected_items: Array = [], mode: String = "human") -> void:
	_busy = true
	_clear_selection()
	if DisplayServer.get_name() == "headless":
		mode = "test"
	game.start(-1, selected_cats, mode, selected_items)
	_economy.reset()
	_card_animator.clear_paths()
	$level_board.reset_score(game.score)
	$gameplay_hud.hide_outcome()
	$combo.clear_results()
	_refresh_and_deal()
	$board.reset_view()

func _next_level() -> void:
	if game.advance():
		_card_animator.clear_paths()
		_busy = true
		$level_board.reset_score(game.score)
		_clear_selection()
		$gameplay_hud.hide_outcome()
		$combo.clear_results()
		_refresh_and_deal()
		$board.reset_view()

func _view(card: Card) -> Control:
	if not _views.has(card):
		var view := CardScene.instantiate()
		_reserve.add_child(view)
		view.set_card(card)
		view.selection_requested.connect(_on_card_requested)
		view.drag_requested.connect(_start_drag)
		_views[card] = view
	return _views[card]

func _refresh(animate_groups := false) -> void:
	$board.reset_focus()
	var active: Array = game.hand + game.board.values() + game.buried.values()
	for card in _views:
		if not active.has(card):
			var view: Control = _views[card]
			if view.get_parent() != _reserve:
				view.reparent(_reserve, false)
			view.selection_enabled = false
	var board_views := {}
	for cell in game.board:
		board_views[cell] = _view(game.board[cell])
	var buried_views := {}
	for cell in game.buried:
		buried_views[cell] = _view(game.buried[cell])
	$board.set_start(game.start_open())
	$board.show_buried(buried_views)
	$board.show_cards(board_views)
	var hand_views: Array = []
	for card in game.hand:
		hand_views.append(_view(card))
	$hand_area.show_cards(hand_views)
	_preview = game.preview()
	var entries := ComboEntries.build(_preview)
	$cat_card_area.show_loadout(game.cats.ids, game.cat_state())
	$convert_card_area.show_items(game.items, game.hand_bonuses)
	$resources_display.set_board_count(game.board_count(), game.board_limit())
	$resources_display.set_deck_total(game.deck.cards.size())
	$level_board.level = game.level
	$level_board.current_score = game.score
	$level_board.target_score = game.target()
	_refresh_marks()
	if animate_groups:
		_group_presenter.play(entries, board_views)
	else:
		$combo.entries = entries
	_update_input()

func _on_card_requested(view: Control) -> void:
	if not _busy and game.status == Run.Status.PLAYING:
		await _actions.request(view, _feedback_active)

# 按下轉換牌的使用後進入選牌模式；再點同一張轉換牌、點盤面空白處或按取消鍵離開。
func _enter_item_target(index: int) -> void:
	_clear_selection()
	_actions.targets.use_item(index)
	_update_input()

func _cancel_item_target() -> void:
	if _actions.targets.kind == &"item" and not _busy:
		_clear_selection()

# 持有的道具改變時位置會移動，離開轉換牌的選牌模式。
func _on_items_changed() -> void:
	if _actions.targets.kind == &"item":
		_actions.targets.clear()
	_refresh()

func _on_card_action_finished(deal: bool) -> void:
	if deal:
		$board.set_motion_paused(false)
		_refresh_and_deal()
	else:
		_finish_card_action()

func _begin_card_action() -> void:
	_busy = true
	$board.set_motion_paused(true)
	_update_input()

func _finish_card_action() -> void:
	$board.set_motion_paused(false)
	_busy = false
	_refresh(true)
	$board.reset_view()

func _on_hand_selection_changed() -> void:
	_actions.targets.clear()
	if not _preview.is_empty():
		_update_input()
		_refresh_marks()

func _clear_selection() -> void:
	_actions.targets.clear()
	$hand_area.clear_selection()

# 待放格在一般出牌時放下選取的手牌，在炸藥包等作用於空格的轉換牌模式中作為目標。
func _place_selected_card(cell: Vector2i) -> void:
	if _busy or _feedback_active:
		return
	if _actions.targets.picks_cell(game):
		await _actions.request_cell(cell)
		return
	var selected: Array = $hand_area.get_selected_cards()
	if selected.size() != 1 or _actions.targets.is_active():
		return
	if game.place(selected[0], cell):
		_begin_card_action()
		$hand_area.close_gaps(game.hand)
		await _card_animator.play_place(_views[selected[0]], $board.card_destination(cell))
		await _play_absorb()
		_clear_selection()
		_finish_card_action()

# 拖起手牌：清除選取與場上操作模式，由拖曳控制器接手；無法出牌時不拖起，場上放不下這張牌時提示場上張數。
func _start_drag(card: Control, pointer: Vector2) -> void:
	if not game.can_play() or not game.has_spot(card.card):
		if game.can_play():
			$resources_display.alert_board_full()
		return
	_clear_selection()
	$hand_area.hold(card)
	# 先收起手牌 Hover，讓卡牌回到原本的圖層與姿態，再交給拖曳控制器拉到飛行圖層。
	$hand_area.set_selection_enabled(false)
	_drag.begin(card, pointer)
	_update_input()

# 放開手牌：落在合法待放格即出牌並由放開時的姿態拍入格子，其餘情況飛回原手牌槽位。
func _drop_card(card: Control, cell: Variant, lift: float, tilt: float) -> void:
	_begin_card_action()
	if cell != null and game.place(card.card, cell):
		$hand_area.close_gaps(game.hand)
		await _card_animator.play_drop(card, $board.card_destination(cell), lift, tilt)
		await _play_absorb()
	else:
		var slot: Transform2D = $hand_area.card_destination(game.hand.find(card.card))
		await _card_animator.play_drop(card, slot, lift, tilt, true)
	$hand_area.hold(null)
	_finish_card_action()

# 黑洞放下後，被吸收的牌同時沿挖牌的拋物線退場，金礦的金幣飛向金錢；撤銷放牌時沿原路回到原格。
func _play_absorb() -> void:
	var absorbed: Array = game.history.back().absorbed
	for entry in absorbed:
		_economy.collect_from(_views[entry.card], entry.paid)
	await _card_animator.play_blast(absorbed.map(func(entry: Dictionary): return _views[entry.card]))


func _on_action_requested(action_id: StringName) -> void:
	if _feedback_active or _busy or game.status != Run.Status.PLAYING:
		return
	match action_id:
		&"done":
			if game.can_settle():
				_busy = true
				_clear_selection()
				_update_input()
				_settlement_snapshot = _preview
				_presenter.play(_settlement_snapshot, game.score)
		&"discard":
			var selected: Array = $hand_area.get_selected_cards()
			if game.discard(selected):
				var outgoing: Array[Control] = []
				for card in selected:
					outgoing.append(_views[card])
				_begin_card_action()
				$hand_area.close_gaps(game.hand)
				await _card_animator.play_discard(outgoing)
				$board.set_motion_paused(false)
				_clear_selection()
				_refresh_and_deal()
				$board.reset_view()
		&"undo":
			await _undo_action()
		&"remove", &"swap":
			if (action_id == &"remove" and not game.can_dig()) or (action_id == &"swap" and not game.can_swap()):
				return
			var next_mode: StringName = &"" if _actions.targets.kind == action_id else action_id
			_clear_selection()
			_actions.targets.enter(next_mode)
			_update_input()
			_refresh_marks()

func _undo_action() -> void:
	if game.history.is_empty():
		return
	var action: Dictionary = game.history.back()
	if not game.undo():
		return
	_clear_selection()
	_begin_card_action()
	match action.kind:
		"place":
			var index: int = game.hand.find(action.card)
			var spacing_duration := minf(ActionConfig.UNDO_HAND_SHIFT_DURATION, ActionConfig.UNDO_PLACE_DURATION)
			$hand_area.make_room(game.hand, spacing_duration)
			var returns: Array = [_card_animator.play_place.bind(_views[action.card], $hand_area.card_destination(index), true)]
			for entry in action.absorbed:
				$board.prepare_return(_views[entry.card], entry.cell)
				returns.append(_card_animator.play_undo_dig.bind(_views[entry.card]))
			await _card_animator.play_together(returns)
		"swap":
			await _card_animator.play_swap(_views[game.board[action.a]], _views[game.board[action.b]], true)
		"dig":
			var card: Control = _views[action.card]
			if action.returned:
				$hand_area.close_gaps(game.hand)
				await _card_animator.play_place(card, $board.card_destination(action.cell), true)
			else:
				$board.prepare_return(card, action.cell)
				await _card_animator.play_undo_dig(card)
		"trace":
			_views[action.card].set_card(action.card)
	_finish_card_action()

func _complete_settlement() -> void:
	game.settle(_settlement_snapshot)
	_card_animator.clear_paths()
	_settlement_snapshot = {}
	await _play_aftermath()
	_refresh_and_deal()

# 結算後的印章效果同時演出：年輪成長的牌彈跳，燒毀的電池永久刪除並讓金礦的金幣飛向金錢，傳送帶移動的牌飛到新的格子。
func _play_aftermath() -> void:
	var aftermath: Dictionary = game.aftermath
	var motions: Array = []
	for card in aftermath.sealed:
		_views[card].refresh_marks()
	for entry in aftermath.growth:
		motions.append(_card_animator.play_pop.bind(_views[entry.card]))
	for card in aftermath.burned:
		_economy.collect_from(_views[card], aftermath.payouts.get(card, 0))
		motions.append(_card_animator.play_delete.bind(_views[card]))
	for move in aftermath.moves:
		motions.append(_card_animator.play_place.bind(_views[move.card], $board.card_destination(move.to)))
	await _card_animator.play_together(motions)
	for card in aftermath.burned:
		_views[card].queue_free()
		_views.erase(card)

func _refresh_and_deal() -> void:
	_busy = true
	_refresh()
	$resources_display.set_deck_count(game.deck.draw_pile.size())
	if game.last_draw.is_empty():
		_finish_deal()
	else:
		$resources_display.set_deck_count(game.last_draw[0].remaining + 1)
		_dealer.play(game.last_draw, _views, $resources_display.deal_origin())

# 發牌完成後恢復操作；過關進入過關獎勵，敗北與整場通關顯示結果。
func _finish_deal() -> void:
	_busy = false
	$resources_display.set_deck_count(game.deck.draw_pile.size())
	_update_input()
	if game.status == Run.Status.LEVEL_CLEARED:
		_economy.present_reward()
	else:
		$gameplay_hud.show_outcome(game)

# 拖曳手牌期間只顯示待放格，其餘操作與鏡頭輸入暫停。
func _update_input() -> void:
	var dragging: bool = _drag.card != null
	var browsing: bool = not _busy and not dragging and game.status == Run.Status.PLAYING
	var active: bool = browsing and not _feedback_active
	$combo.set_idle_enabled(active)
	$board.set_hover_enabled(active)
	var trading: bool = active or (_economy.shop_open and not _busy)
	$cat_card_area.set_interaction_enabled(trading)
	$convert_card_area.set_interaction_enabled(trading)
	$shop.set_interaction_enabled(trading)
	$test_entry.disabled = not active
	var targets: RefCounted = _actions.targets
	if not targets.is_valid(game):
		targets.clear()
	$convert_card_area.set_active(targets.item_index)
	var selected: Array = $hand_area.get_selected_cards()
	$board.set_camera_input_enabled(browsing)
	$camera_controls.set_controls_enabled(browsing)
	$hand_area.set_selection_enabled(browsing and targets.hand_selectable(game))
	var placing: bool = active and not targets.is_active() and selected.size() == 1 and game.can_play() and game.has_spot(selected[0])
	var held: RefCounted = _drag.card.card if dragging else (selected[0] if placing else null)
	var covers: Array[Vector2i] = []
	if held != null:
		covers.assign(game.board.keys().filter(func(cell: Vector2i): return game.can_place(held, cell)))
	$board.set_rings(0 if held == null else game.placement_rings(held))
	$board.set_coverable(covers)
	$board.set_input_enabled(dragging or placing or (active and targets.picks_cell(game)), game.status == Run.Status.PLAYING)
	_actions.refresh_views(active)
	var actions := $action_buttons
	actions.get_node("done").remaining_count = game.turns_left
	actions.get_node("remove").remaining_count = game.digs_left()
	actions.get_node("swap").remaining_count = game.swaps_left()
	actions.get_node("discard").remaining_count = game.discards_left
	actions.get_node("done").disabled = not active or not game.can_settle()
	actions.get_node("remove").disabled = not active or not game.can_dig()
	actions.get_node("swap").disabled = not active or not game.can_swap()
	actions.get_node("discard").disabled = not active or not game.can_discard(selected)
	actions.get_node("undo").disabled = not active or game.history.is_empty()
	for action in [&"swap", &"remove"]:
		actions.get_node(NodePath(action)).modulate = UI.ACTIVE_MODE_COLOR if targets.kind == action else Color.WHITE

func _on_group_hovered(cells: Array) -> void:
	if not _busy and not _feedback_active and _drag.card == null:
		$board.focus_group(cells)

func _refresh_marks() -> void:
	if _feedback_active:
		return
	$board.focus_group([])
	var marks := {}
	for group in _preview.get("groups", []):
		if UI.GROUP_COLORS.has(group.kind):
			for cell in group.cells:
				if not marks.has(cell):
					marks[cell] = []
				marks[cell].append(UI.GROUP_COLORS[group.kind])
	for cell in game.board:
		_views[game.board[cell]].set_marks(marks.get(cell, []), _actions.targets.swap_first == cell)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _busy:
		_clear_selection()
		get_viewport().set_input_as_handled()

func _begin_group_feedback() -> void:
	_feedback_active = true
	$board.reset_focus()
	_update_input()

func _finish_group_feedback() -> void:
	_feedback_active = false
	_update_input()
	_refresh_marks()
	_on_group_hovered($combo.hovered_cells())
