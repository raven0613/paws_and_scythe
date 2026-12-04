extends Control

const UI = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const Run = preload("res://src/service/gameplay/run_state.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const ComboEntries = preload("res://src/scripts/gameplay/combo_entries.gd")
const ComboConfig = preload("res://src/configs/combo/combo_config.gd")
const CardScene = preload("res://src/scenes/playing_card.tscn")
const Dealer = preload("res://src/scripts/hand_area/hand_dealer.gd")
const TestPicker = preload("res://src/scenes/test_entry/test_picker.tscn")
const LevelInfo = preload("res://src/scenes/level_info/level_info.tscn")
const Presenter = preload("res://src/scripts/gameplay/settlement_presenter.gd")
const GroupPresenter = preload("res://src/scripts/gameplay/group_feedback_presenter.gd")
const AftermathPresenter = preload("res://src/scripts/gameplay/aftermath_presenter.gd")
const CardAnimator = preload("res://src/scripts/playing_card/card_action_animator.gd")
const Economy = preload("res://src/scripts/gameplay/economy_presenter.gd")
const Items = preload("res://src/scripts/gameplay/item_presenter.gd")
const CoinFlight = preload("res://src/scripts/money/coin_flight.gd")
const TestEntry = preload("res://src/configs/test_entry/test_entry_config.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")
const CardDrag = preload("res://src/scripts/hand_area/card_drag.gd")
const CardActions = preload("res://src/scripts/gameplay/card_actions.gd")
const PlayActions = preload("res://src/scripts/gameplay/play_actions.gd")
const Openings = preload("res://src/scripts/gameplay/opening_presenter.gd")

var game = Run.new()
var _views: Dictionary = {}
var _reserve := Node2D.new()
var _presenter := Presenter.new()
var _dealer := Dealer.new()
var _card_animator := CardAnimator.new()
var _group_presenter := GroupPresenter.new()
var _aftermath := AftermathPresenter.new()
var _economy := Economy.new()
var _items := Items.new()
var _coins := CoinFlight.new()
var _drag := CardDrag.new()
var _actions := CardActions.new()
var _plays := PlayActions.new()
var _openings := Openings.new()
var _busy := false
# 每關開始的發牌完成後播放貓牌的開局發動。
var _opening := false
# 放牌飛向格子期間可以選取下一張手牌。
var _hand_open := false
var _preview: Dictionary = {}
var _picker: Control
var _level_info: Control
var _settlement_snapshot: Dictionary = {}

func _ready() -> void:
	$record_export.setup(game)
	_reserve.name = "card_reserve"
	_reserve.visible = false
	add_child(_reserve)
	add_child(_dealer)
	add_child(_card_animator)
	_card_animator.setup(self)
	add_child(_actions)
	_actions.setup(game, _views, $hand_area, $board, $convert_card_area, _card_animator, _economy, $cat_card_area)
	_actions.started.connect(_begin_card_action)
	_actions.finished.connect(_on_card_action_finished)
	_actions.mode_changed.connect(_on_selection_changed)
	add_child(_plays)
	_plays.setup(game, _views, $hand_area, $board, _card_animator, _economy, _actions)
	_plays.started.connect(_begin_card_action)
	_plays.finished.connect(_finish_card_action)
	add_child(_group_presenter)
	_group_presenter.setup($combo, _card_animator.moving)
	_group_presenter.started.connect(_begin_group_feedback)
	_group_presenter.completed.connect(_finish_group_feedback)
	_card_animator.taking.connect(_group_presenter.release)
	_dealer.completed.connect(_finish_deal)
	_dealer.card_emitted.connect(_on_card_dealt)
	_dealer.card_landed.connect(_openings.landed)
	add_child(_presenter)
	_presenter.setup($settlement_score, $combo, $level_board, $cat_card_area, $board, self)
	_presenter.completed.connect(_complete_settlement)
	$hand_area.clear_preview()
	$hand_area.selection_changed.connect(_on_selection_changed)
	$board.selection_changed.connect(_on_selection_changed)
	$board.placement_requested.connect(_place_selected_card)
	$board.background_tapped.connect(_on_background_tapped)
	add_child(_drag)
	_drag.setup($board)
	_drag.released.connect(_plays.drop)
	$action_buttons.action_requested.connect(_on_action_requested)
	$combo.group_hovered.connect(_on_group_hovered)
	$cat_card_area.item_rect_changed.connect(_fit_combo)
	_fit_combo.call_deferred()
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
	$cat_card_area.sell_requested.connect(func(_id: String): _actions.clear_all())
	$convert_card_area.sell_requested.connect(func(_index: int): _actions.clear_all())
	add_child(_coins)
	add_child(_economy)
	_economy.setup(game, $level_reward, $shop, $cat_card_area, $convert_card_area, $resources_display, _coins, $level_board)
	_economy.holdings_changed.connect(_refresh)
	_economy.busy_changed.connect(_on_economy_busy)
	_economy.next_level_requested.connect(_next_level)
	add_child(_aftermath)
	_aftermath.setup(game, _views, _card_animator, _economy, $board, $cat_card_area, $convert_card_area)
	add_child(_openings)
	_openings.setup(game, _views, $cat_card_area, _card_animator)
	_aftermath.loadout_changed.connect(_refresh)
	add_child(_items)
	_items.setup(game, _economy, $shop, $convert_card_area)
	_items.picked = _actions.picked_cards
	_items.items_changed.connect(_on_items_changed)
	_items.target_requested.connect(_actions.use_item)
	_items.instant_use_started.connect(_actions.clear_all)
	$convert_card_area.target_cancelled.connect(_cancel_item_target)
	_items.hands_upgraded.connect(func(): _refresh(not _economy.shop_open))
	_picker = TestPicker.instantiate()
	add_child(_picker)
	_picker.confirmed.connect(_start_test_run)
	_picker.cancelled.connect(_close_overlay)
	_level_info = LevelInfo.instantiate()
	add_child(_level_info)
	_level_info.closed.connect(_close_overlay)
	$level_board.pressed.connect(_open_level_info)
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

# 操作階段與商店期間點關卡面板開啟等級資訊，開啟期間暫停其他操作。
func _open_level_info() -> void:
	_busy = true
	_update_input()
	_level_info.open(game)

# 測試入口取消或等級資訊收起後恢復操作。
func _close_overlay() -> void:
	_busy = false
	_update_input()

func _on_economy_busy(busy: bool) -> void:
	_busy = busy
	_update_input()

func _on_cat_order_changed(ids: Array) -> void:
	if not _busy and game.reorder_cats(ids):
		_refresh()

func _start_test_run(selected_cats: Array, selected_items: Array) -> void:
	_start_run(selected_cats, selected_items, "test")

func _start_run(selected_cats: Array = [], selected_items: Array = [], mode: String = "human") -> void:
	_busy = true
	_actions.clear_all()
	if DisplayServer.get_name() == "headless":
		mode = "test"
	_group_presenter.finish()
	game.start(-1, selected_cats, mode, selected_items)
	_economy.reset()
	_card_animator.clear_paths()
	$level_board.reset_score(game.score)
	$gameplay_hud.hide_outcome()
	$combo.clear_results()
	_opening = true
	_refresh_and_deal()
	$board.reset_view()

# 先清除選取再換關，新關卡的預放牌與手牌在刷新時建立畫面。
func _next_level() -> void:
	_actions.clear_all()
	if game.advance():
		_card_animator.clear_paths()
		_busy = true
		$level_board.reset_score(game.score)
		$gameplay_hud.hide_outcome()
		$combo.clear_results()
		_opening = true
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
	$cat_card_area.show_loadout(game.cats.ids, game.cat_display(_preview), game.cats.copied)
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
		_group_presenter.sync(entries)
	_update_input()

# 點選可以疊放的幽靈時疊放到它所在的格子；放牌飛向格子期間只開放選取手牌。
func _on_card_requested(view: Control) -> void:
	if game.status != Run.Status.PLAYING:
		return
	if not _busy:
		var cover: Variant = $board.cover_cell(view)
		if cover != null:
			await _place_selected_card(cover)
		else:
			await _actions.request(view)
	elif _hand_open and game.hand.has(view.card):
		$hand_area.select_card(view)

func _cancel_item_target() -> void:
	if _actions.targets.kind == &"item" and not _busy:
		_actions.clear_all()

func _on_background_tapped() -> void:
	if not _busy:
		_actions.tap_background()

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

func _begin_card_action(hand_open := false) -> void:
	_busy = true
	_hand_open = hand_open
	$board.set_motion_paused(true)
	_update_input()

func _finish_card_action() -> void:
	$board.set_motion_paused(false)
	_busy = false
	_hand_open = false
	_refresh(true)
	$board.reset_view()

func _on_selection_changed() -> void:
	if not _preview.is_empty():
		_update_input()
		_refresh_marks()

# 待放格在一般出牌時放下選取的手牌，在炸藥包等作用於空格的轉換牌模式中作為目標。
func _place_selected_card(cell: Vector2i) -> void:
	if _busy:
		return
	if _actions.picks_cell():
		await _actions.request_cell(cell)
		return
	var selected: Array = $hand_area.get_selected_cards()
	if selected.size() == 1 and $board.get_selected_cards().is_empty() and not _actions.targets.is_active():
		await _plays.place(selected[0], cell)

# 拖起手牌：清除選取與場上操作模式，由拖曳控制器接手。可以出牌且放得下，或描圖紙有牌可以描圖時拖起；
# 還有出牌額度但場上放不下時提示場上張數。
func _start_drag(card: Control, pointer: Vector2) -> void:
	var placeable: bool = game.can_play() and game.has_spot(card.card)
	if not placeable and game.trace_cells(card.card).is_empty():
		if game.can_play():
			$resources_display.alert_board_full()
		return
	_actions.clear_all()
	$hand_area.hold(card)
	# 先收起手牌 Hover，讓卡牌回到原本的圖層與姿態，再交給拖曳控制器拉到飛行圖層。
	$hand_area.set_selection_enabled(false)
	_drag.begin(card, pointer)
	_update_input()

# 結算與撤銷清除所有選取再執行，棄牌作用於選取的手牌，挖牌與交換見 card_actions.gd 的 operate。牌型回饋期間照常操作；結算時先讓回饋直接到位。
func _on_action_requested(action_id: StringName) -> void:
	if _busy or game.status != Run.Status.PLAYING:
		return
	match action_id:
		&"done":
			if game.can_settle():
				_busy = true
				_group_presenter.finish()
				_actions.clear_all()
				_update_input()
				_settlement_snapshot = _preview
				_presenter.play(_settlement_snapshot, game.score)
		&"discard":
			var selected: Array = $hand_area.get_selected_cards()
			if $board.get_selected_cards().is_empty() and game.discard(selected):
				var outgoing: Array[Control] = []
				for card in selected:
					outgoing.append(_views[card])
				_begin_card_action()
				$hand_area.close_gaps(game.hand)
				await _card_animator.play_discard(outgoing)
				$board.set_motion_paused(false)
				_actions.clear_all()
				_refresh_and_deal()
				$board.reset_view()
		&"undo":
			if not game.history.is_empty():
				_actions.clear_all(false)
				await _plays.undo()
		&"remove", &"swap":
			await _actions.operate(action_id)

func _complete_settlement() -> void:
	game.settle(_settlement_snapshot)
	_card_animator.clear_paths()
	_settlement_snapshot = {}
	await _aftermath.play()
	_refresh_and_deal()

# 每關開始的發牌同時播放貓牌的開局發動，見 opening_presenter.gd。
func _refresh_and_deal() -> void:
	_busy = true
	_refresh()
	$resources_display.set_deck_count(game.deck.draw_pile.size())
	if _opening:
		_opening = false
		_openings.begin(game.last_draw.map(func(entry: Dictionary): return entry.card))
	if game.last_draw.is_empty():
		_finish_deal()
	else:
		$resources_display.set_deck_count(game.last_draw[0].remaining + 1)
		_dealer.play(game.last_draw, _views, $resources_display.deal_origin())

func _on_card_dealt(view: Control, remaining: int) -> void:
	$resources_display.set_deck_count(remaining)
	_openings.departed(view)

# 發牌完成後恢復操作；過關進入過關獎勵，敗北與整場通關顯示結果。
func _finish_deal() -> void:
	_busy = false
	$resources_display.set_deck_count(game.deck.draw_pile.size())
	_update_input()
	if game.status == Run.Status.LEVEL_CLEARED:
		_economy.present_reward()
	else:
		$gameplay_hud.show_outcome(game)

# 拖曳手牌期間只顯示待放格與描圖紙的目標牌，其餘操作與鏡頭輸入暫停；放牌飛向格子期間可以選取下一張手牌。
# 牌型回饋期間照常操作，combo 平時波動與卡牌 Hover 放大在回饋完成後恢復。
func _update_input() -> void:
	var dragging: bool = _drag.card != null
	var active: bool = not _busy and not dragging and game.status == Run.Status.PLAYING
	var calm: bool = active and not _group_presenter.active
	$combo.set_idle_enabled(calm)
	$board.set_hover_enabled(calm)
	var trading: bool = active or (_economy.shop_open and not _busy)
	$cat_card_area.set_interaction_enabled(trading)
	$convert_card_area.set_interaction_enabled(trading)
	$shop.set_interaction_enabled(trading)
	$test_entry.disabled = not active
	$level_board.set_pressable(trading)
	var targets: RefCounted = _actions.targets
	if not targets.is_valid(game):
		targets.clear()
	$convert_card_area.set_active(targets.item_index)
	var selected: Array = $hand_area.get_selected_cards()
	var picked: Array = $board.get_selected_cards()
	$board.set_camera_input_enabled(active)
	$camera_controls.set_controls_enabled(active)
	$hand_area.set_selection_enabled((active or _hand_open) and targets.hand_selectable(game))
	# 恰好選取一張手牌、場上沒有選取時顯示待放格；炸藥包與貓跳台在選牌模式中以待放格選取目標。
	var placing: bool = active and not targets.is_active() and selected.size() == 1 and picked.is_empty() \
		and game.can_play() and game.has_spot(selected[0])
	var picking: bool = active and _actions.picks_cell()
	var held: RefCounted = _drag.card.card if dragging else (selected[0] if placing else null)
	# 描圖紙落在幽靈上時描圖，這些幽靈不作為疊放的目標。
	var traces: Array[Vector2i] = []
	var covers: Array[Vector2i] = []
	var rings := 0
	if held != null:
		traces = game.trace_cells(held)
		covers.assign(game.board.keys().filter(func(cell: Vector2i): return game.can_place(held, cell) and not traces.has(cell)))
		rings = game.placement_rings(held)
	elif picking:
		covers = _actions.cell_covers()
		rings = _actions.cell_rings()
	$board.set_rings(rings)
	$board.set_coverable(covers)
	$board.set_traceable(traces)
	$board.set_input_enabled(dragging or placing or picking, game.status == Run.Status.PLAYING)
	_actions.refresh_views(active)
	var actions := $action_buttons
	actions.get_node("done").remaining_count = game.turns_left
	actions.get_node("remove").remaining_count = game.digs_left()
	actions.get_node("swap").remaining_count = game.swaps_left()
	actions.get_node("discard").remaining_count = game.discards_left
	actions.get_node("done").disabled = not active or not game.can_settle()
	actions.get_node("remove").disabled = not active or not _actions.operation_ready(&"remove")
	actions.get_node("swap").disabled = not active or not _actions.operation_ready(&"swap")
	actions.get_node("discard").disabled = not active or not picked.is_empty() or not game.can_discard(selected)
	actions.get_node("undo").disabled = not active or game.history.is_empty()
	for action in [&"swap", &"remove"]:
		actions.get_node(NodePath(action)).modulate = UI.ACTIVE_MODE_COLOR if targets.kind == action else Color.WHITE

# Combo 清單排到貓牌區背景頂端保留 CAT_AREA_GAP 為止；畫面高度改變時貓牌區跟著底部移動，可用高度隨之更新。
func _fit_combo() -> void:
	$combo.height_limit = $cat_card_area.background_top() - $combo.global_position.y - ComboConfig.CAT_AREA_GAP

func _on_group_hovered(cells: Array) -> void:
	if not _busy and not _group_presenter.active and _drag.card == null:
		$board.focus_group(cells)

func _refresh_marks() -> void:
	$board.focus_group([])
	var marks := {}
	for group in _preview.get("groups", []):
		if UI.GROUP_COLORS.has(group.kind):
			for cell in group.cells:
				if not marks.has(cell):
					marks[cell] = []
				marks[cell].append(UI.GROUP_COLORS[group.kind])
	# 飛行中的牌由動作接手標示，落定後再刷新。
	for cell in game.board:
		var view: Control = _views[game.board[cell]]
		if not _card_animator.moving(view):
			view.set_marks(marks.get(cell, []))

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _busy:
		_actions.clear_all()
		get_viewport().set_input_as_handled()

func _begin_group_feedback() -> void:
	$board.reset_focus()
	_update_input()

func _finish_group_feedback() -> void:
	_update_input()
	_on_group_hovered($combo.hovered_cells())
