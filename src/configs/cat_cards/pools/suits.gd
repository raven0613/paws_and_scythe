extends RefCounted

# 花色類貓牌：依牌型內的花色與顏色提供加成。欄位定義見 cat_catalog.gd。
const CARDS = {
	"suited": {
		"name": "同花貓",
		"rarity": "R",
		"stage": "group",
		"target": "group",
		"op": "multiply",
		"value": 1.5,
		"condition": "same_suit",
		"measure": "one",
		"text": "牌型內全部同花色時，該組分數 x{value}。",
	},
	"alternating": {
		"name": "紅黑貓",
		"rarity": "R",
		"stage": "group",
		"target": "group",
		"op": "multiply",
		"value": 2.0,
		"condition": "alternating",
		"measure": "one",
		"text": "照順序紅黑交替排列的牌型，分數 x{value}。",
	},
	"checker": {
		"name": "棋盤貓",
		"rarity": "R",
		"stage": "rule",
		"text": "過關時，場上沒有同顏色的牌上下左右相鄰，金錢 +{checker}；貓掌當作任一顏色。",
		"rules": {"checker": 3},
	},
}
