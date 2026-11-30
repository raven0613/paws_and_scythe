@tool
extends "res://src/scripts/items/item_view.gd"

# 轉換牌：牌底上顯示名稱，選牌模式中標示按下使用的那一張。
const Config = preload("res://src/configs/convert_cards/convert_card_view_config.gd")
const Catalog = preload("res://src/configs/convert_cards/convert_catalog.gd")

@onready var _base: Sprite2D = $visual/base
@onready var _name: Label = $visual/name

func _ready() -> void:
	super()
	_name.add_theme_font_size_override("font_size", Config.NAME_SIZE)
	_name.add_theme_color_override("font_color", Config.NAME_COLOR)

func configure(value: Dictionary, _bonuses: Dictionary) -> void:
	item = value
	_name.text = Catalog.DEFINITIONS[item.id].name

func hover_content() -> Array:
	return [Catalog.DEFINITIONS[item.id].name, Catalog.summary(item.id)]

func art_rect() -> Rect2:
	return Rect2(global_position + _base.position, _base.texture.get_size())

func art_texture() -> Texture2D:
	return _base.texture

func set_active(active: bool) -> void:
	_visual.modulate = Config.ACTIVE_COLOR if active else Color.WHITE
