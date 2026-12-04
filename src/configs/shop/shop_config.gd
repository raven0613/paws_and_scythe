extends RefCounted

# 商店三區的格數；卡包區目前呈現空格。
const CAT_SLOTS = 2
const ITEM_SLOTS = 2
const PACK_SLOTS = 2
# 重骰只刷新貓牌區；每次進入商店從 REROLL_BASE 起算，每重骰一次增加 REROLL_STEP。
const REROLL_BASE = 2
const REROLL_STEP = 1
# 每格獨立依權重抽稀有度；抽中的稀有度沒有可上架的貓牌時，依 RARITY_ORDER 先往低稀有度、再往高稀有度遞補。
const RARITY_ORDER = ["R", "SR", "SSR"]
const RARITY_WEIGHTS = {"R": 70, "SR": 25, "SSR": 5}
# 道具區每格獨立依 ITEM_WEIGHTS 抽出類別，再依該類別的品項權重抽出一項，同次商店的品項各異；
# 轉換牌的材質與印章各合成一項，權重與抽法見 convert_catalog.gd。
# 抽中的類別沒有可上架的品項時該格留空，各類別的出現率因此只取決於自己的權重。
const ITEM_WEIGHTS = {"convert": 70, "treat": 30}
# 抽卡機每抽一次的固定價格，材質與印章相同；抽到的轉換牌放進轉換牌區。
const GACHA_PRICE = 4
const GACHA_FAMILIES = ["material", "seal"]
# 道具賣價依類別，買價依每個品項各自設定。
const ITEM_SELL_PRICES = {"treat": 1, "convert": 1}
# 貓牌賣價依稀有度；買價依每張貓牌各自設定。
const SELL_PRICES = {"R": 2, "SR": 4, "SSR": 6}
const CAT_PRICES = {
	"peace": 5,
	"matching": 6,
	"crossing": 6,
	"combo": 6,
	"solo": 8,
	"copy": 13,
	"pairs": 6,
	"variety": 5,
	"alternating": 6,
	"growth": 6,
	"small": 9,
	"unique": 9,
	"suited": 5,
	"long": 5,
	"reserve": 5,
	"discarding": 5,
	"frugal": 5,
	"champion": 8,
	"strays": 5,
	"hollow": 9,
	"islands": 8,
	"compact": 9,
	"single_length": 13,
	"sixfold": 8,
	"straights": 5,
	"flushes": 5,
	"houses": 5,
	"quads": 5,
	"consecutive": 5,
	"bunk": 13,
	"two_pairs": 5,
	"trips": 5,
	"straight_flushes": 5,
	"chain": 6,
	"snowball": 8,
	"culling": 8,
	"sacrifice": 6,
	"elite": 8,
	"slim": 5,
	"island_lord": 8,
	"old_tree": 9,
	"steadfast": 5,
	"rooted": 5,
	"locksmith": 6,
	"late_bloomer": 8,
	"handy": 6,
	"demolition": 9,
	"seasoned": 6,
	"shifter": 6,
	"stray": 5,
	"scattered": 8,
	"hot_blood": 6,
	"collector": 9,
	"double_take": 8,
	"nesting": 6,
	"crossroad": 9,
	"scavenger": 5,
	"hermit": 8,
	"blank_space": 13,
	"ready_made": 5,
	"save_point": 14,
	"unhurried": 6,
	"crowded": 8,
	"sparse": 8,
	"impatient": 9,
	"nine_lives": 8,
	"stamper": 8,
	"taster": 5,
	"glutton": 8,
	"bounty": 5,
	"regular": 5,
	"miser": 8,
	"checker": 5,
	"stretch": 5,
	"weaver": 5,
	"treasure_dig": 5,
	"punctual": 5,
	"miner": 8,
	"outlier": 8,
	"sprawl": 12,
	"diligent": 6,
	"many_hands": 6,
	"extension": 5,
	"keen_eye": 5,
	"gatekeeper": 9,
	"artisan": 9,
	"gilder": 8,
	"chef": 9,
}
