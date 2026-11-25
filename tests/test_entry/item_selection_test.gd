extends SceneTree

const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const Selection = preload("res://src/service/test_entry/item_selection.gd")
var failures := 0

func _init() -> void:
	var first: Dictionary = Items.all()[0]
	var second: Dictionary = Items.all()[1]
	var limit: int = Rules.ITEM_LIMIT
	var selected: Array = []
	for count in limit:
		_check(Selection.can_toggle(selected, first, limit), "Items can be added below the limit")
		var before := selected
		selected = Selection.toggle(selected, first, limit)
		_check(Selection.count(selected, first) == count + 1 and before.size() == count, "Each click adds one more of the same item")
	for index in range(1, selected.size()):
		_check(not is_same(selected[index], selected[0]), "Repeated items are separate copies")
	_check(not Selection.can_toggle(selected, second, limit), "A full selection blocks other items")
	_check(Selection.can_toggle(selected, first, limit), "A full selection can still clear its items")
	_check(Selection.toggle(selected, first, limit).is_empty(), "Clicking a chosen item again at the limit clears it")
	var mixed := Selection.toggle(Selection.toggle([], first, 2), second, 2)
	_check(Selection.toggle(mixed, first, 2) == [second], "Clearing one item keeps the others")
	print("Item selection: %d failures" % failures)
	quit(1 if failures else 0)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
