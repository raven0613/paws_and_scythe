extends RefCounted

# 將點心的不透明像素分成 count 口，由上往下咬：每口從剩餘圖案的上緣輪廓隨機取一個像素為圓心，
# 取走距離圓心最近的一份像素，缺口邊緣為圓弧；各口合計為整個點心。
static func build(pixels: Array, count: int, jitter: float, top_range: float, rng: RandomNumberGenerator) -> Array:
	var remaining := pixels
	var bites: Array = []
	for amount in _amounts(pixels.size(), count, jitter, rng):
		var edge := _top_edge(remaining, top_range)
		var center: Vector2i = edge[rng.randi_range(0, edge.size() - 1)]
		var ordered := _by_distance(remaining, center)
		bites.append({"center": center, "pixels": ordered.slice(0, amount)})
		remaining = ordered.slice(amount)
	return bites

# 每口間隔相同，最後一口落在 duration。
static func time(index: int, count: int, duration: float) -> float:
	return duration * (index + 1) / count

# 依各口權重將 total 分成 count 份，權重在 1 上下浮動 jitter。
static func _amounts(total: int, count: int, jitter: float, rng: RandomNumberGenerator) -> Array:
	var weights: Array = []
	var sum := 0.0
	for index in count:
		weights.append(rng.randf_range(1.0 - jitter, 1.0 + jitter))
		sum += weights[index]
	var amounts: Array = []
	var reached := 0.0
	var taken := 0
	for weight in weights:
		reached += weight
		var through := roundi(total * reached / sum)
		amounts.append(through - taken)
		taken = through
	return amounts

# 每一直行最上方的像素中，位於圖案最上方 top_range 高度比例內的部分。
static func _top_edge(pixels: Array, top_range: float) -> Array:
	var columns := {}
	var top: int = pixels[0].y
	var bottom: int = pixels[0].y
	for pixel in pixels:
		top = mini(top, pixel.y)
		bottom = maxi(bottom, pixel.y)
		if not columns.has(pixel.x) or pixel.y < columns[pixel.x].y:
			columns[pixel.x] = pixel
	var limit := top + (bottom - top) * top_range
	return columns.values().filter(func(pixel: Vector2i): return pixel.y <= limit)

# 距離平方與索引合併成整數鍵，以原生排序由近到遠排列。
static func _by_distance(pixels: Array, center: Vector2i) -> Array:
	var count := pixels.size()
	var keys := PackedInt64Array()
	for index in count:
		keys.append((pixels[index] - center).length_squared() * count + index)
	keys.sort()
	return Array(keys).map(func(key: int): return pixels[key % count])
