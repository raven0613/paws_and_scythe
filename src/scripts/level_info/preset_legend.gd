extends HBoxContainer

# 預放位置預覽的圖例：預放格、錨牌與起始格的顏色。
const Config = preload("res://src/configs/level_info/level_info_config.gd")
const Palette = preload("res://src/configs/ui/ui_palette.gd")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", Config.LEGEND_GAP * 2)
	for entry in Config.LEGEND:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", Config.LEGEND_GAP)
		var swatch := ColorRect.new()
		swatch.color = entry[1]
		swatch.custom_minimum_size = Vector2.ONE * Config.LEGEND_SWATCH
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var label := Label.new()
		label.text = entry[0]
		label.add_theme_font_size_override("font_size", Config.LEGEND_SIZE)
		label.add_theme_color_override("font_color", Palette.DETAIL)
		item.add_child(swatch)
		item.add_child(label)
		add_child(item)
