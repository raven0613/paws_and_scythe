extends RefCounted

# 材質與印章在牌型階段的加分與倍率，以及高牌保底分與參與得分的判定。
# 加分：外框加在本牌，天秤與沙漏加在左右或上下相鄰的牌；加分跟著牌進入它參與的每一組牌型與高牌保底分。
# 影子讓本牌在每一組再計分一次，包含牌的分數、收到的加分與本牌材質的倍率。
# 倍率：鎖鏈與電池依該組內的張數，列車依該組所在整條橫列（橫向牌型）或直行（直向牌型）上的枚數，包含被空格隔開的段落；
# 同種的倍率先相加，不同種再相乘。
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")
const NEIGHBORS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

# 本牌每次計分提供的分數：牌的分數加上本牌材質與相鄰印章的加分。
static func card_value(board: Dictionary, cell: Vector2i) -> int:
	var card: RefCounted = board[cell]
	var value: int = card.score() + card.material_rule("card_add", 0)
	for direction in NEIGHBORS:
		var source: RefCounted = board.get(cell + direction)
		if source != null:
			for id in source.seals:
				if Seals.SEALS[id].get("sides", []).has(-direction):
					value += Seals.SEALS[id].side_bonus
	return value

# 本牌在每組牌型與高牌保底分計分的次數。
static func times(card: RefCounted) -> int:
	return 1 + card.seal_rule("repeats", 0)

# 高牌保底分：本牌每次計分的分數乘上計分次數，電池再乘上本牌的高牌倍率。
static func high_points(board: Dictionary, cell: Vector2i) -> int:
	var card: RefCounted = board[cell]
	return roundi(card_value(board, cell) * times(card) * (1.0 + card.seal_rule("high_bonus", 0.0)))

# group.points 為牌的分數合計，mark_add 為材質與印章的加分與影子的再計分，base_score 為相乘前的分數；
# boosts 依材質、印章列出各自的倍率。
static func apply(group: Dictionary, board: Dictionary) -> void:
	var points := 0
	var value := 0
	var materials := {}
	var seals := {}
	for cell in group.cells:
		var card: RefCounted = board[cell]
		var count := times(card)
		points += card.score()
		value += card_value(board, cell) * count
		_add(materials, card.material, card.material_rule("group_bonus", 0.0) * count)
		for id in card.seals:
			_add(seals, id, Seals.SEALS[id].get("group_bonus", 0.0) * count)
	var origin: Vector2i = group.cells[0]
	for cell in board:
		var on_line: bool = cell.y == origin.y if group.direction == Vector2i.RIGHT else cell.x == origin.x
		if on_line:
			for id in board[cell].seals:
				_add(seals, id, Seals.SEALS[id].get("line_bonus", 0.0))
	group.points = points
	group.mark_add = value - points
	group.base_score = group.score + group.mark_add
	group.boosts = []
	for id in materials:
		group.boosts.append({"kind": "material", "id": id, "value": 1.0 + materials[id]})
	for id in seals:
		group.boosts.append({"kind": "seal", "id": id, "value": 1.0 + seals[id]})
	group.score = group.base_score
	for boost in group.boosts:
		group.score *= boost.value

static func _add(totals: Dictionary, id: String, bonus: float) -> void:
	if bonus > 0.0:
		totals[id] = totals.get(id, 0.0) + bonus

# 參與得分的格子：得分牌型內的牌與觸發高牌保底分的牌；王牌貓不計分的組不算。
static func participants(result: Dictionary) -> Array:
	var cells := {}
	for group in result.groups:
		if group.get("scoring", true):
			for cell in group.cells:
				cells[cell] = true
	for high in result.high_cards:
		cells[high.cell] = true
	var ordered: Array = cells.keys()
	ordered.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return ordered
