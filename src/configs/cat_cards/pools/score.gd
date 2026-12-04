extends RefCounted

# 分數類貓牌：直接放大總分，代價為次數或存續。欄位定義見 cat_catalog.gd。
const CARDS = {
	"nine_lives": {
		"name": "九命貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "multiply",
		"value": 4.0,
		"condition": "always",
		"measure": "one",
		"text": "總分 x{value}；每次結算後少一條命，{charges} 條命用完時消失。",
		"rules": {"charges": 9, "charge_use": "settlement"},
	},
}
