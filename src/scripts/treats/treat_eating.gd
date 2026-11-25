extends Node2D

const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Config = preload("res://src/configs/treats/treat_motion_config.gd")
const Plan = preload("res://src/service/treats/bite_plan.gd")
const Shake = preload("res://src/service/motion/shake_motion.gd")
const HoverPop = preload("res://src/scripts/motion/hover_pop.gd")

var _visual: Control
var _artwork: Sprite2D
var _image: Image
var _texture: ImageTexture
var _rng := RandomNumberGenerator.new()
var _lift := 0.0
var _squash := Vector2.ONE
var _offset := Vector2.ZERO
var _tilt := 0.0
var _squash_tween: Tween
var _shake_tween: Tween

func _ready() -> void:
	_rng.randomize()
	set_process(false)

# 點心抬起放大後依咬痕計畫逐口消失，加分數字與最後一口同時完成，文字停留後收起。
func play(visual: Control, artwork: Sprite2D, shadow: Sprite2D, id: String) -> void:
	_visual = visual
	_artwork = artwork
	_image = artwork.texture.get_image().duplicate()
	_texture = ImageTexture.create_from_image(_image)
	artwork.texture = _texture
	shadow.texture = _texture
	var bites := Plan.build(_opaque_pixels(), Config.BITE_COUNT, Config.BITE_AMOUNT_JITTER, Config.BITE_TOP_RANGE, _rng)
	for index in bites.size():
		create_tween().tween_callback(_bite.bind(bites, index)).set_delay(Plan.time(index, bites.size(), Config.DURATION))
	$gain.position = Vector2(visual.size.x / 2, -Config.GAIN_OFFSET)
	$gain.begin(Catalog.gain_prefix(id), Catalog.TREATS[id].upgrade)
	_raise()
	set_process(true)
	var timeline := create_tween()
	timeline.tween_method($gain.count_progress, 0.0, 1.0, Config.DURATION)
	timeline.tween_interval(Config.GAIN_HOLD)
	await timeline.finished
	await $gain.leave().finished
	set_process(false)
	HoverPop.rest(visual)

func _process(_delta: float) -> void:
	_visual.position = Vector2.UP * Config.LIFT_HEIGHT * _lift + _offset
	_visual.scale = _squash * lerpf(1.0, Config.LIFT_SCALE, _lift)
	_visual.rotation = _tilt

# 先壓扁蓄力，再彈起放大。
func _raise() -> void:
	_lift = 0.0
	_squash = Vector2.ONE
	_offset = Vector2.ZERO
	_tilt = 0.0
	_squash_tween = create_tween()
	_squash_tween.tween_property(self, "_squash", Config.READY_SQUASH, Config.READY_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(self, "_squash", Vector2.ONE, Config.SQUASH_RECOVER).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(self, "_lift", 1.0, Config.LIFT_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(Config.READY_DURATION)

# 咬痕立即消失並往上噴出碎屑，剩餘的點心往下頓、壓扁並快速震動，力道逐口增加。
func _bite(bites: Array, index: int) -> void:
	var bite: Dictionary = bites[index]
	var last := index == bites.size() - 1
	var strength := 1.0 + Config.STRENGTH_STEP * index
	_spray(bite.pixels, roundi(Config.CRUMB_COUNT * (Config.CRUMB_FINAL_RATIO if last else 1.0)))
	for pixel in bite.pixels:
		_image.set_pixelv(pixel, Color.TRANSPARENT)
	_texture.update(_image)
	$gain.bite(last)
	if last:
		_spray_sparks()
	_kill(_shake_tween)
	_shake_tween = create_tween()
	_shake_tween.tween_method(_shake.bind(Vector2.DOWN * Config.RECOIL * strength, strength), 0.0, 1.0, Config.SHAKE_DURATION)
	_kill(_squash_tween)
	_squash = Vector2.ONE + (Config.BITE_SQUASH - Vector2.ONE) * strength
	_squash_tween = create_tween()
	_squash_tween.tween_property(self, "_squash", Vector2.ONE, Config.SQUASH_RECOVER).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _shake(progress: float, recoil: Vector2, strength: float) -> void:
	var pose := Shake.pose(progress, Config.SHAKE_OFFSET * strength, Config.SHAKE_TILT * strength, Config.SHAKE_CYCLES, Config.SHAKE_VERTICAL_CYCLES, Config.SHAKE_DECAY)
	_offset = recoil * pose.decay + pose.position
	_tilt = pose.rotation

# 碎屑的位置與顏色取自被咬掉的像素，跟著點心當下的姿態。
func _spray(pixels: Array, count: int) -> void:
	var pose := _visual.get_transform()
	var sources: Array = []
	for index in count:
		var pixel: Vector2i = pixels[_rng.randi() % pixels.size()]
		sources.append({"point": pose * (_artwork.position + Vector2(pixel) + Vector2.ONE / 2), "direction": Vector2.UP, "color": _image.get_pixelv(pixel)})
	$crumbs.burst(sources)

# 從加分文字的範圍往四周噴出同色方形像素。
func _spray_sparks() -> void:
	var rect: Rect2 = $gain.text_rect()
	var sources: Array = []
	for index in Config.GAIN_SPARK_COUNT:
		var point := rect.position + rect.size * Vector2(_rng.randf(), _rng.randf())
		sources.append({"point": point, "direction": rect.get_center().direction_to(point), "color": Config.GAIN_COLOR})
	$crumbs.burst(sources)

func _opaque_pixels() -> Array:
	var pixels: Array = []
	for y in _image.get_height():
		for x in _image.get_width():
			if _image.get_pixel(x, y).a > 0.0:
				pixels.append(Vector2i(x, y))
	return pixels

static func _kill(tween: Tween) -> void:
	if tween:
		tween.kill()
