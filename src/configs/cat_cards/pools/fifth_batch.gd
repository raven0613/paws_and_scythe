extends RefCounted

const Rules = preload("res://src/configs/gameplay/game_rules.gd")

# 第五批貓牌，欄位定義見 cat_catalog.gd。deck 為標準牌庫的張數。
const CARDS = {
	"culling": {
		"name": "淘汰貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "每關第一次挖牌時，永久刪除挖掉的牌。",
		"rules": {"first_dig_deletes": true},
	},
	"sacrifice": {
		"name": "獻祭貓",
		"rarity": "R",
		"stage": "settlement",
		"target": "multiplier",
		"op": "add",
		"value": 0.25,
		"condition": "always",
		"measure": "deletions",
		"text": "本局每永久刪除一張牌，Combo 倍率永久 +{value}。",
	},
	"elite": {
		"name": "精兵貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "multiply",
		"value": 2.0,
		"condition": "thin_deck",
		"measure": "one",
		"text": "整副牌少於 {deck} 張時，總分 x{value}。",
		"deck": Rules.DECK_SIZE,
	},
	"slim": {
		"name": "瘦身貓",
		"rarity": "R",
		"stage": "group",
		"target": "group",
		"op": "add",
		"value": 10.0,
		"condition": "has_groups",
		"measure": "missing_cards",
		"text": "整副牌每比 {deck} 張少 1 張，所有得分牌型分數 +{value}。",
		"deck": Rules.DECK_SIZE,
	},
	"island_lord": {
		"name": "島主貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "scale",
		"value": 0.75,
		"condition": "always",
		"measure": "lone_islands",
		"text": "場上每座只有一組得分牌型的孤島，總分倍率 +{value}。",
	},
}
