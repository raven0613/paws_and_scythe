extends RefCounted

# 測試入口的道具選擇：每次點擊增加一個，總數達到 limit 後再點已選的道具則歸零；選取清單為新的陣列。
static func toggle(selected: Array, item: Dictionary, limit: int) -> Array:
	if selected.size() < limit:
		return selected + [item.duplicate()]
	return selected.filter(func(other: Dictionary): return other != item)

static func can_toggle(selected: Array, item: Dictionary, limit: int) -> bool:
	return selected.size() < limit or selected.has(item)

static func count(selected: Array, item: Dictionary) -> int:
	return selected.count(item)
