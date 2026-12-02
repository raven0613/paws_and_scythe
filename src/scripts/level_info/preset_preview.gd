extends Control

# 之後某一關的預放位置：上方標題，下方畫出預放格、起始格與範圍內的錨牌，不畫牌面。
# 範圍為形狀與起始格的外框再往外 PREVIEW_MARGIN 格，格子依控制項大小縮放並置中。
const Config = preload("res://src/configs/level_info/level_info_config.gd")
const BoardConfig = preload("res://src/configs/board/board_config.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")

var _title := Label.new()
var _cells: Array[Vector2i] = []
var _anchors: Array[Vector2i] = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Config.PREVIEW_SIZE
	_title.anchor_right = 1.0
	_title.offset_bottom = Config.PREVIEW_TITLE_HEIGHT
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", Config.PREVIEW_TITLE_SIZE)
	_title.add_theme_color_override("font_color", Palette.TEXT)
	add_child(_title)

# 顯示本關之後第 offset 關；排程只到最終關，最終關之後的第一格顯示最終關，其餘隱藏。
func show_upcoming(game: RefCounted, offset: int) -> void:
	visible = offset < game.layouts.size() or offset == 1
	_cells.clear()
	if offset < game.layouts.size():
		_cells.assign(game.layouts[offset].cells)
		_title.text = Config.PREVIEW_TITLE % (game.level + offset)
	else:
		_title.text = Config.FINAL_TEXT
	_anchors = game.anchored_cells()
	queue_redraw()

func _draw() -> void:
	if _cells.is_empty():
		return
	var low := BoardConfig.INITIAL_CELL
	var high := BoardConfig.INITIAL_CELL
	for cell in _cells:
		low = low.min(cell)
		high = high.max(cell)
	low -= Vector2i.ONE * Config.PREVIEW_MARGIN
	high += Vector2i.ONE * Config.PREVIEW_MARGIN
	var grid := Vector2(high - low + Vector2i.ONE)
	var area := Rect2(0, Config.PREVIEW_TITLE_HEIGHT, size.x, size.y - Config.PREVIEW_TITLE_HEIGHT)
	var side := minf(minf(area.size.x / grid.x, area.size.y / grid.y), Config.PREVIEW_CELL_MAX)
	var origin := area.position + (area.size - grid * side) / 2
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			var rect := Rect2(origin + Vector2(cell - low) * side, Vector2.ONE * side).grow(-Config.PREVIEW_CELL_GAP)
			draw_rect(rect, Config.PRESET_COLOR if _cells.has(cell) else Config.EMPTY_COLOR)
			if _anchors.has(cell):
				draw_rect(rect.grow(-side / 4), Config.ANCHOR_COLOR)
			if cell == BoardConfig.INITIAL_CELL:
				draw_rect(rect, Config.START_COLOR, false, Config.PREVIEW_START_WIDTH)
