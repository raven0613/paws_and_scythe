extends SceneTree

const Motion = preload("res://src/configs/treats/treat_motion_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Plan = preload("res://src/service/treats/bite_plan.gd")
const SIZE = Vector2i(30, 24)
const BITE_COUNTS = [1, 2, 3, 5, 8]
var failures := 0

func _init() -> void:
	for count in BITE_COUNTS:
		for sample in Rules.TEST_SAMPLES:
			_test_bites(count, Rules.TEST_SEED + sample)
	_test_randomness()
	_test_times()
	print("Bite plan: %d failures" % failures)
	quit(1 if failures else 0)

func _test_bites(count: int, seed_value: int) -> void:
	var pixels := _pixels()
	var bites: Array = Plan.build(pixels, count, Motion.BITE_AMOUNT_JITTER, Motion.BITE_TOP_RANGE, _rng(seed_value))
	_check(bites.size() == count, "The treat is gone after the configured number of bites")
	var eaten := {}
	for index in bites.size():
		var bite: Dictionary = bites[index]
		_check(not bite.pixels.is_empty(), "Every bite takes something")
		_check_top(bite.center, pixels.filter(func(pixel): return not eaten.has(pixel)))
		var radius := 0
		for pixel in bite.pixels:
			_check(not eaten.has(pixel), "Each pixel is eaten once")
			eaten[pixel] = true
			radius = maxi(radius, (pixel - bite.center).length_squared())
		for pixel in pixels:
			if not eaten.has(pixel):
				_check((pixel - bite.center).length_squared() >= radius, "The notch edge is an arc around the bite center")
		_check(bite.pixels.has(bite.center), "Bites start on the remaining shape")
	_check(eaten.size() == pixels.size(), "Bites add up to the whole treat")
	var average := pixels.size() / float(count)
	var spread := (1.0 + Motion.BITE_AMOUNT_JITTER) / (1.0 - Motion.BITE_AMOUNT_JITTER)
	for bite in bites:
		_check(bite.pixels.size() <= average * spread + 1 and bite.pixels.size() >= average / spread - 1, "Bite amounts stay within the configured variation")

# 圓心位於剩餘圖案的上緣輪廓，且在最上方 BITE_TOP_RANGE 的高度內。
func _check_top(center: Vector2i, remaining: Array) -> void:
	var rows: Array = remaining.map(func(pixel): return pixel.y)
	var limit: float = rows.min() + (rows.max() - rows.min()) * Motion.BITE_TOP_RANGE
	_check(center.y <= limit, "Bites start from the top of what is left")
	_check(not remaining.any(func(pixel): return pixel.x == center.x and pixel.y < center.y), "Bites start on the upper outline")

func _test_randomness() -> void:
	var pixels := _pixels()
	var amounts := {}
	var centers := {}
	for sample in Rules.TEST_SAMPLES:
		var bites: Array = Plan.build(pixels, Motion.BITE_COUNT, Motion.BITE_AMOUNT_JITTER, Motion.BITE_TOP_RANGE, _rng(Rules.TEST_SEED + sample))
		amounts[bites[0].pixels.size()] = true
		centers[bites[0].center] = true
	_check(amounts.size() > 1 and centers.size() > 1, "Bite amount and position vary between uses")
	var first: Array = Plan.build(pixels, Motion.BITE_COUNT, Motion.BITE_AMOUNT_JITTER, Motion.BITE_TOP_RANGE, _rng(Rules.TEST_SEED))
	var second: Array = Plan.build(pixels, Motion.BITE_COUNT, Motion.BITE_AMOUNT_JITTER, Motion.BITE_TOP_RANGE, _rng(Rules.TEST_SEED))
	_check(first == second, "Bites are reproducible from the seed")

func _test_times() -> void:
	for count in BITE_COUNTS:
		var interval: float = Motion.DURATION / count
		for index in count:
			_check(is_equal_approx(Plan.time(index, count, Motion.DURATION), interval * (index + 1)), "Bites are evenly spaced")
		_check(is_equal_approx(Plan.time(count - 1, count, Motion.DURATION), Motion.DURATION), "The last bite lands on the total duration")

# 兩個分離的橢圓，涵蓋多塊圖案的點心。
func _pixels() -> Array:
	var pixels: Array = []
	for y in SIZE.y:
		for x in SIZE.x:
			var left := Vector2(x - SIZE.x * 0.25, y - SIZE.y * 0.5)
			var right := Vector2(x - SIZE.x * 0.8, y - SIZE.y * 0.4)
			if left.length() < SIZE.x * 0.22 or right.length() < SIZE.x * 0.16:
				pixels.append(Vector2i(x, y))
	return pixels

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
