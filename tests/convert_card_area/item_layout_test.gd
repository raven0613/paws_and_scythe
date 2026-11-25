extends SceneTree

const Config = preload("res://src/configs/convert_card_area/convert_card_area_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Layout = preload("res://src/service/convert_card_area/item_layout.gd")
const AREA_WIDTH = 150.0
const MAX_COUNT = 6
var failures := 0

func _init() -> void:
	var width: float = Config.SLOT_SIZE.x
	_check(absf(Layout.get_positions(1, AREA_WIDTH)[0] + width / 2 - AREA_WIDTH / 2) < 1.0, "A single item sits in the middle")
	var pair := Layout.get_positions(Rules.ITEM_LIMIT, AREA_WIDTH)
	_check(pair[1] - pair[0] >= width, "Items within the limit stay apart")
	_check(Layout.get_positions(0, AREA_WIDTH).is_empty(), "An empty area has no positions")
	for count in range(2, MAX_COUNT + 1):
		var positions := Layout.get_positions(count, AREA_WIDTH)
		_check(absf(positions[0] + positions[-1] + width - AREA_WIDTH) < 2.0, "Items spread evenly around the middle")
		_check(positions[0] >= 0.0 and positions[-1] + width <= AREA_WIDTH, "Items stay within the area")
		for index in count:
			_check(positions[index] == roundf(positions[index]), "Pixel-art positions use whole pixels")
			_check(index == 0 or positions[index] > positions[index - 1], "Items keep their order")
		if count > Rules.ITEM_LIMIT:
			_check(positions[1] - positions[0] < width, "Extra items overlap")
	print("Item layout: %d failures" % failures)
	quit(1 if failures else 0)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
