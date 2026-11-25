extends RefCounted

const Config = preload("res://src/configs/convert_card_area/convert_card_area_config.gd")

# 回傳各道具槽位的 X：整排以區域中線置中，一個位於正中央，多個平均分開，超過區域寬度時縮小間距並重疊。
static func get_positions(count: int, area_width: float) -> PackedFloat32Array:
	var width: float = Config.SLOT_SIZE.x
	var step: float = width + Config.ITEM_GAP
	if count > 1:
		step = minf(step, (area_width - width) / (count - 1))
	var start := (area_width - width - step * (count - 1)) / 2
	var positions := PackedFloat32Array()
	for index in count:
		positions.append(roundf(start + step * index))
	return positions
