extends RefCounted

# 貓牌互動類貓牌：調整或複製其他貓牌。欄位定義見 cat_catalog.gd。
const CARDS = {
	"bunk": {
		"name": "上下舖",
		"rarity": "SSR",
		"stage": "rule",
		"text": "上排的貓牌效益加倍；下排的貓牌效益減半，本牌不受影響。效益為貓牌提供的加分與倍率數值。",
		"rules": {"row_potency": {"upper": 2.0, "lower": 0.5}},
	},
	"copy": {
		"name": "Copy Cat",
		"rarity": "SSR",
		"stage": "rule",
		"text": "每一關開始時變成上一張貓牌。",
		"rules": {"copy": "previous"},
	},
}
