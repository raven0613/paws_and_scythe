@tool
extends Control

signal placement_requested(cell: Vector2i)
# 點按盤面上沒有卡牌與待放格的位置。
signal background_tapped
signal selection_changed

const Config = preload("res://src/configs/board/board_config.gd")
const Rules = preload("res://src/service/board/board_rules.gd")
const Layout = preload("res://src/service/board/board_layout.gd")
const PlacementScene = preload("res://src/scenes/card_placement/card_placement.tscn")
const Camera = preload("res://src/scripts/board/board_camera.gd")
const ViewArea = preload("res://src/scripts/board/board_view_area.gd")
const HoverAnimator = preload("res://src/scripts/board/board_hover_animator.gd")
const Selection = preload("res://src/scripts/board/board_selection.gd")
const DropGlow = preload("res://src/scripts/board/board_drop_glow.gd")
var _cards: Dictionary = {}
var _placements: Dictionary = {}
var _input_enabled := false
var _camera: Node
var _show_initial := true
var _focus_tween: Tween
var _focused: Array[Control] = []
var _home: Dictionary = {}
var _view_area: RefCounted
var _hover: Node
var _selection: Node
var _glow: Node
# 幽靈在被壓住與浮上之間移動的補間，以牌為 key。
var _shifts: Dictionary = {}
var _drop_target: Variant = null
# 待放格的範圍：0 為上下左右相鄰的空格，選取或拖曳空降牌時改為場上的牌外圍幾圈。
var _rings := 0
# 起始格是否開放：空盤面，或新一關場上只有錨牌、還沒放下本關的牌時。
var _start := false
# 選取或拖曳的牌可以疊放上去的幽靈所在格：幽靈本身呼吸代替待放格，點選或拖曳到幽靈上即疊放。
var _coverable: Array[Vector2i] = []
# 拖曳描圖紙時可以描圖的場上牌所在格，牌本身作為落點。
var _traceable: Array[Vector2i] = []

func _ready() -> void:
	z_index = Config.BOARD_LAYER
	_camera = Camera.new()
	add_child(_camera)
	_camera.setup(self, $content)
	if not Engine.is_editor_hint():
		_hover = HoverAnimator.new()
		_hover.setup(self)
		add_child(_hover)
		_selection = Selection.new()
		add_child(_selection)
		_glow = DropGlow.new()
		add_child(_glow)
	_refresh_placements()

func get_occupied_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(_cards.keys())
	return result

func card_at(cell: Vector2i) -> Control:
	return _cards[cell]

func can_place(cell: Vector2i) -> bool:
	return _coverable.has(cell) or Rules.can_place(get_occupied_cells(), cell, _rings, _start)

func set_rings(rings: int) -> void:
	if rings != _rings:
		_rings = rings
		_refresh_placements()

func set_start(open: bool) -> void:
	if open != _start:
		_start = open
		_refresh_placements()

func set_coverable(cells: Array[Vector2i]) -> void:
	_coverable = cells
	_sync_covers()

# view 是可以疊放的幽靈時回傳所在格，其餘為 null。
func cover_cell(view: Control) -> Variant:
	var cell: Variant = _cards.find_key(view)
	return cell if cell != null and _coverable.has(cell) else null

func _sync_covers() -> void:
	_glow.set_breathing(_coverable.filter(func(cell: Vector2i): return _cards.has(cell)).map(func(cell: Vector2i): return _cards[cell]))

func set_traceable(cells: Array[Vector2i]) -> void:
	_traceable = cells

# 被壓住的幽靈放在牌下方的圖層，依 BURIED_OFFSET 錯開露出一角，不接受點選；剛被壓住的幽靈從格子中央移過去。
func show_buried(views: Dictionary) -> void:
	for cell in views:
		var card: Control = views[cell]
		var target := Layout.cell_position(cell) + Config.BURIED_OFFSET
		if card.get_parent() == $content/cards:
			card.reparent($content/buried, false)
			_shift(card, target)
		elif card.get_parent() != $content/buried:
			card.reparent($content/buried, false)
			card.position = target
		elif not _shifts.has(card):
			card.position = target
		card.selected = false
		card.visible = true

