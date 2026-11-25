extends RefCounted

const Treats = preload("res://src/configs/treats/treat_catalog.gd")

# 道具以 {"kind": 類別, "id": 品項} 表示。登錄在 CATALOGS 的類別可在商店上架並列於測試入口，
# 各類別的品項表提供 definitions()、art(id) 與 summary(id)。
const CATALOGS = {"treat": Treats}

static func all() -> Array:
	var items: Array = []
	for kind in CATALOGS:
		for id in definitions(kind):
			items.append({"kind": kind, "id": id})
	return items

# 尚無品項的類別為空表。
static func definitions(kind: String) -> Dictionary:
	return CATALOGS[kind].definitions() if CATALOGS.has(kind) else {}

static func definition(item: Dictionary) -> Dictionary:
	return definitions(item.kind)[item.id]

static func art(item: Dictionary) -> String:
	return CATALOGS[item.kind].art(item.id)

static func summary(item: Dictionary) -> String:
	return CATALOGS[item.kind].summary(item.id)
