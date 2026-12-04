extends RefCounted

# 數字類貓牌：依牌型內的點數提供加成。欄位定義見 cat_catalog.gd。
const CARDS = {
	"matching": {
		"name": "同點貓",
		"rarity": "R",
		"stage": "group",
		"target": "group",
		"op": "add",
		"value": 15.0,
		"condition": "same_rank",
		"measure": "cards",
		"badge_unit": true,
		"text": "牌型內點數全部相同時，每張牌讓該組分數 +{value}。",
	},
	"consecutive": {
		"name": "排排貓",
		"rarity": "R",
		"stage": "group",
		"target": "group",
		"op": "add",
		"value": 30.0,
		"condition": "has_groups",
		"measure": "consecutive",
		"badge_unit": true,
		"text": "每組得分牌型內，相同數字連續排列時，第二張開始每多一張，該組分數 +{value}。",
	},
}
