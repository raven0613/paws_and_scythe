@tool
extends "res://src/scripts/items/item_view.gd"

# 貓點心：圖片置中於槽位，使用時一口一口被吃掉。
const Catalog = preload("res://src/configs/treats/treat_catalog.gd")
const Config = preload("res://src/configs/treats/treat_motion_config.gd")
const Rules = preload("res://src/configs/gameplay/game_rules.gd")
const Treats = preload("res://src/service/treats/treat_rules.gd")

var _description := ""
@onready var _shadow: Sprite2D = $visual/shadow
@onready var _artwork: Sprite2D = $visual/artwork

# 說明列出使用前後的達成分數。
func configure(value: Dictionary, bonuses: Dictionary) -> void:
	item = value
	_description = Catalog.DESCRIPTION.format({
		"hand": Rules.HAND_NAMES[item.id], "upgrade": Catalog.TREATS[item.id].upgrade,
		"current": bonuses[item.id], "next": Treats.upgrade(bonuses, item.id)[item.id],
	})
	var texture: Texture2D = load(Catalog.art(item.id))
	var offset := _shadow.position - _artwork.position
	_artwork.position = ((size - texture.get_size()) / 2).floor()
	_shadow.position = _artwork.position + offset
	_artwork.texture = texture
	_shadow.texture = texture

func hover_content() -> Array:
	return [Catalog.TREATS[item.id].name, _description]

func art_rect() -> Rect2:
	return Rect2(global_position + _artwork.position, _artwork.texture.get_size())

func art_texture() -> Texture2D:
	return _artwork.texture

# 一口一口被咬掉，演出期間由吃掉演出控制姿態，結束後圖案已完全消失。
func play_eat() -> void:
	_begin_motion()
	HoverPop.rest(_visual)
	z_as_relative = false
	z_index = Config.EAT_LAYER
	await $eating.play(_visual, _artwork, _shadow, item.id)
	z_as_relative = true
	z_index = 0
