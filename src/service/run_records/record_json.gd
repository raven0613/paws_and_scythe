extends RefCounted

const Config = preload("res://src/configs/run_records/record_config.gd")

static func stringify(document: Dictionary) -> String:
	var fields := PackedStringArray()
	for key in document:
		var value: Variant = document[key]
		var encoded: String
		match key:
			"events":
				var events := PackedStringArray()
				for event in value:
					events.append(_settlement(event) if event.kind == "settle" else _inline(event))
				encoded = _block("[", events, "]")
			"group_definitions":
				encoded = _rows(value)
			_:
				encoded = _readable(value)
		fields.append(_field(key, encoded))
	return _block("{", fields, "}")

static func _settlement(event: Dictionary) -> String:
	var result_fields := PackedStringArray()
	for key in event.detail.result:
		var value: Variant = event.detail.result[key]
		var encoded: String
		match key:
			"groups": encoded = _rows(value)
			"events": encoded = _effects(value)
			_: encoded = _inline(value)
		result_fields.append(_field(key, encoded))
	var result := _block("{", result_fields, "}")
	var detail := _with_block(event.detail, "result", result)
	return _with_block(event, "detail", detail)

static func _effects(effects: Array) -> String:
	var rows := PackedStringArray()
	for effect in effects:
		if effect.has("calculation"):
			rows.append(_with_block(effect, "calculation", _effects(effect.calculation)))
		else:
			rows.append(_inline(effect))
	return _block("[", rows, "]")

static func _with_block(data: Dictionary, field: String, encoded: String) -> String:
	var fields := PackedStringArray()
	for key in data:
		fields.append(_field(key, encoded if key == field else _inline(data[key])))
	return _block("{", fields, "}")

static func _rows(values: Array) -> String:
	var rows := PackedStringArray()
	for value in values:
		rows.append(_inline(value))
	return _block("[", rows, "]")

static func _readable(value: Variant) -> String:
	var compact := _inline(value)
	if compact.length() <= Config.INLINE_JSON_WIDTH:
		return compact
	var rows := PackedStringArray()
	if value is Dictionary:
		for key in value:
			rows.append(_field(key, _readable(value[key])))
		return _block("{", rows, "}")
	if value is Array:
		for entry in value:
			rows.append(_readable(entry))
		return _block("[", rows, "]")
	return compact

static func _field(key: String, encoded: String) -> String:
	return JSON.stringify(key) + ": " + encoded

static func _inline(value: Variant) -> String:
	return JSON.stringify(value, "", false, true)

static func _block(open: String, rows: PackedStringArray, close: String) -> String:
	if rows.is_empty():
		return open + close
	return open + "\n\t" + ",\n".join(rows).replace("\n", "\n\t") + "\n" + close
