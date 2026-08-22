class_name CharacterProgressionService
extends RefCounted

const CharacterProgressionResultScript = preload(
	"res://scripts/reward/character_progression_result.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")

const ERROR_INVALID_CHARACTER_STATE := "invalid_character_state"
const ERROR_INVALID_CHARACTER_EXP := "invalid_character_exp"
const ERROR_INVALID_BASE_CULTIVATION := "invalid_base_cultivation"
const ERROR_INVALID_CONFIG := "invalid_config"
const ERROR_INVALID_CHARACTER_LEVEL := "invalid_character_level"
const ERROR_INVALID_CURRENT_EXP := "invalid_current_exp"
const ERROR_INVALID_CULTIVATION := "invalid_cultivation"
const ERROR_INVALID_EXP_REQUIREMENT := "invalid_exp_requirement"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const ERROR_LEVEL_UP_FAILED := "level_up_failed"
const ERROR_COMMIT_STATE_MISMATCH := "commit_state_mismatch"

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _progression_math


func _init(core_stats_config: Dictionary = {}, progression_config: Dictionary = {}) -> void:
	_core_stats_config = core_stats_config.duplicate(true)
	_progression_config = progression_config.duplicate(true)
	_progression_math = ProgressionMathScript.new(_progression_config)


func apply_character_growth(
	character_state, character_exp: int, base_cultivation: int
) -> CharacterProgressionResultScript:
	if not _is_character_state_compatible(character_state):
		return _failure_result(ERROR_INVALID_CHARACTER_STATE)
	var state_before: Dictionary = _snapshot_state(character_state)
	if character_exp < 0:
		return _failure_result(ERROR_INVALID_CHARACTER_EXP, state_before)
	if base_cultivation < 0:
		return _failure_result(ERROR_INVALID_BASE_CULTIVATION, state_before)
	var config_error: String = _get_config_error()
	if not config_error.is_empty():
		return _failure_result(config_error, state_before)

	var level_rules: Dictionary = _progression_config["character_level"]
	var minimum_level: int = int(level_rules["minimum"])
	var maximum_level: int = int(level_rules["maximum"])
	if character_state.level < minimum_level or character_state.level > maximum_level:
		return _failure_result(ERROR_INVALID_CHARACTER_LEVEL, state_before)
	if character_state.current_exp < 0:
		return _failure_result(ERROR_INVALID_CURRENT_EXP, state_before)
	if character_state.cultivation < 0:
		return _failure_result(ERROR_INVALID_CULTIVATION, state_before)

	var plan: Dictionary = _build_plan(
		character_state,
		character_exp,
		base_cultivation,
		maximum_level,
		float(level_rules["overflow_exp_to_cultivation_rate"]),
		state_before,
	)
	var plan_error: String = String(plan.get("error", ""))
	if not plan_error.is_empty():
		return _failure_result(plan_error, state_before)
	return _commit_plan(
		character_state,
		character_exp,
		base_cultivation,
		maximum_level,
		state_before,
		plan,
	)


func _build_plan(
	character_state,
	character_exp: int,
	base_cultivation: int,
	maximum_level: int,
	overflow_rate: float,
	state_before: Dictionary
) -> Dictionary:
	var available_exp: int = int(character_state.current_exp) + character_exp
	if available_exp < character_state.current_exp or available_exp < character_exp:
		return {"error": ERROR_NUMERIC_OVERFLOW}
	var level_after: int = int(character_state.level)
	var levels_gained: int = 0
	while level_after < maximum_level and available_exp > 0:
		var requirement: int = int(
			_progression_math.exp_to_next_level(
				level_after, character_state.global_layer
			)
		)
		if requirement <= 0:
			return {"error": ERROR_INVALID_EXP_REQUIREMENT}
		if available_exp < requirement:
			break
		available_exp -= requirement
		level_after += 1
		levels_gained += 1

	var character_exp_after: int = available_exp
	var overflow_exp: int = 0
	if level_after == maximum_level:
		overflow_exp = available_exp
		character_exp_after = 0
	var overflow_cultivation: int = floori(float(overflow_exp) * overflow_rate)
	var total_cultivation_gained: int = base_cultivation + overflow_cultivation
	if (
		total_cultivation_gained < base_cultivation
		or total_cultivation_gained < overflow_cultivation
	):
		return {"error": ERROR_NUMERIC_OVERFLOW}
	var cultivation_after: int = int(character_state.cultivation) + total_cultivation_gained
	if cultivation_after < character_state.cultivation:
		return {"error": ERROR_NUMERIC_OVERFLOW}

	var foundation_after: Dictionary = state_before["foundation"].duplicate(true)
	var foundation_growth: Dictionary = _core_stats_config["foundation_growth_per_level"]
	for _level_index in range(levels_gained):
		for stat_id in ["hp", "atk", "def"]:
			foundation_after[stat_id] = (
				float(foundation_after[stat_id]) + float(foundation_growth[stat_id])
			)
	return {
		"error": "",
		"level_after": level_after,
		"levels_gained": levels_gained,
		"character_exp_after": character_exp_after,
		"foundation_after": foundation_after,
		"overflow_exp": overflow_exp,
		"overflow_cultivation": overflow_cultivation,
		"total_cultivation_gained": total_cultivation_gained,
		"cultivation_after": cultivation_after,
	}


