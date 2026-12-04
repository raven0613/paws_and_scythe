extends RefCounted

# Combo 清單依可用高度壓縮列距：自然排列的總高 content 超過 limit 時，各條頂端的位置等比例縮小，
# 最後一條的底部貼齊 limit，條與條依序重疊；沒有超過時維持原本的列距。last_height 為最後一條的高度，回傳位置的縮放比例。
static func squeeze(content: float, last_height: float, limit: float) -> float:
	if content <= limit or content <= last_height:
		return 1.0
	return maxf(0.0, (limit - last_height) / (content - last_height))
