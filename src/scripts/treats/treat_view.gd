@tool
extends Control

signal clicked(view: Control)

const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Config = preload("res://src/configs/treats/treat_motion_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Treats = preload("res://src/service/treats/treat_rules.gd")
const HoverPop = preload("res://src/scripts/motion/hover_pop.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")
const Vanish = preload("res://src/scripts/motion/vanish.gd")

var item: Dictionary = {}
var interaction_enabled := false
var _description := ""
var _pressing := false
var _hovered := false
var _motion: Tween
var _slide: Tween
@onready var _visual: Control = $visual
@onready var _shadow: Sprite2D = $visual/shadow
@onready var _artwork: Sprite2D = $visual/artwork

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_enter_hover)
	mouse_exited.connect(_leave_hover)
	HoverInfo.bind_source(self, func(): return [Catalog.TREATS[item.id].name, _description] if item.has("id") else ["", ""])

# bonuses 為各牌型目前的達成分數，說明列出使用前後的分數。
func configure(value: Dictionary, bonuses: Dictionary) -> void:
	item = value
	_description = Catalog.DESCRIPTION.format({
		"hand": Rules.HAND_NAMES[item.id], "upgrade": Catalog.TREATS[item.id].upgrade,
		"current": bonuses[item.id], "next": Treats.upgrade(bonuses, item.id)[item.id],
	})
	var texture: Texture2D = load(Catalog.art(item.id))
	var offset := _shadow.position - _artwork.position
	_artwork.position = ((size - texture.get_size()) / 2).floor()
	_shadow.position = _artwork.position + offset
	_artwork.texture = texture
	_shadow.texture = texture

func art_rect() -> Rect2:
	return Rect2(global_position + _artwork.position, _artwork.texture.get_size())

func art_texture() -> Texture2D:
	return _artwork.texture

func slide_to(x: float) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(self, "position:x", x, Config.SLIDE_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_for_arrival() -> void:
	_visual.scale = Vector2.ZERO

func play_arrival() -> void:
	_begin_motion()
	_motion = PopBurst.play(self, _visual, Config.ARRIVAL_SCALE, Config.ARRIVAL_POP)

func play_vanish() -> Tween:
	_begin_motion()
	return Vanish.play(self, _visual, Config.VANISH)

# 一口一口被咬掉，演出期間由吃掉演出控制姿態，結束後圖案已完全消失。
func play_eat() -> void:
	_begin_motion()
	HoverPop.rest(_visual)
	z_as_relative = false
	z_index = Config.EAT_LAYER
	await $eating.play(_visual, _artwork, _shadow, item.id)
	z_as_relative = true
	z_index = 0

# 新的動作接手姿態，進行中的動作與 Hover 停止。
func _begin_motion() -> void:
	_hovered = false
	if _motion:
		_motion.kill()

func _enter_hover() -> void:
	if interaction_enabled:
		_begin_motion()
		_hovered = true
		_motion = HoverPop.enter(self, _visual, Config.HOVER)

func _leave_hover() -> void:
	if _hovered:
		_begin_motion()
		_motion = HoverPop.release(self, _visual, Config.HOVER)

func _gui_input(event: InputEvent) -> void:
	if not interaction_enabled or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if event.pressed:
		_pressing = true
	elif _pressing:
		_pressing = false
		clicked.emit(self)
