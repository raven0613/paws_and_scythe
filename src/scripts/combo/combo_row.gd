@tool
extends Control

const Motion = preload("res://src/service/score/number_motion.gd")
const Feedback = preload("res://src/configs/score/score_feedback_config.gd")
const Config = preload("res://src/configs/combo/combo_config.gd")
@onready var _count = $spacing/idle/visual/caption/score.motion
var _initial_score := 0.0
var description_text := ""
var _framed := false
var _frame_target := Color.BLACK
var _frame_tween: Tween

@export var hand_name: String = "":
	set(value):
		hand_name = value
		_refresh()
@export var score: float = 0.0:
	get:
		return _count.current if is_node_ready() else _initial_score
	set(value):
		_initial_score = value
		_refresh_score()
@export_enum("01", "02", "03") var frame_index: int = 0:
	set(value):
		frame_index = value
		_refresh()
@export var frame_color: Color = Config.FRAME_COLOR:
	set(value):
		frame_color = value
		_refresh()
@export var text_color: Color = Config.TEXT_COLOR:
	set(value):
		text_color = value
		_refresh()
@export var score_color: Color = Config.SCORE_COLOR:
	set(value):
		score_color = value
		_refresh()
@export var shadow_color: Color = Config.SHADOW_COLOR:
	set(value):
		shadow_color = value
		_refresh()


func _ready() -> void:
	$spacing.z_index = Feedback.LABEL_LAYER
	$spacing/idle/visual/caption/hand.minimum_size_changed.connect(_fit_text)
	$spacing/idle/visual/caption/score.minimum_size_changed.connect(_fit_text)
	_refresh_score()
	_refresh()
	if not Engine.is_editor_hint():
		HoverInfo.bind_source(self, _hover_content)

# 撲滿條沒有組成的牌，標題只顯示名稱。
func _hover_content() -> Array:
	var cells: Array = get_meta("cells", [])
	return [Config.DETAILS_TITLE_FORMAT % [tr(hand_name), cells.size()] if not cells.is_empty() else tr(hand_name), description_text]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var texture := load(Config.FRAME_PATHS[frame_index]) as Texture2D
	for patch in [$spacing/idle/visual/frame, $spacing/idle/visual/shadow]:
		patch.texture = texture
		patch.patch_margin_left = Config.SLICE_MARGIN
		patch.patch_margin_right = Config.SLICE_MARGIN
		patch.patch_margin_top = Config.SLICE_MARGIN
		patch.patch_margin_bottom = Config.SLICE_MARGIN
	$spacing/idle/visual/frame.self_modulate = frame_color
	$spacing/idle/visual/shadow.self_modulate = shadow_color
	$spacing/idle/visual/caption/hand.text = tr(hand_name)
	$spacing/idle/visual/caption/hand.add_theme_color_override("font_color", text_color)
	$spacing/idle/visual/caption/score.add_theme_color_override("font_color", score_color)
	for label in [$spacing/idle/visual/caption/hand, $spacing/idle/visual/caption/score]:
		label.add_theme_font_size_override("font_size", Config.FONT_SIZE)
	_fit_text()


func _fit_text() -> void:
	if not is_node_ready() or $spacing/idle/visual/frame.texture == null:
		return
	var text_size: Vector2 = $spacing/idle/visual/caption.get_combined_minimum_size()
	custom_minimum_size = $spacing/idle/visual/frame.texture.get_size().max(text_size + Config.TEXT_PADDING * 2)
	size = custom_minimum_size
	pivot_offset = size / 2
	$spacing.size = size
	$spacing.pivot_offset = size / 2
	$spacing/idle/visual.size = size
	$spacing/idle/visual.pivot_offset = size / 2
	$spacing/idle/visual/frame.position = Vector2.ZERO
	$spacing/idle/visual/frame.size = size
	$spacing/idle/visual/shadow.position = Config.SHADOW_OFFSET
	$spacing/idle/visual/shadow.size = size
	$spacing/idle/visual/caption.position = Config.TEXT_PADDING
	$spacing/idle/visual/caption.size = size - Config.TEXT_PADDING * 2


# 第一次設定外框色時直接套用；之後換色時，顯示中的列在 FRAME_BLEND_DURATION 內補間到新的顏色。
func blend_frame(color: Color) -> void:
	if _framed and color == _frame_target:
		return
	var animated := _framed and visible and is_inside_tree() and not Engine.is_editor_hint()
	_framed = true
	_frame_target = color
	if _frame_tween:
		_frame_tween.kill()
	if not animated:
		frame_color = color
		return
	_frame_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_frame_tween.tween_property(self, "frame_color", color, Config.FRAME_BLEND_DURATION)

func prepare_settlement() -> void:
	pivot_offset = size / 2

func score_origin() -> Vector2:
	return $spacing/idle/visual/caption/score.get_global_rect().get_center()

func _refresh_score() -> void:
	if is_node_ready():
		$spacing/idle/visual/caption/score.set_value(_initial_score)

func begin_count(target: float, seconds: float) -> void:
	$spacing/idle/visual/caption/score.begin_count(target, seconds)
	$spacing/idle/visual/caption/score.scale = Vector2.ONE
	$spacing/idle/visual/caption/score.pivot_offset = $spacing/idle/visual/caption/score.size / 2

func count_progress(progress: float) -> void:
	$spacing/idle/visual/caption/score.count_progress(progress)
	$spacing/idle/visual/caption/score.pivot_offset = $spacing/idle/visual/caption/score.size / 2
	$spacing/idle/visual/caption/score.scale = Motion.scale_at(progress)

func finish_count() -> void:
	$spacing/idle/visual/caption/score.finish_count()
	$spacing/idle/visual/caption/score.scale = Vector2.ONE

func reset_feedback() -> void:
	scale = Vector2.ONE
	$spacing/idle/visual/caption/score.scale = Vector2.ONE

func idle_offset() -> float:
	return $spacing/idle.position.y

func set_idle_offset(value: float) -> void:
	$spacing/idle.position.y = value

func hover_visual() -> Control:
	return $spacing/idle/visual

func spacing_visual() -> Control:
	return $spacing
