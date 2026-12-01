extends SceneTree

const Config = preload("res://src/configs/cat_cards/build_probe_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Card = preload("res://src/service/gameplay/card.gd")
const Scoring = preload("res://src/service/gameplay/scoring.gd")
const Resolver = preload("res://src/service/cat_cards/cat_resolver.gd")
const Modifiers = preload("res://src/service/cat_cards/rule_modifiers.gd")
const Forms = preload("res://src/service/cat_cards/cat_forms.gd")
const Memory = preload("res://src/service/gameplay/group_memory.gd")

func _init() -> void:
	for name in Config.CASES:
		var fixture: Dictionary = Config.CASES[name]
		var board := {}
		var used := {}
		assert(Catalog.valid_selection(fixture.cats))
		for line in fixture.lines:
			var direction: Vector2i = line.get("direction", Vector2i.RIGHT)
			for x in line.ranks.size():
				var cell: Vector2i = line.origin + direction * x
				if line.ranks[x] == 0:
					assert(board.has(cell))
					continue
				var card := Card.new(line.ranks[x], line.suits[x])
				assert(not used.has(card) and not board.has(cell))
				used[card] = true
				board[cell] = card
		var marks: Dictionary = fixture.get("marks", {})
		for cell in marks:
			board[cell].set_material(marks[cell].get("material", ""))
			if marks[cell].has("seal"):
				board[cell].stamp(marks[cell].seal)
		var forms := Forms.assign(fixture.cats)
		assert(board.size() <= Modifiers.board_limit(fixture.cats, forms))
		var state: Dictionary = fixture.get("state", {}).duplicate()
		state.forms = forms
		var extended_min := Modifiers.extended_min(fixture.cats, forms)
		var memory := Memory.new()
		var sources := Modifiers.high_sources(fixture.cats, forms, board, [])
		for group in Scoring.evaluate(board, sources, extended_min).groups:
			memory.lineages[Memory.lineage(group, board)] = fixture.get("streak", 0)
			memory.positions[Memory.position(group, board)] = fixture.get("streak", 0)
		var raw := Scoring.evaluate(board, sources, extended_min, Rules.HAND_BONUSES, memory, Modifiers.aging(fixture.cats, forms))
		var result := Resolver.resolve(raw, board, fixture.cats, state)
		print(JSON.stringify({"build": name, "cards": board.size(), "groups": result.groups.map(func(g): return g.kind),
			"subtotal": result.subtotal, "combo_multiplier": result.multiplier, "total": result.total,
			"last_level_settlements": ceili(Rules.LEVEL_TARGETS[-1] / result.total)}))
	quit()
