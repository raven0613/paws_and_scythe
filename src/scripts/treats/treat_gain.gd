extends Control

const Config = preload("res://src/configs/treats/treat_motion_config.gd")
const Odometer = preload("res://src/scripts/score/odometer/odometer_label.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")

# 數字在 window 內滾動，縮放與抖動作用於 window。
var _window := Control.new()
var _number := Odometer.new()
var _pop: Tween

func _ready() -> void:
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.clip_contents = true
	_number.add_theme_font_size_override("font_size", Config.GAIN_FONT_SIZE)
	_number.add_theme_color_override("font_outline_color", Config.GAIN_OUTLINE)
	_number.add_theme_constant_override("outline_size", Config.GAIN_OUTLINE_SIZE)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tint(Config.GAIN_COLOR)
	_window.add_child(_number)
	add_child(_window)
	hide()

# 「牌型 +」之後的數字從零滾動到 amount，文字以自身中心從零彈出。
func begin(prefix: String, amount: int) -> void:
	_number.prefix = prefix
	_number.set_value(0)
	_number.begin_count(amount, Config.DURATION)
	_number.size = _number.get_minimum_size()
	_window.size = Vector2(_number.size.x, Config.GAIN_WINDOW_HEIGHT)
	_window.position = -_window.size / 2
	_number.position = Vector2(0, (_window.size.y - _number.size.y) / 2)
	_window.scale = Vector2.ZERO
	show()
	_play_pop(Config.GAIN_ENTER_SCALE, Config.GAIN_POP)

func count_progress(progress: float) -> void:
	_number.count_progress(progress)

# 每咬一口跳一下，最後一口放大抖動並亮起。
func bite(last: bool) -> void:
	if not last:
		_play_pop(Config.GAIN_BITE_SCALE, Config.GAIN_POP)
		return
	_play_pop(Config.GAIN_FINAL_SCALE, Config.GAIN_FINAL_POP)
	create_tween().tween_method(_tint, Config.GAIN_FLASH, Config.GAIN_COLOR, Config.GAIN_FLASH_DURATION)

# 文字範圍，與本元件的父節點同一座標。
func text_rect() -> Rect2:
	return Rect2(position + _window.position, _window.size)

func leave() -> Tween:
	_pop.kill()
	_pop = create_tween()
	_pop.tween_property(_window, "scale", Vector2.ZERO, Config.GAIN_SHRINK).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_pop.tween_callback(hide)
	return _pop

func _play_pop(peak: float, profile: Dictionary) -> void:
	if _pop:
		_pop.kill()
	_pop = PopBurst.play(self, _window, peak, profile)

func _tint(color: Color) -> void:
	_number.add_theme_color_override("font_color", color)