func _commit_plan(
	character_state,
	character_exp: int,
	base_cultivation: int,
	maximum_level: int,
	state_before: Dictionary,
	plan: Dictionary
) -> CharacterProgressionResultScript:
	var foundation_growth: Dictionary = _core_stats_config["foundation_growth_per_level"]
	for _level_index in range(int(plan["levels_gained"])):
		if not bool(character_state.level_up(foundation_growth, maximum_level)):
			_restore_state(character_state, state_before)
			return _failure_result(ERROR_LEVEL_UP_FAILED, state_before)
	character_state.current_exp = int(plan["character_exp_after"])
	character_state.cultivation = int(plan["cultivation_after"])
	if not _committed_state_matches_plan(character_state, plan):
		_restore_state(character_state, state_before)
		return _failure_result(ERROR_COMMIT_STATE_MISMATCH, state_before)
	return CharacterProgressionResultScript.new(
		"",
		character_exp,
		int(state_before["level"]),
		character_state.level,
		int(plan["levels_gained"]),
		int(state_before["current_exp"]),
		character_state.current_exp,
		state_before["foundation"],
		character_state.foundation_snapshot(),
		base_cultivation,
		int(plan["overflow_exp"]),
		int(plan["overflow_cultivation"]),
		int(plan["total_cultivation_gained"]),
		int(state_before["cultivation"]),
		character_state.cultivation,
	)


func _get_config_error() -> String:
	var level_rules_value: Variant = _progression_config.get("character_level")
	if typeof(level_rules_value) != TYPE_DICTIONARY:
		return ERROR_INVALID_CONFIG
	var level_rules: Dictionary = level_rules_value
	if (
		not _is_integer_value(level_rules.get("minimum"))
		or not _is_integer_value(level_rules.get("maximum"))
	):
		return ERROR_INVALID_CONFIG
	var minimum_level: int = int(level_rules["minimum"])
	var maximum_level: int = int(level_rules["maximum"])
	if minimum_level < 1 or maximum_level < minimum_level:
		return ERROR_INVALID_CONFIG
	if not _is_number(level_rules.get("overflow_exp_to_cultivation_rate")):
		return ERROR_INVALID_CONFIG
	var overflow_rate: float = float(level_rules["overflow_exp_to_cultivation_rate"])
	if overflow_rate < 0.0 or overflow_rate > 1.0:
		return ERROR_INVALID_CONFIG

	var foundation_growth_value: Variant = _core_stats_config.get(
		"foundation_growth_per_level"
	)
	if typeof(foundation_growth_value) != TYPE_DICTIONARY:
		return ERROR_INVALID_CONFIG
	var foundation_growth: Dictionary = foundation_growth_value
	for stat_id in ["hp", "atk", "def"]:
		if not _is_number(foundation_growth.get(stat_id)):
			return ERROR_INVALID_CONFIG
		if float(foundation_growth[stat_id]) < 0.0:
			return ERROR_INVALID_CONFIG
	return ""


func _committed_state_matches_plan(character_state, plan: Dictionary) -> bool:
	if (
		character_state.level != int(plan["level_after"])
		or character_state.current_exp != int(plan["character_exp_after"])
		or character_state.cultivation != int(plan["cultivation_after"])
	):
		return false
	var actual_foundation: Dictionary = character_state.foundation_snapshot()
	var expected_foundation: Dictionary = plan["foundation_after"]
	for stat_id in ["hp", "atk", "def"]:
		if not is_equal_approx(
			float(actual_foundation.get(stat_id, 0.0)),
			float(expected_foundation.get(stat_id, 0.0)),
		):
			return false
	return true


static func _is_character_state_compatible(character_state) -> bool:
	return (
		typeof(character_state) == TYPE_OBJECT
		and character_state != null
		and character_state.has_method("level_up")
		and character_state.has_method("foundation_snapshot")
	)


static func _snapshot_state(character_state) -> Dictionary:
	return {
		"level": character_state.level,
		"current_exp": character_state.current_exp,
		"cultivation": character_state.cultivation,
		"foundation": character_state.foundation_snapshot(),
	}


static func _restore_state(character_state, snapshot: Dictionary) -> void:
	character_state.level = int(snapshot["level"])
	character_state.current_exp = int(snapshot["current_exp"])
	character_state.cultivation = int(snapshot["cultivation"])
	var foundation: Dictionary = snapshot["foundation"]
	character_state.foundation_hp = float(foundation["hp"])
	character_state.foundation_atk = float(foundation["atk"])
	character_state.foundation_def = float(foundation["def"])


static func _failure_result(
	error: String, state_before: Dictionary = {}
) -> CharacterProgressionResultScript:
	if state_before.is_empty():
		return CharacterProgressionResultScript.new(error)
	return CharacterProgressionResultScript.new(
		error,
		0,
		int(state_before["level"]),
		int(state_before["level"]),
		0,
		int(state_before["current_exp"]),
		int(state_before["current_exp"]),
		state_before["foundation"],
		state_before["foundation"],
		0,
		0,
		0,
		0,
		int(state_before["cultivation"]),
		int(state_before["cultivation"]),
	)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_value(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), roundf(float(value)))
