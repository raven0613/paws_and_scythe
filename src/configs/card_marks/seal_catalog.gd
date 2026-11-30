extends RefCounted

# 印章是牌的觸發與範圍效果，一張牌最多一枚，蓋上新的印章會取代原本的。
# rarity 決定抽中印章時的機率與道具格買價；tag 與 color 為正式素材完成前卡面的標示字與顏色。效果欄位：
# line_bonus：本牌所在橫列的橫向牌型與所在直行的直向牌型的分數倍率加成，同一條線上多枚相加；
# group_bonus：所在牌型的分數倍率加成；high_bonus：本牌為高牌時，本牌高牌分的倍率加成；
# side_bonus 與 sides：sides 方向上相鄰的牌，在參與的每組牌型與高牌保底分的加分；
# repeats：本牌在參與的每組牌型與高牌保底分額外計分的次數，連同本牌材質的效果；
# growth：每次參與得分時本牌增加的永久加分；
# saving：每次結算儲存本次得分的比例，從場上去除時釋放，在下一次結算的最後入帳；
# charges：蓋上印章時的次數；burns 的印章每次在場上結算後減少一次，歸零時燒毀本牌；absorbs 的印章吸收一次減少一次；
# absorbs：放置時吸收上下左右相鄰的牌，分數合計加入本牌的永久加分，全部永久刪除會讓整副牌少於下限時不吸收；
# rings：放牌時可以放在場上的牌外圍幾圈以內的空格，斜角也算；bridge：判定牌型時可以參與或透明；
# conveyor：每次結算後互換上方與下方的牌；anchored：關卡結束時留在場上的原座標，跨到下一關；
# returns：從場上去除時回到手牌，被永久刪除的牌直接離開整副牌。
const SEALS = {
	"train": {"name": "列車", "rarity": "SR", "text": "在場上時，本牌所在橫列的橫向牌型與所在直行的直向牌型分數 ×{multiplier}（多張採加算）。",
		"tag": "車", "color": Color("5fb6d9"), "line_bonus": 0.5},
	"piggy": {"name": "撲滿", "rarity": "R", "text": "在場上時，每次結算儲存本次得分的 {percent}%；從場上去除時釋放，在下一次結算的最後入帳。",
		"tag": "豬", "color": Color("f08fa0"), "saving": 0.1},
	"golden_piggy": {"name": "金撲滿", "rarity": "SSR", "text": "在場上時，每次結算儲存本次得分的 {percent}%；從場上去除時釋放，在下一次結算的最後入帳。",
		"tag": "金", "color": Color("ffd05a"), "saving": 0.3},
	"balance": {"name": "天秤", "rarity": "R", "text": "在場上時，左右相鄰的牌在參與的每組牌型與高牌保底分 +{side} 分。",
		"tag": "秤", "color": Color("9ccf6a"), "side_bonus": 15, "sides": [Vector2i.LEFT, Vector2i.RIGHT]},
	"hourglass": {"name": "沙漏", "rarity": "R", "text": "在場上時，上下相鄰的牌在參與的每組牌型與高牌保底分 +{side} 分。",
		"tag": "漏", "color": Color("d9a35f"), "side_bonus": 15, "sides": [Vector2i.UP, Vector2i.DOWN]},
	"battery": {"name": "電池", "rarity": "SR", "text": "所在牌型分數 ×{multiplier}；本牌為高牌時，本牌的高牌分 ×{high}。在場上經過 {charges} 次結算後過熱燒毀，永久刪除本牌。",
		"tag": "電", "color": Color("f2d24b"), "group_bonus": 2.0, "high_bonus": 2.0, "charges": 2, "burns": true},
	"black_hole": {"name": "黑洞", "rarity": "SSR", "text": "放置時吸收上下左右相鄰的牌，將分數合計加入本牌；被吸收的牌永久刪除。每張只吸收一次。",
		"tag": "洞", "color": Color("5a4a8c"), "charges": 1, "absorbs": true},
	"ring": {"name": "年輪", "rarity": "R", "text": "每次參與得分，本牌永久 +{growth} 分。",
		"tag": "輪", "color": Color("b07a4f"), "growth": 2},
	"shadow": {"name": "影子", "rarity": "SR", "text": "本牌在參與的每組牌型與高牌保底分額外再計分一次，連同本牌材質的效果。",
		"tag": "影", "color": Color("6b6f80"), "repeats": 1},
	"airdrop": {"name": "空降", "rarity": "R", "text": "本牌可以放在場上的牌外圍 {rings} 圈以內的任何空格，不需要與場上的牌相鄰。",
		"tag": "降", "color": Color("7fc4e8"), "rings": 2},
	"bridge": {"name": "橋樑", "rarity": "SR", "text": "在場上時將兩側的牌視為連續：符合條件時照常參與牌型；不符合時視為透明，讓兩側的牌相連，透明時不算張數也不算點數。",
		"tag": "橋", "color": Color("c98f6b"), "bridge": true},
	"conveyor": {"name": "傳送帶", "rarity": "R", "text": "在場上時，每次結算後將上方與下方的牌互換位置；只有一邊有牌時，那張牌移到另一邊的空格。",
		"tag": "帶", "color": Color("8a9bb0"), "conveyor": true},
	"anchor": {"name": "錨", "rarity": "SSR", "text": "本牌跨關留在原座標。",
		"tag": "錨", "color": Color("6c8fb5"), "anchored": true},
	"magnet": {"name": "磁鐵", "rarity": "R", "text": "從場上去除時回到手牌。",
		"tag": "磁", "color": Color("d9655b"), "returns": true},
}

static func summary(id: String) -> String:
	var seal: Dictionary = SEALS[id]
	return seal.text.format({"multiplier": 1 + seal.get("line_bonus", seal.get("group_bonus", 0.0)),
		"high": 1 + seal.get("high_bonus", 0.0), "percent": roundi(seal.get("saving", 0.0) * 100),
		"side": seal.get("side_bonus", 0), "charges": seal.get("charges", 0), "growth": seal.get("growth", 0),
		"rings": seal.get("rings", 0)})
