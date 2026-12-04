extends Node

# 放牌、交換、挖牌、棄牌、刪除、撤銷與永久加分的卡牌動作。每張牌開始動作前送出 taking，讓其他演出先交回這張牌；
# 從開始動作到交回原容器排版，moving 為真。動作期間的圖層見 _capture：經過牌庫或手牌的飛行與去除到棄牌堆的下落蓋在介面上，
# 只在場上移動的牌留在盤面的圖層，位於介面之下。
signal taking(card: Control)

const Config = preload("res://src/configs/playing_card/action_animation_config.gd")
const FlightConfig = preload("res://src/configs/playing_card/flight_animation_config.gd")
const Flight = preload("res://src/scripts/playing_card/flight/card_flight.gd")
const Math = preload("res://src/service/playing_card/flight_math.gd")
const DigMotion = preload("res://src/service/playing_card/dig_motion.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")
const PopConfig = preload("res://src/configs/score/card_pop_config.gd")
const CardPops = preload("res://src/scripts/score/card_pops.gd")
var _gains := CardPops.new(PopConfig.BONUS_TEXT_COLOR, PopConfig.BONUS_OUTLINE_COLOR)
# 被去除的牌的拋物線，以遊戲牌為 key：彈出的方向 side、時間 duration，以及是否蓋在介面上 over_ui，撤銷時沿用。
var _dig_paths: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _moving: Dictionary = {}

func _ready() -> void:
	_rng.randomize()

# 永久加分的 +N 畫在 canvas 上，與高牌保底分的 +N 同一圖層。
func setup(canvas: Control) -> void:
	canvas.add_child(_gains)

func clear_paths() -> void:
	_dig_paths.clear()

func moving(card: Control) -> bool:
	return _moving.has(card)

# 出牌、撤銷出牌與回到手牌的飛行，蓋在介面上。
func play_place(card: Control, destination: Transform2D, undo := false) -> void:
	await _fly(card, destination, undo, true)

# 只在場上移動的牌，例如傳送帶與貓跳台，以放牌的飛行飛到 destination，留在盤面的圖層。
func play_move(card: Control, destination: Transform2D) -> void:
	await _fly(card, destination, false, false)

func _fly(card: Control, destination: Transform2D, undo: bool, over_ui: bool) -> void:
	var pose := _capture(card, over_ui)
	var target := _local(card, destination)
	var duration: float = Config.UNDO_PLACE_DURATION if undo else Config.PLACE_FLIGHT_DURATION
	var enabled: bool = FlightConfig.UNDO_PLACE_ENABLED if undo else FlightConfig.PLACE_ENABLED
	var landing: Dictionary = FlightConfig.LIGHT_LANDING if undo else FlightConfig.PLACE_LANDING
	var flight := Flight.new(card, duration, enabled, landing)
	var timeline := create_tween().set_parallel()
	var move := _place_progress.bind(card, pose, target.position, target.scale, target.rotation, flight)
	timeline.tween_method(move, 0.0, 1.0, duration)
	flight.land(timeline, duration)
	await timeline.finished
	flight.finish()
	# 控制器在同一幀移交原卡牌，由目標容器排版。
	_restore(card, pose)

# 拖曳放開後從放開時的高度 lift 與擺動角度 tilt 接續：落入待放格時加速拍下並播放放牌落地回彈，
# returning 為飛回手牌槽位並播放輕量回彈。第一幀在呼叫當下套用，與拖曳最後的姿態無縫銜接。
func play_drop(card: Control, destination: Transform2D, lift: float, tilt: float, returning := false) -> void:
	var pose := _capture(card, true)
	var target := _local(card, destination)
	var duration: float = Config.DRAG_RETURN_DURATION if returning else Config.DROP_DURATION
	var landing: Dictionary = FlightConfig.LIGHT_LANDING if returning else FlightConfig.PLACE_LANDING
	var flight := Flight.new(card, duration, FlightConfig.DROP_ENABLED, landing)
	var move := _drop_progress.bind(card, pose, target.position, target.scale, target.rotation, lift, tilt, flight)
	move.call(0.0)
	var timeline := create_tween().set_parallel()
	timeline.tween_method(move, 0.0, 1.0, duration)
	flight.land(timeline, duration)
	await timeline.finished
	flight.finish()
	_restore(card, pose)

