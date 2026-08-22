class_name ProfessionProgressionResult
extends RefCounted

var error: String = ""
var profession_id: String = ""
var profession_exp_granted: int = 0
var profession_level_before: int = 0
var profession_level_after: int = 0
var profession_levels_gained: int = 0
var profession_exp_before: int = 0
var profession_exp_after: int = 0
var discarded_profession_exp: int = 0

var _milestones_reached: Array = []

var milestones_reached: Array:
	get:
		return _milestones_reached.duplicate(true)
	set(value):
		_milestones_reached = value.duplicate(true)


func _init(
	p_error: String = "",
	p_profession_id: String = "",
	p_profession_exp_granted: int = 0,
	p_profession_level_before: int = 0,
	p_profession_level_after: int = 0,
	p_profession_levels_gained: int = 0,
	p_profession_exp_before: int = 0,
	p_profession_exp_after: int = 0,
	p_discarded_profession_exp: int = 0,
	p_milestones_reached: Array = []
) -> void:
	error = p_error
	profession_id = p_profession_id
	profession_exp_granted = p_profession_exp_granted
	profession_level_before = p_profession_level_before
	profession_level_after = p_profession_level_after
	profession_levels_gained = p_profession_levels_gained
	profession_exp_before = p_profession_exp_before
	profession_exp_after = p_profession_exp_after
	discarded_profession_exp = p_discarded_profession_exp
	_milestones_reached = p_milestones_reached.duplicate(true)


func is_success() -> bool:
	return error.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"error": error,
		"success": is_success(),
		"profession_id": profession_id,
		"profession_exp_granted": profession_exp_granted,
		"profession_level_before": profession_level_before,
		"profession_level_after": profession_level_after,
		"profession_levels_gained": profession_levels_gained,
		"profession_exp_before": profession_exp_before,
		"profession_exp_after": profession_exp_after,
		"discarded_profession_exp": discarded_profession_exp,
		"milestones_reached": _milestones_reached.duplicate(true),
	}
