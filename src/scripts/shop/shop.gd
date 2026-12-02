extends Control

signal buy_requested(slot: int)
signal item_buy_requested(slot: int)
signal item_use_requested(slot: int)
signal gacha_requested(family: String)
signal reroll_requested
signal next_requested

const Config = preload("res://src/configs/shop/shop_view_config.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Market = preload("res://src/service/shop/cat_market.gd")
const ItemMarket = preload("res://src/service/shop/item_market.gd")
const Rules = preload("res://src/configs/shop/shop_config.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")
const Slot = preload("res://src/scripts/shop/shop_slot.gd")
const CatSlot = preload("res://src/scripts/shop/cat_slot.gd")
const ItemSlot = preload("res://src/scripts/shop/item_slot.gd")
const ItemScenes = preload("res://src/scripts/items/item_scenes.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Preview = preload("res://src/scripts/level_info/preset_preview.gd")

@onready var _cat_box: Panel = $cat_box
@onready var _item_box: Panel = $item_box
@onready var _gacha_box: Panel = $gacha_box
@onready var _boxes: Array = [_cat_box, _item_box, _gacha_box, $pack_box, $action_box, $preset_box]
@onready var _reroll: Button = $action_box/reroll
@onready var _next: Button = $action_box/next
@onready var _owned: Label = $action_box/owned

func _ready() -> void:
	z_index = Config.LAYER
	$shade.color = Palette.SHADE
	_cat_box.build(Rules.CAT_SLOTS, CatSlot)
	_item_box.build(Rules.ITEM_SLOTS, ItemSlot)
	$pack_box.build(Rules.PACK_SLOTS, Slot)
	BoxStyle.apply_button(_reroll, Config.ACTION_BUTTON_SIZE)
	BoxStyle.apply_button(_next, Config.ACTION_BUTTON_SIZE)
	_next.text = Config.NEXT_TEXT
	_owned.add_theme_font_size_override("font_size", Config.OWNED_SIZE)
	_owned.add_theme_color_override("font_color", Palette.TEXT)
	for index in _cat_box.slots.size():
		_cat_box.slots[index].buy_pressed.connect(func(): buy_requested.emit(index))
	for index in _item_box.slots.size():
		_item_box.slots[index].buy_pressed.connect(func(): item_buy_requested.emit(index))
		_item_box.slots[index].use_pressed.connect(func(): item_use_requested.emit(index))
	for family in Rules.GACHA_FAMILIES:
		var button: Button = _gacha_box.get_node(family)
		BoxStyle.apply_button(button, Config.ACTION_BUTTON_SIZE)
		button.pressed.connect(func(): gacha_requested.emit(family))
	_reroll.pressed.connect(func(): reroll_requested.emit())
	_next.pressed.connect(func(): next_requested.emit())
	for offset in ShapeCatalog.LOOKAHEAD:
		$preset_box/previews.add_child(Preview.new())

# 各區依序衝入並煞停，各區商品接著依序跳動，之後以波浪相位持續浮動；預放位置顯示之後兩關的形狀與目前的錨牌。
func open(game: RefCounted) -> void:
	show()
	_fill_cats(game)
	_fill_items(game)
	refresh(game)
	var previews := $preset_box/previews.get_children()
	for index in previews.size():
		previews[index].show_upcoming(game, index + 1)
	$shade.modulate.a = 0.0
	create_tween().tween_property($shade, "modulate:a", 1.0, Config.ENTER_DURATION)
	var phase := 0.0
	for index in _boxes.size():
		_boxes[index].enter(index * Config.ENTER_STAGGER, phase)
		phase += _boxes[index].slots.size() * Config.IDLE_PHASE_STEP

# 依目前金錢、持有數與牌型分數更新購買按鈕、價格、重骰費用與持有張數。
func refresh(game: RefCounted) -> void:
	for index in _cat_box.slots.size():
		var id: String = game.shop.offers[index]
		if not id.is_empty():
			_cat_box.slots[index].set_purchase(Market.price(id), game.money >= Market.price(id), game.cats.is_full())
	for index in _item_box.slots.size():
		var item: Dictionary = game.shop.item_offers[index]
		if not item.is_empty():
			var price := ItemMarket.price(item)
			_item_box.slots[index].update(item, game.hand_bonuses, price, game.money >= price, game.items_full())
	for family in Rules.GACHA_FAMILIES:
		var button: Button = _gacha_box.get_node(family)
		button.text = Config.GACHA_TEXTS[family] % Rules.GACHA_PRICE
		button.disabled = not game.can_draw_mark()
	_reroll.text = Config.REROLL_TEXT % game.shop.reroll_cost()
	_reroll.disabled = not game.can_reroll()
	_owned.text = Config.OWNED_TEXT % [game.cats.ids.size(), Catalog.MAX_EQUIPPED]

# 演出期間鎖定道具格並收起購買按鈕。
func set_interaction_enabled(enabled: bool) -> void:
	for slot in _item_box.slots:
		slot.set_interaction_enabled(enabled)

func cat_slot(slot: int) -> Control:
	return _cat_box.slots[slot]

func item_slot(slot: int) -> Control:
	return _item_box.slots[slot]

func reroll_center() -> Vector2:
	return _reroll.get_global_rect().get_center()

func gacha_center(family: String) -> Vector2:
	return _gacha_box.get_node(family).get_global_rect().get_center()

# 買下的商品放大後沿弧線旋轉飛到 target，原格同時顯示已售出。
func play_buy(source: Control, target: Rect2) -> void:
	play_sold(source)
	await _fly_goods(source.good_texture(), source.good_rect(), target)

# 抽到的轉換牌在抽卡機中央彈出並停留，再沿弧線旋轉飛到 target。
func play_gacha(item: Dictionary, target: Rect2) -> void:
	var view := ItemScenes.instantiate(item)
	view.position = Config.GACHA_CARD_POSITION
	_gacha_box.add_child(view)
	view.configure(item, {})
	view.hide_for_arrival()
	view.play_arrival()
	await get_tree().create_timer(Config.GACHA_REVEAL).timeout
	var rect: Rect2 = view.art_rect()
	var texture: Texture2D = view.art_texture()
	view.queue_free()
	await _fly_goods(texture, rect, target)

func _fly_goods(texture: Texture2D, rect: Rect2, target: Rect2) -> void:
	var flyer := TextureRect.new()
	flyer.texture = texture
	flyer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyer.z_as_relative = false
	flyer.z_index = Config.FLIGHT_LAYER
	add_child(flyer)
	flyer.size = rect.size
	flyer.pivot_offset = rect.size / 2
	flyer.global_position = rect.position
	var flight := create_tween()
	flight.tween_property(flyer, "scale", Vector2.ONE * Config.LIFT_SCALE, Config.LIFT_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flight.tween_method(_fly.bind(flyer, rect.position, target.position), 0.0, 1.0, Config.FLIGHT_DURATION)
	await flight.finished
	flyer.queue_free()

# 售出的格子換成已售出並彈跳。
func play_sold(source: Control) -> void:
	source.show_sold()
	PopBurst.play(self, source, Config.BUTTON_POP_SCALE, Config.POP)

# 貓牌翻面收起，換上新貨後翻回並依序跳動，重骰按鈕同時彈跳。
func play_reroll(game: RefCounted) -> void:
	PopBurst.play(self, _reroll, Config.BUTTON_POP_SCALE, Config.POP)
	var closing: Tween
	for slot in _cat_box.slots:
		closing = slot.flip(true)
	await closing.finished
	_fill_cats(game)
	refresh(game)
	var opening: Tween
	for slot in _cat_box.slots:
		opening = slot.flip(false)
	_cat_box.hop_goods()
	await opening.finished

func close() -> void:
	var last: Tween
	for index in _boxes.size():
		last = _boxes[index].exit(index * Config.EXIT_STAGGER)
	create_tween().tween_property($shade, "modulate:a", 0.0, Config.EXIT_DURATION + Config.EXIT_STAGGER * _boxes.size())
	await last.finished
	hide()

func _fill_cats(game: RefCounted) -> void:
	for index in _cat_box.slots.size():
		var id: String = game.shop.offers[index]
		if id.is_empty():
			_cat_box.slots[index].show_sold()
		else:
			_cat_box.slots[index].show_offer(id, game.cat_state(), Market.price(id))

# 沒有抽中品項的格子只顯示空卡位。
func _fill_items(game: RefCounted) -> void:
	for index in _item_box.slots.size():
		if game.shop.item_offers[index].is_empty():
			_item_box.slots[index].show_empty()
		else:
			_item_box.slots[index].show_offer(game.shop.item_offers[index])

# 飛行以 Cubic In Out 沿高於兩端中點 FLIGHT_ARC 的弧線前進，途中旋轉一圈並從抬起尺寸縮回。
func _fly(progress: float, flyer: Control, start: Vector2, end: Vector2) -> void:
	var eased: float = Tween.interpolate_value(0.0, 1.0, progress, 1.0, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	var control := (start + end) / 2 + Vector2.UP * Config.FLIGHT_ARC
	flyer.global_position = start.lerp(control, eased).lerp(control.lerp(end, eased), eased)
	flyer.rotation = Config.FLIGHT_SPIN * eased
	flyer.scale = Vector2.ONE * lerpf(Config.LIFT_SCALE, 1.0, eased)
