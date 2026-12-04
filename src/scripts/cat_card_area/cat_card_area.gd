@tool
extends Control

signal order_changed(ids: Array)
signal sell_requested(id: String)

const Config = preload("res://src/configs/cat_card_area/cat_card_area_config.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const Trade = preload("res://src/configs/cat_cards/cat_trade_config.gd")
const Layout = preload("res://src/service/cat_card_area/cat_card_layout.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const ActionMenu = preload("res://src/scripts/ui/action_menu.gd")
const DragConfig = preload("res://src/configs/cat_card_area/cat_drag_config.gd")
const CatDrag = preload("res://src/scripts/cat_card_area/cat_card_drag.gd")

@export_range(Config.MIN_CARD_COUNT, Config.MAX_CARD_COUNT, 1)
var card_count: int = Config.DEFAULT_CARD_COUNT:
	set(value):
		card_count = clampi(value, Config.MIN_CARD_COUNT, Config.MAX_CARD_COUNT)
		if is_node_ready():
			_update_layout()

var _ids: Array = []
var _menu: CanvasLayer
var _drag: Node
@onready var _cards: Control = $cards

func _ready() -> void:
	if not Engine.is_editor_hint():
		for card in _cards.get_children():
			card.drag_requested.connect(_begin_drag)
			card.clicked.connect(_toggle_sell)
		card_count = 0
		_menu = ActionMenu.new()
		_menu.chosen.connect(func(_action: StringName, card: Control): sell_requested.emit(card.cat_id))
		add_child(_menu)
		_drag = CatDrag.new()
		_drag.order_previewed.connect(_make_way)
		_drag.released.connect(_drop)
		add_child(_drag)
	_update_layout()

# 背景頂端在畫布上的 y 座標，Combo 清單排到這裡為止。
func background_top() -> float:
	return ($cat_card_bg.get_global_transform() * $cat_card_bg.get_rect()).position.y

# 持有清單、排序或張數改變時重新設定卡面，Hover 立即反映新排別的效益標示；copied 為 Copy Cat 上一關變成的貓牌。
func show_loadout(ids: Array, state: Dictionary, copied: String) -> void:
	_menu.close()
	_follow_ids(ids)
	_ids = ids.duplicate()
	card_count = ids.size()
	var forms: Dictionary = state.get("forms", {})
	var potency := Modifiers.potency(ids, forms)
	var upcoming := Forms.upcoming(ids, forms, copied)
	for index in ids.size():
		var id: String = ids[index]
		_cards.get_child(index).configure(id, state, potency[id], upcoming.get(id, {}))
	HoverInfo.refresh()

func set_interaction_enabled(enabled: bool) -> void:
	for card in _cards.get_children():
		card.interaction_enabled = enabled
	if not enabled:
		_menu.close()

func get_card(id: String) -> Control:
	return _cards.get_child(_ids.find(id))

func reset_feedback() -> void:
	for i in _ids.size():
		_cards.get_child(i).reset_feedback()

func set_playback_speed(speed: float) -> void:
	for card in _cards.get_children():
		card.set_playback_speed(speed)

func play_vanish(id: String) -> void:
	await get_card(id).play_vanish().finished

# 每隻貓牌沿用原本顯示牠的卡片節點，拖曳、吸入與滑動的都是同一張牌；新取得的貓牌接手未使用的節點。
func _follow_ids(ids: Array) -> void:
	var children := _cards.get_children()
	var spare := children.slice(_ids.size())
	var nodes := ids.map(func(id): return children[_ids.find(id)] if _ids.has(id) else spare.pop_front())
	for index in nodes.size():
		_cards.move_child(nodes[index], index)

# 持有清單更新後，每張貓牌由 previous 中的原槽平滑移向新槽，消失的卡片節點恢復原姿態。
func slide_from(previous: Array) -> void:
	for card in _cards.get_children():
		card.reset_feedback()
	var before := _positions(previous.size())
	var from := {}
	for id in _ids:
		from[id] = before[previous.find(id)]
	_slide(from, Trade.SLIDE_DURATION)

# 每張貓牌從 from 記錄的位置滑向目前排序的槽位；settling 為自行吸入槽位的貓牌。
func _slide(from: Dictionary, duration: float, settling: Control = null) -> void:
	var slots := _positions(card_count)
	for index in _ids.size():
		var card: Control = _cards.get_child(index)
		card.position = from[_ids[index]]
		if card != settling:
			card.move_to(slots[index], duration)

func _positions(count: int) -> Array:
	var positions: Array = Array(Layout.get_positions(count, Feedback.CARD_SIZE))
	if not Engine.is_editor_hint():
		positions.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return positions

func _update_layout() -> void:
	var positions := _positions(card_count)
	for index in _cards.get_child_count():
		var card := _cards.get_child(index) as Control
		card.visible = index < card_count
		if card.visible:
			card.place(positions[index])

# 拿起貓牌時收起賣出按鈕，由拖曳控制器接手。
func _begin_drag(card: Control, pointer: Vector2) -> void:
	_menu.close()
	_drag.begin(card, pointer, _ids.duplicate(), _positions(card_count))

# 插入位置改變時，其餘貓牌滑到預覽排序中的槽位讓位。
func _make_way(order: Array) -> void:
	var slots := _positions(card_count)
	for index in order.size():
		var card := get_card(order[index])
		if card != _drag.card:
			card.move_to(slots[index], DragConfig.MAKE_WAY_DURATION)

# 放開後提交排序：被拖曳的貓牌吸進自己的槽位，其餘貓牌從目前位置滑向各自的槽位。
func _drop(card: Control, order: Array, lift: float, tilt: float) -> void:
	var from := {}
	for id in _ids:
		from[id] = get_card(id).position
	if order != _ids:
		order_changed.emit(order)
	_slide(from, DragConfig.MAKE_WAY_DURATION, card)
	_drag.settle(card, _positions(card_count)[_ids.find(card.cat_id)], lift, tilt)

# 點擊貓牌在卡片下緣彈出賣出按鈕，再點同一張收起。
func _toggle_sell(id: String) -> void:
	var card := get_card(id)
	var top := card.global_position + Vector2(Feedback.CARD_SIZE.x / 2, Feedback.CARD_SIZE.y - Trade.BUTTON_OVERLAP)
	_menu.toggle(card, [{"action": &"sell", "text": Trade.SELL_TEXT % Market.sell_price(id)}], top)
