@tool
extends Control

signal selection_requested(card: Control)
signal drag_requested(card: Control, pointer: Vector2)

const Config = preload("res://src/configs/playing_card/playing_card_config.gd")
const DragConfig = preload("res://src/configs/hand_area/card_drag_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const CardTilt = preload("res://src/scripts/motion/card_tilt.gd")
const CardMarks = preload("res://src/scripts/playing_card/card_marks.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

# 可點選時接收點擊；其餘時候仍接收滑鼠進出，讓 Hover 顯示牌面、材質與印章。
@export var selection_enabled: bool = false:
	set(value):
		selection_enabled = value
		mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_PASS
		focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
		if _marks:
			_marks.queue_redraw()

var card: Card
var description_text := ""
# 本關狀態：撲滿已儲存的分數，以及場上紙箱是否用過本次結算不消耗次數的操作。
var saving := 0.0
var nugget := 0
var box_state := ""
var selected := false
var mark_colors: Array = []
var target_selected := false
# 選牌模式中不能作用的牌變暗。
var dimmed := false:
	set(value):
		dimmed = value
		$visual.modulate = Config.DIM_COLOR if value else Color.WHITE
# 可拖曳的手牌按住移動超過 START_DISTANCE 時送出 drag_requested。
var draggable := false
var _pressing := false
var _press_origin := Vector2.ZERO
var _marks: Node2D
var _card_marks := CardMarks.new()
var _tilt: RefCounted

func _ready() -> void:
	_card_marks.setup(size)
	$visual.add_child(_card_marks)
	_marks = Node2D.new()
	_marks.name = "highlights"
	$visual.add_child(_marks)
	_marks.draw.connect(_draw_marks)
	mouse_entered.connect(_marks.queue_redraw)
	mouse_exited.connect(_marks.queue_redraw)
	focus_entered.connect(_marks.queue_redraw)
	focus_exited.connect(_marks.queue_redraw)
	if not Engine.is_editor_hint():
		_tilt = CardTilt.new($visual, size)
		HoverInfo.bind_source(self, _hover_content)

# 依序列出材質、印章、永久加分、本關狀態與操作說明。
func _hover_content() -> Array:
	if card == null:
		return ["", ""]
	var lines: Array[String] = []
	if not card.material.is_empty():
		lines.append(Config.MARK_TEXT % [Materials.MATERIALS[card.material].name, Materials.summary(card.material)])
	for id in card.seals:
		lines.append(Config.MARK_TEXT % [Seals.SEALS[id].name, Seals.summary(id)])
	if card.seal_rule("burns", false):
		lines.append(Config.CHARGES_TEXT % card.charges[card.seal_with("burns")])
	if card.spent():
		lines.append(Config.SPENT_TEXT)
	elif card.seal_rule("absorbs", false):
		lines.append(Config.ABSORB_FLOOR_TEXT % Rules.DECK_FLOOR)
	if card.bonus != 0:
		lines.append(Config.BONUS_TEXT % card.bonus)
	if saving > 0.0:
		lines.append(Config.SAVING_TEXT % roundi(saving))
	if nugget > 0:
		lines.append(Config.NUGGET_TEXT % nugget)
	if not box_state.is_empty():
		lines.append(box_state)
	if not description_text.is_empty():
		lines.append(description_text)
	return [card.caption(), "\n".join(lines)]

func set_card(value: Card) -> void:
	card = value
	$visual/face.modulate = Rules.SUIT_COLORS[card.suit]
	$visual/face/big.animation = Rules.SUITS[card.suit]
	for corner in [$visual/face/top_left, $visual/face/bottom_right]:
		corner.get_node("rank").text = Rules.RANKS[card.rank - 1]
		corner.get_node("small").animation = Rules.SUITS[card.suit]
	description_text = ""
	refresh_marks()

# 材質、印章與印章次數改變後重畫標示；box_spent 為場上紙箱已用過本次結算不消耗次數的操作。
func refresh_marks(box_spent := false) -> void:
	_card_marks.show_marks(card, box_spent)

# saving 為撲滿已儲存的分數，nugget 為金礦已累積的金錢；box 為場上紙箱本次結算的次數狀態，-1 不在場上或不是紙箱、0 已使用、1 可用。
func set_status(saving_value: float, nugget_value: int, box: int) -> void:
	saving = saving_value
	nugget = nugget_value
	box_state = "" if box < 0 else (Config.BOX_READY_TEXT if box == 1 else Config.BOX_SPENT_TEXT)
	refresh_marks(box == 0)

func set_marks(colors: Array, target: bool = false) -> void:
	mark_colors = colors
	target_selected = target
	_marks.queue_redraw()

# 左鍵按下後未拖曳就放開才切換選取；拖曳開始後這次按壓不再選取。
func _gui_input(event: InputEvent) -> void:
	if not selection_enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_pressing = true
			_press_origin = event.position
		elif _pressing:
			_pressing = false
			selection_requested.emit(self)
	elif event is InputEventMouseMotion and _pressing and draggable and event.position.distance_to(_press_origin) > DragConfig.START_DISTANCE:
		_pressing = false
		accept_event()
		drag_requested.emit(self, event.global_position)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		selection_requested.emit(self)

func _draw_marks() -> void:
	for index in mark_colors.size():
		var color: Color = mark_colors[index]
		color.a = Config.MARK_ALPHA
		_marks.draw_rect(Rect2(Vector2.ZERO, size).grow(-Config.OUTLINE_WIDTH * index), color, false, Config.OUTLINE_WIDTH)
	if target_selected:
		var color := Config.SELECTION_COLOR
		color.a = Config.HIGHLIGHT_ALPHA
		_marks.draw_rect(Rect2(Vector2.ZERO, size), color)
	elif selection_enabled and (has_focus() or Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())):
		_marks.draw_rect(Rect2(Vector2.ZERO, size), Config.HOVER_COLOR)

func group_visual() -> Node2D:
	return $visual

func group_shadow() -> Node2D:
	return $visual/shadow

# 整張卡面依 tilt 透視傾斜，在 visual 位置更新後呼叫；零為原本的平面卡面。
func set_tilt(tilt: Vector2, perspective: float) -> void:
	_tilt.apply(tilt, perspective)
