extends RefCounted

# 材質是牌常駐的身分，一張牌最多一種，換上新的材質會取代原本的。weight 為抽中材質時的權重；
# 帶 rarity 的材質比照該稀有度：抽中材質時以商店 RARITY_WEIGHTS 的比例固定抽中，轉換牌的買價依稀有度。
# tag 與 color 為正式素材完成前卡面的標示字與顏色。效果欄位：
# locked：無法被移動或去除，只有永久刪除能讓本牌離開場上；
# group_bonus：所在每組牌型的分數倍率加成，同組多張相加；
# card_add：本牌在參與的每組牌型與高牌保底分的加分；
# combo_add：本牌參與得分時的 Combo 倍率加成，每次結算一次；
# wild_suit：判定牌型時當作任何花色，交叉時橫向與直向各自判定；
# rank_spread：判定牌型時，點數同時視為原點數與上下 rank_spread 以內的點數，A 與 K 相鄰；
# uncounted：不計入場上容量；free_operation：每次結算第一次挖掉或交換本牌不消耗次數；
# mine 與 mine_cap：每次參與得分累積的金錢與上限，從場上去除時立即獲得；
# coverable：其他牌可以直接疊放在本牌上，被壓住時本牌不在場上；traces：可以打到場上的牌上複製點數與花色後回到手牌，出牌張數維持原狀；
# double_seal：可以同時蓋兩枚不同的印章。
const MATERIALS = {
	"chain": {"name": "鎖鏈", "text": "無法被移動或去除，只有永久刪除能讓它離開場上；所在牌型分數 ×{multiplier}（多張採加算）。",
		"weight": 1, "tag": "鎖", "color": Color("8fa3bf"), "locked": true, "group_bonus": 0.5},
	"paw": {"name": "貓掌", "text": "判定牌型時當作任何花色；交叉時橫向與直向各自判定。",
		"weight": 1, "tag": "掌", "color": Color("f2a7c3"), "wild_suit": true},
	"psychedelic": {"name": "迷幻", "text": "判定牌型時，點數同時視為原點數與 ±{spread}。",
		"weight": 1, "tag": "幻", "color": Color("a184f0"), "rank_spread": 1},
	"box": {"name": "紙箱", "text": "不計入場上容量；每次結算第一次挖掉或交換本牌不消耗次數。",
		"weight": 1, "tag": "箱", "color": Color("c8955a"), "uncounted": true, "free_operation": true},
	"frame": {"name": "外框", "text": "本牌在參與的每組牌型與高牌保底分 +{add} 分。",
		"weight": 1, "tag": "框", "color": Color("e0b04f"), "card_add": 30},
	"neon": {"name": "霓虹框", "text": "本牌參與得分時，Combo 倍率 +{combo}；每次結算一次。",
		"weight": 1, "tag": "虹", "color": Color("4fe0c8"), "combo_add": 0.75},
	"gold": {"name": "金礦", "text": "每次參與得分，本牌累積 ${mine}，最多 ${cap}；從場上去除時立即獲得累積的金錢。",
		"weight": 1, "tag": "礦", "color": Color("e8c547"), "mine": 1, "mine_cap": 4},
	"ghost": {"name": "幽靈", "text": "其他牌可以直接疊放在本牌上；被壓住時本牌不在場上，上方的牌離開後浮上來繼續生效。",
		"weight": 1, "tag": "靈", "color": Color("b8c4e0"), "coverable": true},
	"tracing": {"name": "描圖紙", "text": "可以點選或拖曳到場上的一張牌上，複製那張牌的點數與花色後回到手牌；出牌張數維持原狀。",
		"weight": 1, "tag": "描", "color": Color("d8e6c0"), "traces": true},
	"double": {"name": "雙印章凹槽", "text": "本牌可以同時蓋上兩枚不同的印章；蓋滿時再蓋新的印章，取代較早蓋上的一枚。",
		"weight": 1, "rarity": "SSR", "tag": "雙", "color": Color("d98ad0"), "double_seal": true},
}

static func summary(id: String) -> String:
	var material: Dictionary = MATERIALS[id]
	return material.text.format({"multiplier": 1 + material.get("group_bonus", 0.0), "spread": material.get("rank_spread", 0),
		"add": material.get("card_add", 0), "combo": material.get("combo_add", 0.0),
		"mine": material.get("mine", 0), "cap": material.get("mine_cap", 0)})
