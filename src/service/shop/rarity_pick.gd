extends RefCounted

const Config = preload("res://src/configs/shop/shop_config.gd")
const Weighted = preload("res://src/service/shop/weighted_pick.gd")

# 依 RARITY_WEIGHTS 抽稀有度，再從 rarities 中該稀有度、且不在 excluded 的 ID 等機率選出一個；ID 依 rarities 的順序排列。
# 抽中的稀有度沒有可選的 ID 時，先往低稀有度、再往高稀有度遞補；全部都沒有時回傳空字串。
static func pick(rng: RandomNumberGenerator, rarities: Dictionary, excluded: Array) -> String:
	for rarity in fallback(Weighted.pick(rng, Config.RARITY_WEIGHTS)):
		var pool: Array = rarities.keys().filter(func(id): return rarities[id] == rarity and not excluded.has(id))
		if not pool.is_empty():
			return pool[rng.randi_range(0, pool.size() - 1)]
	return ""

static func fallback(rarity: String) -> Array:
	var index: int = Config.RARITY_ORDER.find(rarity)
	var lower: Array = Config.RARITY_ORDER.slice(0, index + 1)
	lower.reverse()
	return lower + Config.RARITY_ORDER.slice(index + 1)
