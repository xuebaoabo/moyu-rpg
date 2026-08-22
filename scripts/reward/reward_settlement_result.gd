class_name RewardSettlementResult
extends RefCounted

var error: String = ""
var error_source: String = ""
var battle_serial: int = 0
var stage_number: int = 0
var enemy_type_id: String = ""
var first_progression_clear: bool = false
var profession_id_snapshot: String = ""
var profession_level_snapshot: int = 0
var gold_before: int = 0
var gold_after: int = 0
var gold_gained: int = 0

var _grant: Dictionary = {}
var _character_progression: Dictionary = {}
var _profession_progression: Dictionary = {}
var _materials_before: Dictionary = {}
var _materials_after: Dictionary = {}
var _materials_gained: Dictionary = {}

var grant: Dictionary:
	get:
		return _grant.duplicate(true)
	set(value):
		_grant = value.duplicate(true)

var character_progression: Dictionary:
	get:
		return _character_progression.duplicate(true)
	set(value):
		_character_progression = value.duplicate(true)

var profession_progression: Dictionary:
	get:
		return _profession_progression.duplicate(true)
	set(value):
		_profession_progression = value.duplicate(true)

var materials_before: Dictionary:
	get:
		return _materials_before.duplicate(true)
	set(value):
		_materials_before = value.duplicate(true)

var materials_after: Dictionary:
	get:
		return _materials_after.duplicate(true)
	set(value):
		_materials_after = value.duplicate(true)

var materials_gained: Dictionary:
	get:
		return _materials_gained.duplicate(true)
	set(value):
		_materials_gained = value.duplicate(true)


func _init(
	p_error: String = "",
	p_error_source: String = "",
	p_battle_serial: int = 0,
	p_stage_number: int = 0,
	p_enemy_type_id: String = "",
	p_first_progression_clear: bool = false,
	p_profession_id_snapshot: String = "",
	p_grant: Dictionary = {},
	p_character_progression: Dictionary = {},
	p_profession_progression: Dictionary = {},
	p_gold_before: int = 0,
	p_gold_after: int = 0,
	p_gold_gained: int = 0,
	p_profession_level_snapshot: int = 0,
	p_materials_before: Dictionary = {},
	p_materials_after: Dictionary = {},
	p_materials_gained: Dictionary = {}
) -> void:
	error = p_error
	error_source = p_error_source
	battle_serial = p_battle_serial
	stage_number = p_stage_number
	enemy_type_id = p_enemy_type_id
	first_progression_clear = p_first_progression_clear
	profession_id_snapshot = p_profession_id_snapshot
	profession_level_snapshot = p_profession_level_snapshot
	_grant = p_grant.duplicate(true)
	_character_progression = p_character_progression.duplicate(true)
	_profession_progression = p_profession_progression.duplicate(true)
	gold_before = p_gold_before
	gold_after = p_gold_after
	gold_gained = p_gold_gained
	_materials_before = p_materials_before.duplicate(true)
	_materials_after = p_materials_after.duplicate(true)
	_materials_gained = p_materials_gained.duplicate(true)


func is_success() -> bool:
	return error.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"error": error,
		"error_source": error_source,
		"success": is_success(),
		"battle_serial": battle_serial,
		"stage_number": stage_number,
		"enemy_type_id": enemy_type_id,
		"first_progression_clear": first_progression_clear,
		"profession_id_snapshot": profession_id_snapshot,
		"profession_level_snapshot": profession_level_snapshot,
		"grant": _grant.duplicate(true),
		"character_progression": _character_progression.duplicate(true),
		"profession_progression": _profession_progression.duplicate(true),
		"gold_before": gold_before,
		"gold_after": gold_after,
		"gold_gained": gold_gained,
		"materials_before": _materials_before.duplicate(true),
		"materials_after": _materials_after.duplicate(true),
		"materials_gained": _materials_gained.duplicate(true),
	}
