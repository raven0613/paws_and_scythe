extends CanvasLayer

# 點擊來源後彈出的按鈕組，由上往下排列並依序從零彈出；按下按鈕時送出 chosen 並收起。
# 使用獨立圖層，繪製與滑鼠判定都在其他介面之上。
signal chosen(action: StringName, source: Control)

const Config = preload("res://src/configs/ui/action_menu_config.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")
const BoxStyle = preload("res://src/scripts/ui/box_style.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")

var _source: Control
var _buttons: Array = []

func _ready() -> void:
	layer = Config.LAYER

static func height(count: int) -> float:
	return count * Config.BUTTON_SIZE.y + (count - 1) * Config.GAP

# 再點同一個來源時收起。top 為按鈕組上緣中央的畫面座標；
# entries 每項為 action、text，可加 disabled 與 warning 讓按鈕停用並以警示色顯示文字。
func toggle(target: Control, entries: Array, top: Vector2, width: float = Config.BUTTON_SIZE.x) -> void:
	var reopened := _source == target
	close()
	if reopened:
		return
	_source = target
	for index in entries.size():
		var button := _create(entries[index], Vector2(width, Config.BUTTON_SIZE.y))
		button.position = top + Vector2(-width / 2, index * (Config.BUTTON_SIZE.y + Config.GAP))
		button.create_tween().tween_callback(PopBurst.play.bind(button, button, Config.POP_SCALE, Config.POP)).set_delay(index * Config.STAGGER)

func close() -> void:
	_source = null
	for button in _buttons:
		button.queue_free()
	_buttons = []

func _create(entry: Dictionary, button_size: Vector2) -> Button:
	var button := Button.new()
	BoxStyle.apply_button(button, Config.FONT_SIZE)
	button.text = entry.text
	button.disabled = entry.get("disabled", false)
	if entry.get("warning", false):
		button.add_theme_color_override("font_disabled_color", Palette.WARNING)
	button.size = button_size
	button.scale = Vector2.ZERO
	button.pressed.connect(_choose.bind(entry.action))
	button.add_to_group(BoardConfig.POPUP_GROUP)
	add_child(button)
	_buttons.append(button)
	return button

func _choose(action: StringName) -> void:
	var target := _source
	close()
	chosen.emit(action, target)

# 在按鈕與來源以外按下滑鼠時收起，事件繼續傳給其他元件。
func _input(event: InputEvent) -> void:
	if _source == null or not (event is InputEventMouseButton and event.pressed):
		return
	var areas: Array = _buttons + [_source]
	if not areas.any(func(area: Control): return area.get_global_rect().has_point(event.position)):
		close()
