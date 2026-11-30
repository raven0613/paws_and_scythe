extends Button

const Config = preload("res://src/configs/test_entry/test_picker_config.gd")
const Items = preload("res://src/service/items/item_catalog.gd")
const PopBurst = preload("res://src/scripts/motion/pop_burst.gd")

var item: Dictionary = {}
@onready var _art: TextureRect = $content/art
@onready var _name: Label = $content/text/name
@onready var _summary: Label = $content/text/summary
@onready var _count: Label = $content/count

func _ready() -> void:
	custom_minimum_size = Config.ITEM_SIZE
	_art.custom_minimum_size.x = Config.ITEM_ART_WIDTH
	_name.add_theme_font_size_override("font_size", Config.NAME_FONT_SIZE)
	_summary.add_theme_font_size_override("font_size", Config.DETAIL_FONT_SIZE)
	_count.add_theme_font_size_override("font_size", Config.COUNT_FONT_SIZE)
	_summary.clip_text = true
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pressed.connect(func(): PopBurst.play(self, _art, Config.ITEM_POP_SCALE, Config.ITEM_POP))

func configure(value: Dictionary) -> void:
	item = value
	_art.texture = load(Items.art(item))
	_name.text = Items.definition(item).name
	_summary.text = Items.summary(item)
	tooltip_text = _summary.text

# count 為已選數量，選滿後其他道具停用。
func set_selection(count: int, selectable: bool) -> void:
	_count.text = Config.COUNT_TEXT % count if count > 0 else ""
	modulate = Config.ACTIVE_COLOR if count > 0 else Color.WHITE
	disabled = not selectable
