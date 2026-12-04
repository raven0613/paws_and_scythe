extends SceneTree

const Shapes = preload("res://src/service/level_preset/preset_shapes.gd")
const Catalog = preload("res://src/configs/level_preset/preset_shape_catalog.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
var failures := 0

func _init() -> void:
	_test_orient()
	_test_center()
	_test_lines()
	_test_roll()
	print("Preset shapes: %d failures" % failures)
	quit(1 if failures else 0)

# 四種翻轉保持張數與相對形狀；T 字只有 T 與倒 T 兩種，方塊翻來翻去都一樣，每種形狀在每個方向都維持橫向。
func _test_orient() -> void:
	var tee := {}
	var square := {}
	for turn in Shapes.ORIENTATIONS:
		var cells := Shapes.center(Shapes.orient(Catalog.SHAPES.tee.cells, turn))
		_check(cells.size() == 4, "Orienting keeps every cell")
		cells.sort()
		tee[str(cells)] = true
		var block := Shapes.center(Shapes.orient(Catalog.SHAPES.square.cells, turn))
		block.sort()
		square[str(block)] = true
		for id in Catalog.SHAPES:
			var size := _size(Shapes.orient(Catalog.SHAPES[id].cells, turn))
			_check(size.x >= size.y, "Every orientation stays horizontal: %s" % id)
	_check(tee.size() == 2 and square.size() == 1, "A tee flips two ways and a square stays the same")

func _size(cells: Array[Vector2i]) -> Vector2i:
	var low := cells[0]
	var high := cells[0]
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	return high - low + Vector2i.ONE

# 外框中心對準起始格，中心落在兩格之間時取左上那一格。
func _test_center() -> void:
	var start := BoardConfig.INITIAL_CELL
	var cross := Shapes.center(Shapes.orient(Catalog.SHAPES.hollow_cross.cells, 0))
	_check(not cross.has(start) and Shapes.lines(cross).size() == 2, "The hollow cross keeps the start cell empty")
	_check([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].all(func(direction): return cross.has(start + direction)), "The cross surrounds the start cell")
	var square := Shapes.center(Shapes.orient(Catalog.SHAPES.square.cells, 0))
	_check(square[0] == start, "An even shape puts its upper left middle cell on the start cell")
	var row := Shapes.center(Shapes.orient(Catalog.SHAPES.row.cells, 0))
	_check(row[1] == start and row[0] == start + Vector2i.LEFT, "A row of four puts its second card on the start cell")

# 同一橫列或直行有兩張以上的牌時連成一條線，中間不屬於形狀的格子是空格。
func _test_lines() -> void:
	var cross := Shapes.lines(Shapes.orient(Catalog.SHAPES.hollow_cross.cells, 0))
	_check(cross.size() == 2 and cross.all(func(line): return line.size() == 3), "The hollow cross has two lines with a middle gap")
	_check(Shapes.lines(Shapes.orient(Catalog.SHAPES.diagonal.cells, 0)).is_empty(), "Diagonal cards share no line")
	var square := Shapes.lines(Shapes.orient(Catalog.SHAPES.square.cells, 0))
	_check(square.size() == 4 and square.all(func(line): return line.size() == 2), "A square has two rows and two columns")
	var spaced := Shapes.lines(Shapes.orient(Catalog.SHAPES.spaced_row.cells, 1))
	_check(spaced.size() == 1 and spaced[0].size() == 7 and spaced[0][1] - spaced[0][0] == Vector2i.RIGHT, "A flipped spaced row runs right through its gaps")

func _test_roll() -> void:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = Rules.TEST_SEED
	b.seed = Rules.TEST_SEED
	var seen := {}
	for i in Rules.TEST_SAMPLES:
		var layout := Shapes.roll(a)
		_check(layout == Shapes.roll(b), "The same seed rolls the same layout")
		_check(Catalog.SHAPES.has(layout.shape) and layout.cells.size() == Catalog.SHAPES[layout.shape].cells.size(), "A layout keeps the shape's cells")
		seen[layout.shape] = true
	_check(seen.size() > 1, "Rolls vary the shape")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
