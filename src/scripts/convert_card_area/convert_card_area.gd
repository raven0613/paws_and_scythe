@tool
extends Control

signal use_requested(index: int)
signal sell_requested(index: int)
# 選牌模式中再點一次按下使用的轉換牌。
signal target_cancelled

const Config = preload("res://src/configs/convert_card_area/convert_card_area_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Layout = preload("res://src/service/convert_card_area/item_layout.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const ActionMenu = preload("res://src/scripts/ui/action_menu.gd")
const ItemScenes = preload("res://src/scripts/items/item_scenes.gd")

@export_range(Config.MIN_PREVIEW_COUNT, Config.MAX_PREVIEW_COUNT, 1)
var preview_count: int = Config.DEFAULT_PREVIEW_COUNT:
	set(value):
		preview_count = clampi(value, Config.MIN_PREVIEW_COUNT, Config.MAX_PREVIEW_COUNT)
		if is_node_ready() and Engine.is_editor_hint():
			_show_preview()

# 依道具位置回傳「使用」按鈕的狀態：disabled，以及停用時取代按鈕文字的 text 與警示色 warning。
var use_entry: Callable
var _views: Array = []
var _active := -1
var _menu: CanvasLayer
@onready var _items: Control = $items

func _ready() -> void:
	if Engine.is_editor_hint():
		_show_preview()
		return
	_menu = ActionMenu.new()
	_menu.chosen.connect(_on_chosen)
	add_child(_menu)

# 同一個道具沿用原本的節點並滑到新位置，新取得的道具直接放在自己的位置，離開的道具移除節點。
func show_items(items: Array, bonuses: Dictionary) -> void:
	_menu.close()
	_sync_views(items, bonuses)

func get_view(index: int) -> Control:
	return _views[index]

# 選牌模式中標示按下使用的轉換牌，-1 為沒有。
func set_active(index: int) -> void:
	_active = index
	for slot in _views.size():
		if _views[slot].has_method("set_active"):
			_views[slot].set_active(slot == index)

func set_interaction_enabled(enabled: bool) -> void:
	for view in _views:
		view.interaction_enabled = enabled
	if not enabled:
		_menu.close()

func _sync_views(items: Array, bonuses: Dictionary) -> void:
	var previous := _views
	var positions := Layout.get_positions(items.size(), _items.size.x)
	_views = []
	for index in items.size():
		var kept: Array = previous.filter(func(view: Control): return is_same(view.item, items[index]))
		var view: Control = _create_view(items[index]) if kept.is_empty() else kept[0]
		view.configure(items[index], bonuses)
		if kept.is_empty():
			view.position.x = positions[index]
		else:
			view.slide_to(positions[index])
		_items.move_child(view, index)
		_views.append(view)
	for view in previous:
		if not _views.has(view):
			view.queue_free()

func _create_view(item: Dictionary) -> Control:
	var view := ItemScenes.instantiate(item)
	view.clicked.connect(_toggle_menu)
	_items.add_child(view)
	return view

# 點擊道具在所屬槽位上方彈出使用與賣出按鈕，再點同一個收起；點擊選牌模式中的轉換牌則取消選牌。
func _toggle_menu(view: Control) -> void:
	var index := _views.find(view)
	if index == _active:
		_menu.close()
		target_cancelled.emit()
		return
	var use: Dictionary = use_entry.call(index)
	var entries := [
		{"action": &"use", "text": use.get("text", Config.USE_TEXT), "disabled": use.disabled, "warning": use.get("warning", false)},
		{"action": &"sell", "text": Config.SELL_TEXT % ItemMarket.sell_price(view.item)},
	]
	var slot_x := Layout.get_positions(_views.size(), _items.size.x)[index]
	var top := _items.global_position + Vector2(slot_x + Config.SLOT_SIZE.x / 2, Config.MENU_OVERLAP - ActionMenu.height(entries.size()))
	_menu.toggle(view, entries, top)

func _on_chosen(action: StringName, view: Control) -> void:
	var index := _views.find(view)
	match action:
		&"use": use_requested.emit(index)
		&"sell": sell_requested.emit(index)

func _show_preview() -> void:
	_sync_views(Items.all().slice(0, preview_count), Rules.HAND_BONUSES)
