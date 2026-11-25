extends PanelContainer

signal selected(id: String, enabled: bool)

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")
const Config = preload("res://src/configs/test_entry/test_picker_config.gd")
var cat_id := ""
@onready var _check: Button = $margin/content/check
@onready var _description: Label = $margin/content/description

func configure(id: String) -> void:
	cat_id = id
	custom_minimum_size = Config.CAT_SIZE
	_check.add_theme_font_size_override("font_size", Config.NAME_FONT_SIZE)
	_description.text = Catalog.description(id)
	_description.add_theme_font_size_override("font_size", Config.DETAIL_FONT_SIZE)
	_check.toggled.connect(func(enabled): selected.emit(cat_id, enabled))

func set_selection(enabled: bool, full: bool) -> void:
	_check.text = "%s %s / %s" % ["[+]" if enabled else "[ ]", Catalog.CARDS[cat_id].name, Catalog.CARDS[cat_id].rarity]
	_check.set_pressed_no_signal(enabled)
	_check.disabled = full and not enabled
	modulate = Config.ACTIVE_COLOR if enabled else Color.WHITE
