extends RefCounted

# 依整數權重從 weights 的 key 中抽出一個，抽中機率為該項權重除以總和。
static func pick(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var keys := weights.keys()
	var total := 0
	for key in keys:
		total += weights[key]
	var rest := rng.randi_range(1, total)
	var index := -1
	while rest > 0:
		index += 1
		rest -= weights[keys[index]]
	return keys[index]
