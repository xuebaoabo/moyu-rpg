class_name CharacterProgressionResult
extends RefCounted

var error: String = ""
var character_exp_granted: int = 0
var character_level_before: int = 0
var character_level_after: int = 0
var character_levels_gained: int = 0
var character_exp_before: int = 0
var character_exp_after: int = 0
var base_cultivation_reward: int = 0
var overflow_exp: int = 0
var overflow_cultivation: int = 0
var total_cultivation_gained: int = 0
var cultivation_before: int = 0
var cultivation_after: int = 0

var _foundation_before: Dictionary = {}
var _foundation_after: Dictionary = {}

var foundation_before: Dictionary:
	get:
		return _foundation_before.duplicate(true)
	set(value):
		_foundation_before = value.duplicate(true)

var foundation_after: Dictionary:
	get:
		return _foundation_after.duplicate(true)
	set(value):
		_foundation_after = value.duplicate(true)


func _init(
	p_error: String = "",
	p_character_exp_granted: int = 0,
	p_character_level_before: int = 0,
	p_character_level_after: int = 0,
	p_character_levels_gained: int = 0,
	p_character_exp_before: int = 0,
	p_character_exp_after: int = 0,
	p_foundation_before: Dictionary = {},
	p_foundation_after: Dictionary = {},
	p_base_cultivation_reward: int = 0,
	p_overflow_exp: int = 0,
	p_overflow_cultivation: int = 0,
	p_total_cultivation_gained: int = 0,
	p_cultivation_before: int = 0,
	p_cultivation_after: int = 0
) -> void:
	error = p_error
	character_exp_granted = p_character_exp_granted
	character_level_before = p_character_level_before
	character_level_after = p_character_level_after
	character_levels_gained = p_character_levels_gained
	character_exp_before = p_character_exp_before
	character_exp_after = p_character_exp_after
	_foundation_before = p_foundation_before.duplicate(true)
	_foundation_after = p_foundation_after.duplicate(true)
	base_cultivation_reward = p_base_cultivation_reward
	overflow_exp = p_overflow_exp
	overflow_cultivation = p_overflow_cultivation
	total_cultivation_gained = p_total_cultivation_gained
	cultivation_before = p_cultivation_before
	cultivation_after = p_cultivation_after


func is_success() -> bool:
	return error.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"error": error,
		"success": is_success(),
		"character_exp_granted": character_exp_granted,
		"character_level_before": character_level_before,
		"character_level_after": character_level_after,
		"character_levels_gained": character_levels_gained,
		"character_exp_before": character_exp_before,
		"character_exp_after": character_exp_after,
		"foundation_before": _foundation_before.duplicate(true),
		"foundation_after": _foundation_after.duplicate(true),
		"base_cultivation_reward": base_cultivation_reward,
		"overflow_exp": overflow_exp,
		"overflow_cultivation": overflow_cultivation,
		"total_cultivation_gained": total_cultivation_gained,
		"cultivation_before": cultivation_before,
		"cultivation_after": cultivation_after,
	}
