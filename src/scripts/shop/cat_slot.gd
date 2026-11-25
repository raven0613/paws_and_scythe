extends "res://src/scripts/shop/shop_slot.gd"

signal buy_pressed

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const CardScene = preload("res://src/scenes/cat_card.tscn")

var _card: Control
var _rarity := Label.new()
var _buy := Button.new()

func show_offer(id: String, state: Dictionary, price: int) -> void:
	_card.configure(id, state)
	_rarity.text = Catalog.CARDS[id].rarity
	_rarity.add_theme_color_override("font_color", Config.RARITY_COLORS[Catalog.CARDS[id].rarity])
	_buy.text = Config.BUY_TEXT % price
	_sold.hide()
	_set_good_visible(true)

# 錢不夠時按鈕停用並以警示色顯示價格；貓牌已滿時顯示已達上限。
func set_purchase(price: int, affordable: bool, full: bool) -> void:
	_buy.text = Config.FULL_TEXT if full else Config.BUY_TEXT % price
	_buy.disabled = full or not affordable
	_buy.add_theme_color_override("font_disabled_color", Palette.BUTTON_DISABLED_TEXT if full else Palette.WARNING)

func good_rect() -> Rect2:
	return _card.get_global_rect()

func good_texture() -> Texture2D:
	return _card.get_node("carry/visual/artwork").texture

func _build() -> void:
	_card = CardScene.instantiate()
	_card.position = CARD_POSITION
	_goods.add_child(_card)
	_rarity.size = Vector2(Config.SLOT_SIZE.x, Config.RARITY_HEIGHT)
	_rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rarity.add_theme_font_size_override("font_size", Config.RARITY_SIZE)
	_goods.add_child(_rarity)
	_buy.position = CAPTION_POSITION
	_buy.size = Vector2(Config.SLOT_SIZE.x, Config.BUTTON_HEIGHT)
	BoxStyle.apply_button(_buy, Config.BUTTON_SIZE)
	_buy.pressed.connect(func(): buy_pressed.emit())
	add_child(_buy)

func _set_good_visible(visible_state: bool) -> void:
	for node in [_card, _rarity, _buy]:
		node.visible = visible_state
