class_name VictoryRewardContext
extends RefCounted

var battle_serial: int = 0
var stage_number: int = 0
var enemy_type_id: String = ""
var first_progression_clear: bool = false
var profession_id_snapshot: String = ""
var profession_level_snapshot: int = 0
var profession_exp_multiplier_snapshot: float = 1.0
var _stage: Dictionary = {}


func _init(
	p_battle_serial: int = 0,
	p_stage_number: int = 0,
	p_enemy_type_id: String = "",
	p_first_progression_clear: bool = false,
	p_profession_id_snapshot: String = "",
	p_profession_level_snapshot: int = 0,
	p_stage: Dictionary = {},
	p_profession_exp_multiplier_snapshot: float = 1.0
) -> void:
	battle_serial = p_battle_serial
	stage_number = p_stage_number
	enemy_type_id = p_enemy_type_id
	first_progression_clear = p_first_progression_clear
	profession_id_snapshot = p_profession_id_snapshot
	profession_level_snapshot = p_profession_level_snapshot
	profession_exp_multiplier_snapshot = p_profession_exp_multiplier_snapshot
	_stage = p_stage.duplicate(true)


func get_stage() -> Dictionary:
	return _stage.duplicate(true)


func to_dictionary() -> Dictionary:
	return {
		"battle_serial": battle_serial,
		"stage_number": stage_number,
		"enemy_type_id": enemy_type_id,
		"first_progression_clear": first_progression_clear,
		"profession_id_snapshot": profession_id_snapshot,
		"profession_level_snapshot": profession_level_snapshot,
		"profession_exp_multiplier_snapshot": profession_exp_multiplier_snapshot,
		"stage": _stage.duplicate(true),
	}
