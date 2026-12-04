extends Node

const Config = preload("res://src/configs/board/board_config.gd")

# 場上作為落點的牌：可以疊放的幽靈以整張牌的透明度呼吸代替待放格；拖曳鎖定的幽靈或描圖目標停止呼吸、恢復不透明並提高亮度。
# 每張牌記錄呼吸權重 breath 與鎖定權重 lock，依 COVER_FADE_DURATION 平滑趨近目標；不再是落點的牌回到原樣後移除。
# 所有幽靈共用同一個呼吸相位，從閒置開始時由不透明起算。
var _states: Dictionary = {}
var _breathing: Array = []
var _locked: Control
var _time := 0.0

func _ready() -> void:
	set_process(false)

# cards 為可以疊放的幽靈。
func set_breathing(cards: Array) -> void:
	_breathing = cards
	for card in cards:
		_track(card)

# card 為拖曳鎖定的幽靈或描圖目標，null 時解除。
func lock(card: Control) -> void:
	_locked = card
	if card != null:
		_track(card)

func _track(card: Control) -> void:
	if not _states.has(card):
		_states[card] = {"breath": 0.0, "lock": 0.0}
	if not is_processing():
		_time = 0.0
		set_process(true)

func _process(delta: float) -> void:
	_time += delta
	var step := delta / Config.COVER_FADE_DURATION
	var breath := lerpf(Config.COVER_BREATH_MIN_ALPHA, 1.0, 0.5 + 0.5 * cos(TAU * _time / Config.COVER_BREATH_PERIOD))
	for card in _states.keys():
		if not is_instance_valid(card):
			_states.erase(card)
			continue
		var state: Dictionary = _states[card]
		state.breath = move_toward(state.breath, 1.0 if _breathing.has(card) else 0.0, step)
		state.lock = move_toward(state.lock, 1.0 if card == _locked else 0.0, step)
		var bright := lerpf(1.0, Config.DROP_LOCK_BRIGHTNESS, state.lock)
		card.modulate = Color(bright, bright, bright, lerpf(1.0, breath, state.breath * (1.0 - state.lock)))
		if state.breath == 0.0 and state.lock == 0.0:
			_states.erase(card)
	if _states.is_empty():
		set_process(false)