# 描圖是一段連續的動作：描圖紙以放牌的飛行到達 destination 的牌上，拖曳放開時 release 提供放開的高度 lift 與角度 tilt，
# 改由放開的姿態以落牌的動作拍下；觸到的瞬間呼叫 touched 換上牌面並播放放牌的落地回彈，再從目標牌上以撤銷出牌的飛行回到手牌槽位 slot。
func play_trace(card: Control, destination: Transform2D, slot: Transform2D, touched: Callable, release := {}) -> void:
	var pose := _capture(card, true)
	var target := _local(card, destination)
	var dropped := not release.is_empty()
	var duration: float = Config.DROP_DURATION if dropped else Config.PLACE_FLIGHT_DURATION
	var enabled: bool = FlightConfig.DROP_ENABLED if dropped else FlightConfig.PLACE_ENABLED
	var flight := Flight.new(card, duration, enabled, FlightConfig.PLACE_LANDING)
	var move: Callable
	if dropped:
		move = _drop_progress.bind(card, pose, target.position, target.scale, target.rotation, release.lift, release.tilt, flight)
		move.call(0.0)
	else:
		move = _place_progress.bind(card, pose, target.position, target.scale, target.rotation, flight)
	var timeline := create_tween().set_parallel()
	timeline.tween_method(move, 0.0, 1.0, duration)
	timeline.tween_callback(touched).set_delay(duration)
	flight.land(timeline, duration)
	await timeline.finished
	flight.finish()
	var touch := {"position": card.position, "rotation": card.rotation, "scale": card.scale}
	var home := _local(card, slot)
	var back := Flight.new(card, Config.UNDO_PLACE_DURATION, FlightConfig.UNDO_PLACE_ENABLED, FlightConfig.LIGHT_LANDING)
	timeline = create_tween().set_parallel()
	timeline.tween_method(_place_progress.bind(card, touch, home.position, home.scale, home.rotation, back), 0.0, 1.0, Config.UNDO_PLACE_DURATION)
	back.land(timeline, Config.UNDO_PLACE_DURATION)
	await timeline.finished
	back.finish()
	_restore(card, pose)

func play_swap(first: Control, second: Control, undo := false) -> void:
	var first_pose := _capture(first, false)
	var second_pose := _capture(second, false)
	var enabled: bool = FlightConfig.UNDO_SWAP_ENABLED if undo else FlightConfig.SWAP_ENABLED
	var duration: float = Config.UNDO_SWAP_DURATION if undo else Config.SWAP_DURATION
	var first_flight := Flight.new(first, duration, enabled, FlightConfig.LIGHT_LANDING)
	var second_flight := Flight.new(second, duration, enabled, FlightConfig.LIGHT_LANDING)
	first.z_index += 1
	var timeline := create_tween().set_parallel()
	var move := _swap_progress.bind(first, second, first_pose.position, second_pose.position,
		-1.0 if undo else 1.0, first_flight, second_flight)
	timeline.tween_method(move, 0.0, 1.0, duration)
	first_flight.land(timeline, duration)
	second_flight.land(timeline, duration)
	await timeline.finished
	first_flight.finish()
	second_flight.finish()
	_restore(first, first_pose)
	_restore(second, second_pose)

# 挖牌與炸藥包把牌去除到棄牌堆：牌抖動後彈出並往下掉，蓋在介面上。
func play_dig(card: Control) -> void:
	await _eject(card, true)

func _eject(card: Control, over_ui: bool) -> void:
	var pose := _capture(card, over_ui)
	var side := -1.0 if _rng.randi_range(0, 1) == 0 else 1.0
	var duration := _dig_duration(card, pose.position, side)
	_dig_paths[card.card] = {"side": side, "duration": duration, "over_ui": over_ui}
	var timeline := create_tween().set_speed_scale(Config.DIG_SPEED)
	timeline.tween_method(_shake_progress.bind(card, pose.position), 0.0, 1.0, Config.DIG_SHAKE_DURATION)
	timeline.tween_method(_dig_progress.bind(card, pose.position, side, duration), 0.0, 1.0, duration / Config.DIG_EJECT_SPEED)
	await timeline.finished
	card.hide()
	_restore(card, pose)

