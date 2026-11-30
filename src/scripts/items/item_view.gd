@tool
extends Control

# 商店與轉換牌區共用的道具：點擊、Hover 放大抖動、滑到新位置、取得時彈出與賣出消失。
# 各類道具的場景提供 visual 節點，並覆寫卡面、Hover 內容與圖片範圍；動作都作用於 visual。
signal clicked(view: Control)

const Motion = preload("res://src/configs/items/item_motion_config.gd")
const HoverPop = preload("res://src/scripts/motion/hover_pop.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")
const Vanish = preload("res://src/scripts/motion/vanish.gd")

var item: Dictionary = {}
var interaction_enabled := false
var _pressing := false
var _hovered := false
var _motion: Tween
var _slide: Tween
@onready var _visual: Control = $visual

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_enter_hover)
	mouse_exited.connect(_leave_hover)
	HoverInfo.bind_source(self, func(): return ["", ""] if item.is_empty() else hover_content())

# bonuses 為各牌型目前的達成分數，供說明列出使用前後的數值。
func configure(value: Dictionary, _bonuses: Dictionary) -> void:
	item = value

func hover_content() -> Array:
	return ["", ""]

func art_rect() -> Rect2:
	return Rect2(global_position, size)

func art_texture() -> Texture2D:
	return null

func slide_to(x: float) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(self, "position:x", x, Motion.SLIDE_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_for_arrival() -> void:
	_visual.scale = Vector2.ZERO

func play_arrival() -> void:
	_begin_motion()
	_motion = PopBurst.play(self, _visual, Motion.ARRIVAL_SCALE, Motion.ARRIVAL_POP)

func play_vanish() -> Tween:
	_begin_motion()
	return Vanish.play(self, _visual, Motion.VANISH)

# 新的動作接手姿態，進行中的動作與 Hover 停止。
func _begin_motion() -> void:
	_hovered = false
	if _motion:
		_motion.kill()

func _enter_hover() -> void:
	if interaction_enabled:
		_begin_motion()
		_hovered = true
		_motion = HoverPop.enter(self, _visual, Motion.HOVER)

func _leave_hover() -> void:
	if _hovered:
		_begin_motion()
		_motion = HoverPop.release(self, _visual, Motion.HOVER)

func _gui_input(event: InputEvent) -> void:
	if not interaction_enabled or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if event.pressed:
		_pressing = true
	elif _pressing:
		_pressing = false
		clicked.emit(self)
