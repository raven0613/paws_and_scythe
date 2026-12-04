extends RefCounted

# 商店類貓牌：依持有的金錢提供加成。欄位定義見 cat_catalog.gd。
const CARDS = {
	"miser": {
		"name": "守財貓",
		"rarity": "SR",
		"stage": "final",
		"target": "total",
		"op": "scale",
		"value": 0.2,
		"step": 5,
		"condition": "always",
		"measure": "savings",
		"text": "結算開始時每持有 ${step}，總分倍率 +{value}。",
	},
}
