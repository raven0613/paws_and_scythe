extends RefCounted

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const ComboConfig = preload("res://src/configs/combo/combo_config.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const Entry = preload("res://src/configs/combo/combo_entry.gd")
const CatText = preload("res://src/scripts/cat_cards/cat_score_text.gd")

# Combo 清單依預覽的牌型排列，已去除的撲滿接在最後，顯示等待下一次結算入帳的分數。
# 上次結算時不存在、這次得分的牌型標為本回合新成立。
static func build(preview: Dictionary) -> Array[Entry]:
	var entries: Array[Entry] = []
	for index in preview.groups.size():
		var group: Dictionary = preview.groups[index]
		var entry := Entry.new()
		entry.hand_name = Rules.HAND_NAMES[group.kind]
		entry.score = group.original_score
		entry.breakdown = CatText.breakdown(preview, index)
		entry.cells = group.cells
		entry.direction = group.direction
		entry.kind = group.kind
		entry.fresh = group.fresh and group.scoring
		entries.append(entry)
	for release in preview.releases:
		var entry := Entry.new()
		entry.hand_name = Seals.SEALS[release.seal].name
		entry.score = release.amount
		entry.breakdown = ComboConfig.RELEASE_TEXT
		entry.kind = ComboConfig.RELEASE_KIND
		entries.append(entry)
	return entries
