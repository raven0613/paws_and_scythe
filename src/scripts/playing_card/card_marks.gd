extends Node2D

# 正式素材完成前的材質與印章標示：材質以內框與右上角的標示字呈現，印章以左下角的圓形徽記與標示字呈現。
# 電池的徽記顯示剩下的次數；用過本次免費操作的紙箱標示字轉為暗色，吸收過的黑洞徽記轉為暗色。
const Config = preload("res://src/configs/playing_card/playing_card_config.gd")
const Materials = preload("res://src/configs/card_marks/material_catalog.gd")
const Seals = preload("res://src/configs/card_marks/seal_catalog.gd")

var _card_size := Vector2.ZERO
var _material := ""
var _seal_color := Color.TRANSPARENT
var _material_tag := Label.new()
var _seal_tag := Label.new()

func setup(card_size: Vector2) -> void:
	_card_size = card_size
	for label in [_material_tag, _seal_tag]:
		label.size = Config.MARK_TAG_SIZE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", Config.MARK_FONT_SIZE)
		label.hide()
		add_child(label)
	_material_tag.position = Config.MATERIAL_TAG_POSITION
	_seal_tag.position = Config.SEAL_CENTER - Config.MARK_TAG_SIZE / 2
	_seal_tag.add_theme_color_override("font_color", Config.SEAL_TEXT_COLOR)

func show_marks(card: RefCounted, box_spent: bool) -> void:
	_material = card.material
	_material_tag.visible = not card.material.is_empty()
	if _material_tag.visible:
		_material_tag.text = Materials.MATERIALS[card.material].tag
		_material_tag.add_theme_color_override("font_color", Config.SPENT_TAG_COLOR if box_spent else Materials.MATERIALS[card.material].color)
	_seal_tag.visible = not card.seal.is_empty()
	_seal_color = Color.TRANSPARENT
	if _seal_tag.visible:
		var seal: Dictionary = Seals.SEALS[card.seal]
		_seal_tag.text = str(card.charges) if seal.get("burns", false) else seal.tag
		_seal_color = Config.SPENT_SEAL_COLOR if card.spent() else seal.color
	queue_redraw()

func _draw() -> void:
	if not _material.is_empty():
		var frame := Rect2(Vector2.ZERO, _card_size).grow(-Config.MATERIAL_FRAME_INSET)
		draw_rect(frame, Materials.MATERIALS[_material].color, false, Config.MATERIAL_FRAME_WIDTH)
	if _seal_color.a > 0.0:
		draw_circle(Config.SEAL_CENTER, Config.SEAL_RADIUS, _seal_color)
