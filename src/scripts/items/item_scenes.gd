extends RefCounted

# 各類道具在商店與轉換牌區共用的場景。
const SCENES = {
	"treat": preload("res://src/scenes/treats/treat.tscn"),
	"convert": preload("res://src/scenes/convert_card.tscn"),
}

static func instantiate(item: Dictionary) -> Control:
	return SCENES[item.kind].instantiate()
