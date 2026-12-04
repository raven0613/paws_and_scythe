extends RefCounted

# 轉換牌、貓點心、材質與印章互動類貓牌：依場上的印章與吃過的貓點心提供加成，或提高金礦兌現的金錢。欄位定義見 cat_catalog.gd。
const CARDS = {
	"stamper": {
		"name": "蓋章貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "scale",
		"value": 0.25,
		"condition": "always",
		"measure": "sealed_cards",
		"text": "場上每張蓋有印章的牌，總分倍率 +{value}；雙印章的牌算一張。",
	},
	"taster": {
		"name": "嘗鮮貓",
		"rarity": "R",
		"stage": "settlement",
		"target": "multiplier",
		"op": "add",
		"value": 0.5,
		"condition": "always",
		"measure": "treat_kinds",
		"text": "本局每吃過一種不同的貓點心，Combo 倍率 +{value}。",
	},
	"glutton": {
		"name": "貪吃貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "scale",
		"value": 0.25,
		"condition": "always",
		"measure": "treats_eaten",
		"text": "本局每吃過一個貓點心，總分倍率 +{value}。",
	},
	"miner": {
		"name": "礦工貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "金礦兌現的金錢 x{mine_rate}；過關時場上還沒去除的金礦自動兌現。",
		"rules": {"mine_rate": 2},
	},
}
