extends SceneTree

const Config = preload("res://src/configs/combo/combo_config.gd")
const Stack = preload("res://src/service/combo/combo_stack.gd")
var failures := 0

func _init() -> void:
	var height := Config.FONT_SIZE + Config.TEXT_PADDING.y * 2
	var step := height + Config.ROW_GAP
	for count in range(1, 12):
		var content := step * count - Config.ROW_GAP
		_check(is_equal_approx(Stack.squeeze(content, height, content), 1.0), "A list that exactly fits keeps its spacing.")
		_check(is_equal_approx(Stack.squeeze(content, height, content + step), 1.0), "A list shorter than the limit keeps its spacing.")
		if count == 1:
			_check(is_equal_approx(Stack.squeeze(content, height, height * 0.5), 1.0), "A single row is never squeezed.")
			continue
		var limit := content * 0.6
		var factor := Stack.squeeze(content, height, limit)
		var last_top := step * (count - 1)
		_check(factor < 1.0 and factor > 0.0, "A list taller than the limit is squeezed.")
		_check(is_equal_approx(last_top * factor + height, limit), "The last row's bottom touches the limit.")
		_check(step * factor < step, "Rows move closer together than the natural step.")
		_check(is_equal_approx(Stack.squeeze(content, height, height), 0.0), "Rows stack on the first row when only one row fits.")
		_check(is_equal_approx(Stack.squeeze(content, height, height * 0.5), 0.0), "Squeezing never flips the order of rows.")
	if failures == 0:
		print("Combo stack passed: natural spacing within the limit, proportional squeeze and bottom alignment.")
	quit(int(failures > 0))

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