# 幽靈從目前位置以 Back Out 移到 target。
func _shift(card: Control, target: Vector2) -> void:
	if _shifts.has(card):
		_shifts[card].kill()
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "position", target, Config.BURIED_SHIFT_DURATION)
	tween.finished.connect(func(): _shifts.erase(card))
	_shifts[card] = tween

func card_destination(cell: Vector2i) -> Transform2D:
	return $content/cards.get_global_transform_with_canvas() * Transform2D(0.0, Layout.cell_position(cell))

func prepare_return(card: Control, cell: Vector2i) -> void:
	card.reparent($content/cards, false)
	card.position = Layout.cell_position(cell)

func show_cards(cards: Dictionary) -> void:
	reset_focus()
	_selection.keep(cards.values())
	var previous_cells := get_occupied_cells()
	_cards = cards
	for cell in _cards:
		var card: Control = _cards[cell]
		if card.get_parent() == $content/buried:
			card.reparent($content/cards, false)
			_shift(card, Layout.cell_position(cell))
		elif card.get_parent() != $content/cards:
			card.reparent($content/cards, false)
			card.position = Layout.cell_position(cell)
		elif not _shifts.has(card):
			card.position = Layout.cell_position(cell)
		card.selected = false
		card.visible = true
	_sync_covers()
	var current_cells := get_occupied_cells()
	previous_cells.sort()
	current_cells.sort()
	if previous_cells != current_cells:
		_refresh_placements()

# 場上的牌依點選順序的選取，與手牌的選取各自獨立。
func get_selected_cards() -> Array:
	return _selection.cards()

func select_card(view: Control) -> void:
	_selection.toggle(view)
	selection_changed.emit()

# animated 為假時選取的牌立即回到原尺寸，供接著播放的卡牌動作使用。
func clear_selection(animated := true) -> void:
	if not _selection.cards().is_empty():
		_selection.clear(animated)
		selection_changed.emit()

func set_input_enabled(enabled: bool, show_initial: bool = true) -> void:
	_input_enabled = enabled
	_show_initial = show_initial
	for placement in _placements.values():
		placement.set_input_enabled(enabled, enabled or (_is_initial(placement.cell) and _show_initial))

func set_auto_follow(enabled: bool) -> void:
	_camera.set_auto_follow(enabled)

func reset_view() -> void:
	if _camera.auto_follow:
		_camera.fit_view()

func fit_all_cards() -> void:
	_camera.fit_view()

func zoom_center(direction: int) -> void:
	_camera.zoom_center(direction)

func configure_view(frame: Control, overlays: Array[Control]) -> void:
	_view_area = ViewArea.new()
	_view_area.setup(self, frame, overlays)
	reset_view()

func get_fit_rect() -> Rect2:
	return _view_area.fit_rect() if _view_area else Layout.get_clear_rect(size)

func allows_camera_at(point: Vector2) -> bool:
	return _view_area != null and _view_area.allows(point)

func set_camera_input_enabled(enabled: bool) -> void:
	_camera.input_enabled = enabled

func set_motion_paused(paused: bool) -> void:
	_camera.motion_paused = paused
	if paused:
		reset_focus()

# 盤面可操作時，場上卡牌在 Hover 時呼吸一次。
func set_hover_enabled(enabled: bool) -> void:
	_hover.set_enabled(enabled)

# 畫面上 point 處未被固定介面遮住的場上卡牌。
func card_at_point(point: Vector2) -> Control:
	if not allows_camera_at(point):
		return null
	for card in _cards.values():
		if ViewArea.contains_point(card, point):
			return card
	return null

func has_card_at(point: Vector2) -> bool:
	for card in _cards.values():
		if ViewArea.contains_point(card, point):
			return true
	return false

func has_active_placement_at(point: Vector2) -> bool:
	for placement in _placements.values():
		if not placement.disabled and ViewArea.contains_point(placement, point):
			return true
	return false

# 拖曳放牌的落點：point 位於可見背景時，取中心距離在 reach 倍格子對角線以內且最近的合法待放格、可以疊放的幽靈
# 或可以描圖的場上牌。
func drop_cell(point: Vector2, reach: float) -> Variant:
	if not allows_camera_at(point):
		return null
	var targets := {}
	for cell in _placements:
		if not _placements[cell].disabled:
			targets[cell] = _placements[cell]
	for cell in _coverable + _traceable:
		targets[cell] = _cards[cell]
	var result: Variant = null
	var nearest := INF
	for cell in targets:
		var target: Control = targets[cell]
		var distance := _center(target).distance_to(point)
		var limit := target.get_global_transform_with_canvas().get_scale().x * target.size.length() * reach
		if distance <= limit and distance < nearest:
			result = cell
			nearest = distance
	return result

