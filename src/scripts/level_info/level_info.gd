extends Control

# 等級資訊彈窗：依牌型階級列出目前的達成分數與整局達成次數，下方顯示之後兩關的預放位置。
# 點面板外、關閉鈕或按取消鍵收起。
signal closed

const Config = preload("res://src/configs/level_info/level_info_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Numbers = preload("res://src/configs/gameplay/gameplay_ui_config.gd")
const ShapeCatalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")
const Preview = preload("res://src/scripts/level_info/preset_preview.gd")

@onready var _content: VBoxContainer = $center/panel/margin/content
@onready var _title: Label = $center/panel/margin/content/title
@onready var _table: GridContainer = $center/panel/margin/content/table
@onready var _close: Button = $center/panel/margin/content/close
# 依牌型列出達成分數與達成次數的標籤。
var _bonus_labels := {}
var _count_labels := {}
var _previews: Array = []

func _ready() -> void:
	z_index = Config.LAYER
	$shade.color = Palette.SHADE
	$center/panel.add_theme_stylebox_override("panel", BoxStyle.flat(Palette.PANEL, Palette.PANEL_BORDER))
	for side in ["left", "right", "top", "bottom"]:
		$center/panel/margin.add_theme_constant_override("margin_" + side, Config.PANEL_MARGIN)
	_content.add_theme_constant_override("separation", Config.SECTION_GAP)
	_title.add_theme_font_size_override("font_size", Config.TITLE_SIZE)
	_title.add_theme_color_override("font_color", Palette.TITLE)
	_build_table()
	for offset in ShapeCatalog.LOOKAHEAD:
		var preview := Preview.new()
		$center/panel/margin/content/previews.add_child(preview)
		_previews.append(preview)
	_close.text = Config.CLOSE_TEXT
	BoxStyle.apply_button(_close, Config.BUTTON_SIZE)
	_close.pressed.connect(close)

func _build_table() -> void:
	_table.columns = Config.HEADERS.size()
	_table.add_theme_constant_override("h_separation", Config.COLUMN_GAP)
	_table.add_theme_constant_override("v_separation", Config.ROW_GAP)
	for header in Config.HEADERS:
		_table.add_child(_label(header, Config.HEADER_SIZE, Palette.DETAIL))
	for kind in Rules.HAND_ORDER:
		_table.add_child(_label(Rules.HAND_NAMES[kind], Config.TEXT_SIZE, Palette.TEXT))
		_bonus_labels[kind] = _label("", Config.TEXT_SIZE, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		_count_labels[kind] = _label("", Config.TEXT_SIZE, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		_table.add_child(_bonus_labels[kind])
		_table.add_child(_count_labels[kind])

func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func open(game: RefCounted) -> void:
	_title.text = Config.TITLE_TEXT % game.level
	for kind in Rules.HAND_ORDER:
		_bonus_labels[kind].text = Numbers.number(game.hand_bonuses[kind])
		_count_labels[kind].text = str(game.hand_counts.get(kind, 0))
	for index in _previews.size():
		_previews[index].show_upcoming(game, index + 1)
	show()

func close() -> void:
	hide()
	closed.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
