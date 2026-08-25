class_name EnemyState
extends RefCounted

var unit_id: String = "enemy"
var stage_number: int = 0
var enemy_type_id: String = ""
var enemy_display_name_zh: String = ""
var boss_mechanic_id: String = ""
var boss_mechanic: Dictionary = {}
var max_hp: float = 0.0
var current_hp: float = 0.0
var atk: float = 0.0
var def: float = 0.0
var aps: float = 0.0


func _init(
	stage_data: Dictionary = {},
	default_aps: float = 0.0,
	resolved_boss_mechanic: Dictionary = {}
) -> void:
	stage_number = int(stage_data.get("number", 0))
	enemy_type_id = String(stage_data.get("enemy_type_id", ""))
	enemy_display_name_zh = String(stage_data.get("enemy_display_name_zh", ""))
	boss_mechanic_id = String(stage_data.get("boss_mechanic_id", ""))
	boss_mechanic = resolved_boss_mechanic.duplicate(true)
	max_hp = maxf(0.0, float(stage_data.get("hp", 0.0)))
	current_hp = max_hp
	atk = maxf(0.0, float(stage_data.get("atk", 0.0)))
	def = maxf(0.0, float(stage_data.get("def", 0.0)))
	aps = maxf(0.0, default_aps)


func to_dictionary() -> Dictionary:
	return {
		"unit_id": unit_id,
		"stage_number": stage_number,
		"enemy_type_id": enemy_type_id,
		"enemy_display_name_zh": enemy_display_name_zh,
		"boss_mechanic_id": boss_mechanic_id,
		"boss_mechanic": boss_mechanic.duplicate(true),
		"max_hp": max_hp,
		"current_hp": current_hp,
		"atk": atk,
		"def": def,
		"aps": aps,
	}