# 撤銷去除的牌沿原拋物線從畫面下方飛回原格，沿用去除時的圖層：挖牌蓋在介面上飛回，黑洞吸收的牌從介面後方回來。
func play_undo_dig(card: Control) -> void:
	var path: Dictionary = _dig_paths[card.card]
	_dig_paths.erase(card.card)
	var pose := _capture(card, path.over_ui)
	# 鏡頭可在兩次操作之間移動；沿同一拋物線延伸起點至目前畫面下方。
	var parent_transform: Transform2D = card.get_parent().get_global_transform_with_canvas()
	var bottom := parent_transform.affine_inverse() * Vector2(0.0, card.get_viewport_rect().end.y)
	var top_at_origin: float = pose.position.y + card.pivot_offset.y - card.size.length() / 2.0
	var distance: float = bottom.y + Config.DIG_EXIT_MARGIN - top_at_origin
	var start := maxf(1.0, DigMotion.time_to_drop(maxf(distance, 0.0), card.size.y) / path.duration)
	_dig_progress(start, card, pose.position, path.side, path.duration)
	card.show()
	var duration: float = path.duration * start / Config.DIG_EJECT_SPEED / Config.DIG_SPEED / Config.UNDO_DIG_SPEED
	var flight := Flight.new(card, duration, FlightConfig.UNDO_DIG_ENABLED, FlightConfig.LIGHT_LANDING)
	var timeline := create_tween().set_parallel()
	timeline.tween_method(_undo_dig_progress.bind(card, pose.position, path, start, flight), 0.0, 1.0, duration)
	flight.land(timeline, duration)
	await timeline.finished
	flight.finish()
	_restore(card, pose)

# 黑洞吸收的牌是永久刪除：同時沿挖牌的拋物線退場，留在盤面的圖層，從介面後方掉出畫面，全部離開畫面後返回。
func play_blast(cards: Array) -> void:
	await play_together(cards.map(func(card: Control): return _eject.bind(card, false)))

# 同時播放多段演出，最後一段完成的同一幀返回；每次呼叫各自計數，全部演出當下就完成時直接返回。
func play_together(motions: Array) -> void:
	var together := Together.new(motions.size())
	for motion in motions:
		_then(motion, together.done)
	if together.pending > 0:
		await together.finished

func _then(motion: Callable, done: Callable) -> void:
	await motion.call()
	done.call()

# 一次 play_together 的剩餘演出數，最後一段完成時送出 finished。
class Together extends RefCounted:
	signal finished
	var pending: int

	func _init(count: int) -> void:
		pending = count

	func done() -> void:
		pending -= 1
		if pending == 0:
			finished.emit()

# 蓋上材質或印章、年輪成長與傳送帶發動時，牌彈跳一次，期間高出原圖層 POP_RAISE，蓋在相鄰的牌上。
func play_pop(card: Control) -> void:
	var layer := card.z_index
	card.z_index = layer + Config.POP_RAISE
	await PopBurst.play(self, card, Config.STAMP_POP_SCALE, Config.STAMP_POP).finished
	card.z_index = layer

# 被擋住：牌面呼吸閃紅，同時左右微震並逐漸收小，結束後回到原位與原色。
func play_blocked(card: Control) -> void:
	var origin := card.position
	var timeline := create_tween()
	timeline.tween_method(_blocked_progress.bind(card, origin), 0.0, 1.0, Config.BLOCKED_DURATION)
	await timeline.finished
	card.position = origin
	card.group_visual().modulate = Color.WHITE

func _blocked_progress(progress: float, card: Control, origin: Vector2) -> void:
	card.group_visual().modulate = Color.WHITE.lerp(Config.BLOCKED_COLOR, pow(sin(progress * PI * Config.BLOCKED_PULSES), 2))
	card.position.x = origin.x + sin(progress * TAU * Config.BLOCKED_SHAKES) * Config.BLOCKED_SHAKE * (1.0 - progress)