func drop_center(cell: Vector2i) -> Vector2:
	return _center(_placements[cell] if _placements.has(cell) else _cards[cell])

static func _center(target: Control) -> Vector2:
	return target.get_global_transform_with_canvas() * (target.size / 2)

# 拖曳中鎖定的待放格放大並亮起，鎖定可以疊放的幽靈或可以描圖的牌時，牌面停止呼吸並提高亮度；cell 為 null 時解除。
func set_drop_target(cell: Variant) -> void:
	if _drop_target != null:
		_mark_drop_target(_drop_target, false)
	_drop_target = cell
	if cell != null:
		_mark_drop_target(cell, true)

func _mark_drop_target(cell: Vector2i, marked: bool) -> void:
	if _placements.has(cell):
		_placements[cell].set_drop_target(marked)
	else:
		_glow.lock(_cards[cell] if marked else null)

func tap_at(point: Vector2) -> void:
	for card in _cards.values():
		if card.selection_enabled and ViewArea.contains_point(card, point):
			card.selection_requested.emit(card)
			return
	for placement in _placements.values():
		if not placement.disabled and ViewArea.contains_point(placement, point):
			_on_placement_requested(placement.cell)
			return
	if not has_card_at(point):
		background_tapped.emit()

func _refresh_placements() -> void:
	var cells := Rules.get_placements(get_occupied_cells(), _rings, _start)
	for cell in _placements.keys():
		if not cells.has(cell):
			_placements[cell].retire()
			_placements.erase(cell)
	for cell in cells:
		if not _placements.has(cell):
			var placement = PlacementScene.instantiate()
			placement.cell = cell
			placement.position = Layout.cell_position(cell)
			$content/placements.add_child(placement)
			placement.placement_requested.connect(_on_placement_requested)
			_placements[cell] = placement
		var placement: Control = _placements[cell]
		placement.state = placement.State.INITIAL if _is_initial(cell) else placement.State.AVAILABLE
		placement.set_input_enabled(_input_enabled, _input_enabled or (_is_initial(cell) and _show_initial))
	reset_view()

# 起始格以「放置第一張牌」的樣式常駐顯示。
func _is_initial(cell: Vector2i) -> bool:
	return cell == Config.INITIAL_CELL and (_cards.is_empty() or _start)

func _on_placement_requested(cell: Vector2i) -> void:
	if _input_enabled and can_place(cell):
		placement_requested.emit(cell)


func focus_group(cells: Array) -> void:
	if cells.is_empty() and _focused.is_empty():
		return
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var center := Vector2.ZERO
	if not cells.is_empty():
		var typed: Array[Vector2i] = []
		typed.assign(cells)
		center = Layout.get_bounds(typed).get_center()
	for cell in cells:
		var card: Control = _cards[cell]
		if not _home.has(card):
			_home[card] = Layout.cell_position(cell)
		if not _focused.has(card):
			_focused.append(card)
	for card in _focused:
		var active := false
		for cell in cells:
			if _cards[cell] == card:
				active = true
		var factor := Config.GROUP_HOVER_SCALE if active else 1.0
		var base: Vector2 = _home[card]
		var target := center + (base + card.pivot_offset - center) * factor - card.pivot_offset if active else base
		card.z_index = maxi(1 if active else 0, _selection.rest_layer(card))
		_focus_tween.tween_property(card, "position", target, Config.GROUP_HOVER_DURATION)
		_focus_tween.tween_property(card, "scale", Vector2.ONE * factor * _selection.rest_scale(card), Config.GROUP_HOVER_DURATION)

# 牌型聚焦結束時回到格位，選取中的牌維持選取的尺寸與圖層。
func reset_focus() -> void:
	if _focus_tween:
		_focus_tween.kill()
	for card in _focused:
		card.position = _home[card]
		card.scale = Vector2.ONE * _selection.rest_scale(card)
		card.z_index = _selection.rest_layer(card)
	_focused.clear()
	_home.clear()
