extends RefCounted

# 產生類貓牌：產生新的牌、為牌加上材質或產生貓點心，產生的牌與材質永久加入牌庫。欄位定義見 cat_catalog.gd。
const CARDS = {
	"gatekeeper": {
		"name": "門神貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "每關開始時在起始格放一張新的印章牌，算開局預放的牌，印章依稀有度抽出；起始格有錨牌時無法放下。新的牌永久加入牌庫。",
		"rules": {"gate": true},
	},
	"artisan": {
		"name": "工匠貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "每關開始時在手牌加入一張新的材質牌，材質依抽卡機的機率抽出，算在手牌上限內。新的牌永久加入牌庫。",
		"rules": {"craft": true},
	},
	"gilder": {
		"name": "鍍金貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "過關時，從沒有材質的單張孤島牌中隨機選一張，加上本關的材質；材質依抽卡機的機率抽出，排除前兩關抽過的。",
		"rules": {"gild": true},
	},
	"chef": {
		"name": "廚師貓",
		"rarity": "SR",
		"stage": "rule",
		"text": "過關時，產生本關得分次數最多的牌型的貓點心，同樣多時取階級高的；轉換牌區已滿時直接吃掉。",
		"rules": {"cook": true},
	},
}