# 翻面換上新的牌面：以 Sine In 在 FLIP_DURATION 內收窄到側面，呼叫 turned 換面，再以 Back Out 翻回並彈跳抖動一次。
func play_flip(card: Control, turned: Callable) -> void:
	taking.emit(card)
	var timeline := create_tween()
	timeline.tween_property(card, "scale:x", 0.0, Config.FLIP_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	timeline.tween_callback(turned)
	timeline.tween_property(card, "scale:x", 1.0, Config.FLIP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await timeline.finished
	await play_pop(card)

# 永久加分：牌彈跳一次，上方同時跳出淡綠色的 +N；entries 每項為牌 card 與分數 amount。
func play_gain(entries: Array) -> void:
	if entries.is_empty():
		return
	var motions: Array = entries.map(func(entry: Dictionary): return play_pop.bind(entry.card))
	motions.append(_gains.play.bind(entries))
	await play_together(motions)

# 永久刪除：牌原地抬起放大，再旋轉縮小到零後隱藏；on_board 為真時留在盤面的圖層，手牌蓋在介面上。
func play_delete(card: Control, on_board: bool) -> void:
	var pose := _capture(card, not on_board)
	var lifted: Vector2 = pose.position + Vector2.UP * card.size.y * Config.DELETE_LIFT_HEIGHT
	var timeline := create_tween()
	timeline.tween_property(card, "scale", pose.scale * Config.DELETE_LIFT_SCALE, Config.DELETE_LIFT_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	timeline.parallel().tween_property(card, "position", lifted, Config.DELETE_LIFT_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	timeline.tween_property(card, "scale", Vector2.ZERO, Config.DELETE_SHRINK_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	timeline.parallel().tween_property(card, "rotation", Config.DELETE_SPIN, Config.DELETE_SHRINK_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await timeline.finished
	card.hide()
	_restore(card, pose)

func play_discard(cards: Array[Control]) -> void:
	var poses: Array[Dictionary] = []
	var flights: Array[RefCounted] = []
	var timeline := create_tween().set_parallel()
	for index in cards.size():
		var card := cards[index]
		var pose := _capture(card, true)
		poses.append(pose)
		var margin := card.size.length()
		var destination := Vector2(-margin, card.get_viewport_rect().end.y + margin)
		var parent_transform: Transform2D = card.get_parent().get_global_transform_with_canvas()
		var target: Vector2 = parent_transform.affine_inverse() * destination - card.pivot_offset
		var flight := Flight.new(card, Config.DISCARD_DURATION, FlightConfig.DISCARD_ENABLED)
		flights.append(flight)
		var move := _discard_progress.bind(card, pose.position, target, flight)
		timeline.tween_method(move, 0.0, 1.0, Config.DISCARD_DURATION).set_delay(index * Config.DISCARD_INTERVAL)
	await timeline.finished
	for index in cards.size():
		flights[index].finish()
		cards[index].hide()
		_restore(cards[index], poses[index])

# over_ui 為真時位於畫面的 FLIGHT_LAYER，蓋在介面上；其餘位於盤面內的 BOARD_FLIGHT_LAYER，留在介面之下。
func _capture(card: Control, over_ui: bool) -> Dictionary:
	taking.emit(card)
	_moving[card] = true
	var pose := {"position": card.position, "rotation": card.rotation, "scale": card.scale,
		"modulate": card.modulate, "z_index": card.z_index, "z_as_relative": card.z_as_relative}
	card.selection_enabled = false
	card.set_marks([])
	card.z_as_relative = not over_ui
	card.z_index = Config.FLIGHT_LAYER if over_ui else Config.BOARD_FLIGHT_LAYER
	return pose

# destination 換算成卡牌父節點座標中的左上角位置、縮放與角度。
static func _local(card: Control, destination: Transform2D) -> Dictionary:
	var target: Transform2D = card.get_parent().get_global_transform_with_canvas().affine_inverse() * destination
	return {"position": target * card.pivot_offset - card.pivot_offset, "scale": target.get_scale(), "rotation": target.get_rotation()}

func _restore(card: Control, pose: Dictionary) -> void:
	_moving.erase(card)
	card.position = pose.position
	card.rotation = pose.rotation
	card.scale = pose.scale
	card.modulate = pose.modulate
	card.z_as_relative = pose.z_as_relative
	card.z_index = pose.z_index

func _place_progress(progress: float, card: Control, pose: Dictionary, target: Vector2,
		target_scale: Vector2, target_rotation: float, flight: RefCounted) -> void:
	var travel := Math.spring(progress)
	var lift := Math.lift(progress, Config.PLACE_APEX)
	card.position = pose.position.lerp(target, travel) + Vector2.UP * card.size.y * Config.PLACE_ARC_HEIGHT * lift
	card.scale = pose.scale.lerp(target_scale, travel)
	card.rotation = lerp_angle(pose.rotation, target_rotation, travel)
	flight.update(progress, lift)

# 高度由放開時的 lift 以二次曲線加速降到桌面，抵達時以最快速度觸地。
func _drop_progress(progress: float, card: Control, pose: Dictionary, target: Vector2, target_scale: Vector2,
		target_rotation: float, lift: float, tilt: float, flight: RefCounted) -> void:
	var travel := Math.spring(progress)
	card.position = pose.position.lerp(target, travel)
	card.scale = pose.scale.lerp(target_scale, travel)
	card.rotation = lerp_angle(tilt, target_rotation, travel)
	flight.update(progress, lift * (1.0 - progress * progress))

func _swap_progress(progress: float, first: Control, second: Control, from: Vector2, to: Vector2,
		side: float, first_flight: RefCounted, second_flight: RefCounted) -> void:
	var travel := Math.spring(progress)
	var normal := (to - from).normalized().orthogonal() * side
	var arc := normal * first.size.y * Config.SWAP_ARC_HEIGHT * sin(PI * travel)
	first.position = from.lerp(to, travel) + arc
	second.position = to.lerp(from, travel) - arc
	first.rotation = Config.SWAP_TILT * sin(PI * travel)
	second.rotation = -first.rotation
	first_flight.update(progress)
	second_flight.update(progress)

func _shake_progress(progress: float, card: Control, origin: Vector2) -> void:
	var shake := sin(progress * TAU * Config.DIG_SHAKE_CYCLES) * (1.0 - progress)
	card.position = origin + Vector2(card.size.x * Config.DIG_SHAKE_WIDTH * shake, 0.0)
	card.rotation = Config.DIG_SHAKE_TILT * shake

func _dig_duration(card: Control, origin: Vector2, side: float) -> float:
	var parent_transform: Transform2D = card.get_parent().get_global_transform_with_canvas()
	var bottom := parent_transform.affine_inverse() * Vector2(0.0, card.get_viewport_rect().end.y)
	var final_transform := Transform2D(side * Config.DIG_TILT, card.scale, 0.0, Vector2.ZERO)
	var bounds := final_transform * Rect2(-card.pivot_offset, card.size)
	var distance := bottom.y + Config.DIG_EXIT_MARGIN - (origin.y + card.pivot_offset.y + bounds.position.y)
	# 以旋轉後牌面的上緣越過視窗底部為終點，解出拋物線的下落時間。
	return DigMotion.time_to_drop(distance, card.size.y)

func _dig_progress(progress: float, card: Control, origin: Vector2, side: float, duration: float) -> void:
	# 定加速度拋物線：頂點為原位上方牌高的 1/3，水平方向維持速度。
	card.position = origin + DigMotion.offset(progress, card.size, side, duration)
	card.rotation = side * Config.DIG_TILT * progress

func _undo_dig_progress(progress: float, card: Control, origin: Vector2, path: Dictionary,
		start: float, flight: RefCounted) -> void:
	_dig_progress((1.0 - progress) * start, card, origin, path.side, path.duration)
	flight.update(progress)

func _discard_progress(progress: float, card: Control, origin: Vector2, target: Vector2, flight: RefCounted) -> void:
	card.position = origin.lerp(target, progress * progress)
	card.rotation = Config.DISCARD_TILT * progress
	card.modulate.a = 1.0 - smoothstep(Config.DISCARD_FADE_START, 1.0, progress)
	flight.update(progress)
