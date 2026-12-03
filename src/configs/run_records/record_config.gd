extends RefCounted

const SCHEMA_VERSION = 12
const INLINE_JSON_WIDTH = 135
# 自動保存只保留目前這一場，新的一場第一次保存時取代上一場。
const DIRECTORY = "user://run_records"
const FILE_NAME = "current_run.json"
const EXPORT_LABEL = "匯出本場 JSON"
const FONT_SIZE = 18
const RULE_SCRIPTS = {
	"game": preload("res://src/configs/gameplay/game_rules.gd"),
	"cats": preload("res://src/configs/cat_cards/cat_catalog.gd"),
	"shop": preload("res://src/configs/shop/shop_config.gd"),
	"treats": preload("res://src/configs/treats/treat_catalog.gd"),
	"converts": preload("res://src/configs/convert_cards/convert_catalog.gd"),
	"materials": preload("res://src/configs/card_marks/material_catalog.gd"),
	"seals": preload("res://src/configs/card_marks/seal_catalog.gd"),
	"reward": preload("res://src/configs/level_reward/reward_config.gd"),
	"preset_shapes": preload("res://src/configs/level_preset/preset_shape_catalog.gd"),
	"preset_recipes": preload("res://src/configs/level_preset/preset_recipe_catalog.gd"),
}

# 由多份設定合併成的靜態卡池另外收錄，例如依批次合併的貓牌卡池。
const MERGED_RULES = {"cats": ["CARDS"]}

static func rules_snapshot() -> Dictionary:
	var result := {}
	for key in RULE_SCRIPTS:
		var constants: Dictionary = RULE_SCRIPTS[key].get_script_constant_map()
		var settings := {}
		for name in constants:
			if not constants[name] is Script:
				settings[name] = constants[name]
		for name in MERGED_RULES.get(key, []):
			settings[name] = RULE_SCRIPTS[key].get(name)
		result[key] = settings
	return result
