extends Node2D

# 正式素材完成前的材質與印章標示：材質以內框與右上角的標示字呈現，印章依蓋上的先後以左下角的圓形徽記與標示字呈現。
# 電池的徽記顯示剩下的次數；用過本次免費操作的紙箱標示字轉為暗色，吸收過的黑洞徽記轉為暗色。
const Config = preload("res://src/configs/playing_card/playing_card_config.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

var _card_size := Vector2.ZERO
var _material := ""
var _seal_colors: Array[Color] = []
var _material_tag := Label.new()
var _seal_tags: Array[Label] = []

func setup(card_size: Vector2) -> void:
	_card_size = card_size
	_material_tag.position = Config.MATERIAL_TAG_POSITION
	_add_tag(_material_tag)
	for center in Config.SEAL_CENTERS:
		var tag := Label.new()
		tag.position = center - Config.MARK_TAG_SIZE / 2
		tag.add_theme_color_override("font_color", Config.SEAL_TEXT_COLOR)
		_add_tag(tag)
		_seal_tags.append(tag)

func _add_tag(label: Label) -> void:
	label.size = Config.MARK_TAG_SIZE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", Config.MARK_FONT_SIZE)
	label.hide()
	add_child(label)

func show_marks(card: RefCounted, box_spent: bool) -> void:
	_material = card.material
	_material_tag.visible = not card.material.is_empty()
	if _material_tag.visible:
		_material_tag.text = Materials.MATERIALS[card.material].tag
		_material_tag.add_theme_color_override("font_color", Config.SPENT_TAG_COLOR if box_spent else Materials.MATERIALS[card.material].color)
	_seal_colors.clear()
	for index in _seal_tags.size():
		var tag: Label = _seal_tags[index]
		tag.visible = index < card.seals.size()
		if tag.visible:
			var id: String = card.seals[index]
			var seal: Dictionary = Seals.SEALS[id]
			tag.text = str(card.charges[id]) if seal.get("burns", false) else seal.tag
			_seal_colors.append(Config.SPENT_SEAL_COLOR if card.charges.get(id, 1) == 0 else seal.color)
	queue_redraw()

func _draw() -> void:
	if not _material.is_empty():
		var frame := Rect2(Vector2.ZERO, _card_size).grow(-Config.MATERIAL_FRAME_INSET)
		draw_rect(frame, Materials.MATERIALS[_material].color, false, Config.MATERIAL_FRAME_WIDTH)
	for index in _seal_colors.size():
		draw_circle(Config.SEAL_CENTERS[index], Config.SEAL_RADIUS, _seal_colors[index])
