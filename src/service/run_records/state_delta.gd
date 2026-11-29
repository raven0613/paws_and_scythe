extends RefCounted

# A record state has fixed top-level fields. Collections keep their JSON types after replay.
static func between(previous: Dictionary, current: Dictionary) -> Dictionary:
	var changes := {}
	var values := {}
	var splices := {}
	var updates := {}
	var removals := {}
	for field in current:
		var value: Variant = current[field]
		if not previous.has(field):
			values[field] = value
			continue
		var old: Variant = previous[field]
		if old == value:
			continue
		if old is Array and value is Array and not old.is_empty() and not value.is_empty():
			var edit := _splice(old, value)
			if edit[2].size() < value.size():
				splices[field] = edit
				continue
		if old is Dictionary and value is Dictionary and not old.is_empty() and not value.is_empty():
			var changed := {}
			var removed := []
			for key in value:
				if not old.has(key) or old[key] != value[key]:
					changed[key] = value[key]
			for key in old:
				if not value.has(key):
					removed.append(key)
			if changed.size() + removed.size() < value.size():
				if not changed.is_empty():
					updates[field] = changed
				if not removed.is_empty():
					removals[field] = removed
				continue
		values[field] = value
	if not values.is_empty():
		changes["set"] = values
	if not splices.is_empty():
		changes.splice = splices
	if not updates.is_empty():
		changes.update = updates
	if not removals.is_empty():
		changes.remove = removals
	return changes

# Replace the differing middle, retaining the common prefix and suffix in their original order.
static func _splice(old: Array, current: Array) -> Array:
	var start := 0
	var tail := 0
	var common := mini(old.size(), current.size())
	while start < common and old[start] == current[start]:
		start += 1
	while tail < common - start and old[-1 - tail] == current[-1 - tail]:
		tail += 1
	return [start, old.size() - start - tail, current.slice(start, current.size() - tail)]

static func apply(previous: Dictionary, changes: Dictionary) -> Dictionary:
	var state := previous.duplicate()
	state.merge(changes.get("set", {}), true)
	var splices: Dictionary = changes.get("splice", {})
	for field in splices:
		var edit: Array = splices[field]
		var old: Array = previous[field]
		state[field] = old.slice(0, edit[0]) + edit[2] + old.slice(int(edit[0]) + int(edit[1]))
	var updates: Dictionary = changes.get("update", {})
	var removals: Dictionary = changes.get("remove", {})
	for field in updates:
		state[field] = state[field].merged(updates[field], true)
	for field in removals:
		state[field] = state[field].duplicate()
		for key in removals[field]:
			state[field].erase(key)
	return state
