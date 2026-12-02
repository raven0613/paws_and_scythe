extends RefCounted

# 第七批貓牌，欄位定義見 cat_catalog.gd。高牌保底分的倍率在高牌保底分計入後、各組入帳前作用。
const CARDS = {
	"stray": {
		"name": "流浪貓",
		"rarity": "R",
		"stage": "rule",
		"text": "場上未參與任何牌型的牌，每次結算都觸發一次高牌保底分。",
		"rules": {"strays_high": true},
	},
	"scattered": {
		"name": "散兵貓",
		"rarity": "SR",
		"stage": "high",
		"target": "subtotal",
		"op": "scale",
		"value": 0.25,
		"condition": "always",
		"measure": "strays",
		"text": "場上每有一張未參與任何牌型的牌，高牌保底分的倍率 +{value}。",
	},
}
