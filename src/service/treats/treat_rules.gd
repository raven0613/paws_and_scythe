extends RefCounted

const Catalog = preload("res://src/configs/treats/treat_catalog.gd")

# 回傳使用貓點心後的各牌型達成分數，傳入的表維持原值。
static func upgrade(bonuses: Dictionary, id: String) -> Dictionary:
	return bonuses.merged({id: bonuses[id] + Catalog.TREATS[id].upgrade}, true)
