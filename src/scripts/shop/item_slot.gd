extends "res://src/scripts/shop/shop_slot.gd"

signal buy_pressed
signal use_pressed

const TreatScene = preload("res://src/scenes/treats/treat.tscn")
const ActionMenu = preload("res://src/scripts/ui/action_menu.gd")

var _treat: Control
var _price := Label.new()
var _menu: CanvasLayer
var _affordable := false
var _full := false

func show_offer() -> void:
	_sold.hide()
	_set_good_visible(true)

# 價格常駐於商品下方，錢不夠時以警示色顯示；點擊商品彈出購買按鈕。
func update(item: Dictionary, bonuses: Dictionary, price: int, affordable: bool, full: bool) -> void:
	_treat.configure(item, bonuses)
	_affordable = affordable
	_full = full
	_price.text = Config.PRICE_TEXT % price
	_price.add_theme_color_override("font_color", Palette.MONEY if affordable else Palette.WARNING)

func set_interaction_enabled(enabled: bool) -> void:
	_treat.interaction_enabled = enabled
	if not enabled:
		_menu.close()

func good_rect() -> Rect2:
	return _treat.art_rect()

func good_texture() -> Texture2D:
	return _treat.art_texture()

func play_eat() -> void:
	_price.hide()
	await _treat.play_eat()

func _build() -> void:
	_treat = TreatScene.instantiate()
	_treat.position = CARD_POSITION
	_treat.clicked.connect(_toggle_menu)
	_goods.add_child(_treat)
	_price.position = CAPTION_POSITION
	_price.size = Vector2(Config.SLOT_SIZE.x, Config.BUTTON_HEIGHT)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.add_theme_font_size_override("font_size", Config.PRICE_SIZE)
	add_child(_price)
	_menu = ActionMenu.new()
	_menu.chosen.connect(_on_chosen)
	add_child(_menu)

func _set_good_visible(visible_state: bool) -> void:
	_treat.visible = visible_state
	_price.visible = visible_state

# 轉換牌區已滿時購買顯示已達上限，購買並使用維持可按；錢不夠時兩顆按鈕停用。
func _toggle_menu(view: Control) -> void:
	_menu.toggle(view, [
		{"action": &"buy", "text": Config.FULL_TEXT if _full else Config.KEEP_TEXT, "disabled": _full or not _affordable, "warning": not _full and not _affordable},
		{"action": &"use", "text": Config.USE_TEXT, "disabled": not _affordable, "warning": not _affordable},
	], global_position + Vector2(Config.SLOT_SIZE.x / 2, CAPTION_POSITION.y + Config.BUTTON_HEIGHT), Config.SLOT_SIZE.x)

func _on_chosen(action: StringName, _view: Control) -> void:
	match action:
		&"buy": buy_pressed.emit()
		&"use": use_pressed.emit()
