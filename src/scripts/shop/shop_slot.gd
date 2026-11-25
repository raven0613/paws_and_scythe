extends Control

# 商品格共用的空卡位、已售出文字，以及商品的跳動、浮動與翻面；各類商品格加入自己的商品與購買方式。
const Config = preload("res://src/configs/shop/shop_view_config.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")
const Feedback = preload("res://src/configs/cat_cards/cat_feedback_config.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")

const CARD_POSITION = Vector2((Config.SLOT_SIZE.x - Feedback.CARD_SIZE.x) / 2, Config.RARITY_HEIGHT)
const CAPTION_POSITION = Vector2(0, Config.RARITY_HEIGHT + Feedback.CARD_SIZE.y + Config.BUTTON_GAP)

var phase := 0.0
var idle := false
# 商品的跳動與浮動作用於 goods，購買按鈕與價格維持在原位。
var _goods := Control.new()
var _placeholder := Panel.new()
var _sold := Label.new()
var _hop := 0.0
var _time := 0.0
var _idle_weight := 0.0

func _ready() -> void:
	size = Config.SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goods.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goods.size = Config.SLOT_SIZE
	_goods.pivot_offset = Config.SLOT_SIZE / 2
	add_child(_goods)
	_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placeholder.position = CARD_POSITION
	_placeholder.size = Feedback.CARD_SIZE
	_placeholder.add_theme_stylebox_override("panel", BoxStyle.flat(Palette.SLOT, Palette.SLOT_BORDER))
	_goods.add_child(_placeholder)
	_sold.position = CARD_POSITION
	_sold.size = Feedback.CARD_SIZE
	_sold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sold.add_theme_font_size_override("font_size", Config.BUTTON_SIZE)
	_sold.add_theme_color_override("font_color", Palette.DETAIL)
	_sold.text = Config.SOLD_TEXT
	_goods.add_child(_sold)
	_build()
	show_empty()

func show_sold() -> void:
	_set_good_visible(false)
	_sold.show()

# 沒有商品的格子只顯示空卡位。
func show_empty() -> void:
	_set_good_visible(false)
	_sold.hide()

func hop(delay: float) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_method(_set_hop, 0.0, 1.0, Config.HOP_DURATION)

func flip(closing: bool) -> Tween:
	var tween := create_tween()
	tween.tween_property(_goods, "scale:x", 0.0 if closing else 1.0, Config.FLIP_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN if closing else Tween.EASE_OUT)
	return tween

func set_idle(enabled: bool) -> void:
	idle = enabled
	set_process(true)

# 各類商品格在此建立商品、價格與購買方式。
func _build() -> void:
	pass

func _set_good_visible(_visible: bool) -> void:
	pass

# 跳動以半個正弦往上再落回；停留時依相位上下浮動形成波浪，浮動幅度在 IDLE_FADE 內漸入漸出。
func _set_hop(progress: float) -> void:
	_hop = -sin(progress * PI) * Config.HOP_HEIGHT

func _process(delta: float) -> void:
	_time += delta
	_idle_weight = move_toward(_idle_weight, 1.0 if idle else 0.0, delta / Config.IDLE_FADE)
	_goods.position.y = _hop + sin(_time / Config.IDLE_PERIOD * TAU + phase) * Config.IDLE_AMPLITUDE * _idle_weight
