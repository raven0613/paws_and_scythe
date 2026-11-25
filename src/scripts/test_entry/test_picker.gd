extends Control

signal confirmed(cats: Array, items: Array)
signal cancelled

const Config = preload("res://src/configs/test_entry/test_picker_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Cats = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Selection = preload("res://src/service/test_entry/item_selection.gd")
const CatChoice = preload("res://src/scenes/test_entry/cat_choice.tscn")
const ItemChoice = preload("res://src/scenes/test_entry/item_choice.tscn")

var _cats: Array = []
var _items: Array = []
var _cat_choices: Array = []
var _item_choices: Array = []
@onready var _content: VBoxContainer = $center/panel/margin/content
@onready var _start: Button = $center/panel/margin/content/footer/start
@onready var _cancel: Button = $center/panel/margin/content/footer/cancel

func _ready() -> void:
	$center/panel.custom_minimum_size = Config.PANEL_SIZE
	_content.get_node("title").text = Config.TITLE
	_content.get_node("title").add_theme_font_size_override("font_size", Config.TITLE_FONT_SIZE)
	_content.get_node("description").text = Config.DESCRIPTION
	for title in ["items_title", "cats_title"]:
		_content.get_node(title).add_theme_font_size_override("font_size", Config.SECTION_FONT_SIZE)
	_build_items(_content.get_node("items"))
	_build_cats(_content.get_node("scroll/cats"))
	_start.text = Config.START_TEXT
	_start.pressed.connect(_confirm)
	_cancel.text = Config.CANCEL_TEXT
	_cancel.pressed.connect(_close)

# 帶入目前持有的貓牌與道具。
func open(cats: Array, items: Array) -> void:
	_cats = cats.duplicate()
	_items = items.duplicate(true)
	_refresh()
	show()
	_start.grab_focus()

func _build_items(grid: GridContainer) -> void:
	grid.columns = Config.ITEM_COLUMNS
	for item in Items.all():
		var choice := ItemChoice.instantiate()
		grid.add_child(choice)
		choice.configure(item)
		choice.pressed.connect(_toggle_item.bind(item))
		_item_choices.append(choice)

func _build_cats(grid: GridContainer) -> void:
	grid.columns = Config.CAT_COLUMNS
	for id in Cats.CARDS:
		var choice := CatChoice.instantiate()
		grid.add_child(choice)
		choice.configure(id)
		choice.selected.connect(_toggle_cat)
		_cat_choices.append(choice)

func _toggle_item(item: Dictionary) -> void:
	_items = Selection.toggle(_items, item, Rules.ITEM_LIMIT)
	_refresh()

func _toggle_cat(id: String, selected: bool) -> void:
	if selected:
		_cats.append(id)
	else:
		_cats.erase(id)
	_refresh()

func _refresh() -> void:
	for choice in _item_choices:
		choice.set_selection(Selection.count(_items, choice.item), Selection.can_toggle(_items, choice.item, Rules.ITEM_LIMIT))
	for choice in _cat_choices:
		choice.set_selection(_cats.has(choice.cat_id), _cats.size() >= Cats.MAX_EQUIPPED)
	_content.get_node("items_title").text = Config.ITEMS_TITLE.format({"count": _items.size(), "limit": Rules.ITEM_LIMIT})
	_content.get_node("cats_title").text = Config.CATS_TITLE.format({"count": _cats.size(), "limit": Cats.MAX_EQUIPPED})

func _confirm() -> void:
	hide()
	confirmed.emit(_cats.duplicate(), _items.duplicate(true))

func _close() -> void:
	hide()
	cancelled.emit()
