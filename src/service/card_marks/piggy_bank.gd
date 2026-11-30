extends RefCounted

# 已去除的撲滿在下一次結算的最後入帳：排在所有倍率之後直接加進總分，不算 Combo 數，也不受牌型的得分資格影響。
# releases 每筆為去除時的牌、印章與釋放的分數；結果的 releases 依去除順序列出，events 在最後依序加上 release 事件。
static func credit(result: Dictionary, releases: Array) -> Dictionary:
	var credited := result.duplicate()
	credited.events = result.events.duplicate()
	credited.releases = []
	for release in releases:
		var before: float = credited.total
		credited.total += release.amount
		credited.events.append({"kind": "release", "source": "", "card": "", "target": "total", "group": -1,
			"op": "add", "amount": release.amount, "before": before, "after": credited.total,
			"index": credited.releases.size(), "seal": release.seal})
		credited.releases.append({"card": release.card, "seal": release.seal, "amount": release.amount})
	return credited

# 本次結算入帳的撲滿釋放總和。
static func released(result: Dictionary) -> float:
	var total := 0.0
	for release in result.releases:
		total += release.amount
	return total
