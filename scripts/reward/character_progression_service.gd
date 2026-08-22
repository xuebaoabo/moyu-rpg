class_name CharacterProgressionService
extends RefCounted

const CharacterProgressionResultScript = preload(
	"res://scripts/reward/character_progression_result.gd"
)
const ProfessionProgressionResultScript = preload(
	"res://scripts/reward/profession_progression_result.gd"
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
const ERROR_INVALID_PROFESSION_ID := "invalid_profession_id"
const ERROR_INVALID_PROFESSION_EXP := "invalid_profession_exp"
const ERROR_UNKNOWN_PROFESSION := "unknown_profession"
const ERROR_INVALID_PROFESSION_LEVEL := "invalid_profession_level"
const ERROR_INVALID_PROFESSION_CURRENT_EXP := "invalid_profession_current_exp"
const ERROR_PROFESSION_SET_FAILED := "profession_set_failed"

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _progression_math


func _init(
	core_stats_config: Dictionary = {},
	progression_config: Dictionary = {},
	professions_config: Dictionary = {}
) -> void:
	_core_stats_config = core_stats_config.duplicate(true)
	_progression_config = progression_config.duplicate(true)
	_professions_config = professions_config.duplicate(true)
	_progression_math = ProgressionMathScript.new(_progression_config)


func apply_character_growth(
	character_state, character_exp: int, base_cultivation: int
) -> CharacterProgressionResultScript:
	var preparation: Dictionary = _prepare_character_growth(
		character_state, character_exp, base_cultivation
	)
	if preparation.has("failure_result"):
		return preparation["failure_result"]
	return _commit_plan(
		character_state,
		character_exp,
		base_cultivation,
		int(preparation["maximum_level"]),
		preparation["state_before"],
		preparation["plan"],
	)


func preview_character_growth(
	character_state, character_exp: int, base_cultivation: int
) -> CharacterProgressionResultScript:
	var preparation: Dictionary = _prepare_character_growth(
		character_state, character_exp, base_cultivation
	)
	if preparation.has("failure_result"):
		return preparation["failure_result"]
	return _character_result_from_plan(
		character_exp,
		base_cultivation,
		preparation["state_before"],
		preparation["plan"],
	)


func _prepare_character_growth(
	character_state, character_exp: int, base_cultivation: int
) -> Dictionary:
	if not _is_character_state_compatible(character_state):
		return {"failure_result": _failure_result(ERROR_INVALID_CHARACTER_STATE)}
	var state_before: Dictionary = _snapshot_state(character_state)
	if character_exp < 0:
		return {
			"failure_result": _failure_result(ERROR_INVALID_CHARACTER_EXP, state_before)
		}
	if base_cultivation < 0:
		return {
			"failure_result": _failure_result(
				ERROR_INVALID_BASE_CULTIVATION, state_before
			)
		}
	var config_error: String = _get_config_error()
	if not config_error.is_empty():
		return {"failure_result": _failure_result(config_error, state_before)}

	var level_rules: Dictionary = _progression_config["character_level"]
	var minimum_level: int = int(level_rules["minimum"])
	var maximum_level: int = int(level_rules["maximum"])
	if character_state.level < minimum_level or character_state.level > maximum_level:
		return {
			"failure_result": _failure_result(
				ERROR_INVALID_CHARACTER_LEVEL, state_before
			)
		}
	if character_state.current_exp < 0:
		return {
			"failure_result": _failure_result(ERROR_INVALID_CURRENT_EXP, state_before)
		}
	if character_state.cultivation < 0:
		return {
			"failure_result": _failure_result(ERROR_INVALID_CULTIVATION, state_before)
		}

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
		return {"failure_result": _failure_result(plan_error, state_before)}
	return {
		"state_before": state_before,
		"maximum_level": maximum_level,
		"plan": plan,
	}


func apply_profession_growth(
	character_state, target_profession_id: String, profession_exp: int
) -> ProfessionProgressionResultScript:
	var preparation: Dictionary = _prepare_profession_growth(
		character_state, target_profession_id, profession_exp
	)
	if preparation.has("failure_result"):
		return preparation["failure_result"]
	return _commit_profession_plan(
		character_state,
		target_profession_id,
		profession_exp,
		preparation["progress_before"],
		preparation["state_before"],
		preparation["plan"],
	)


func preview_profession_growth(
	character_state, target_profession_id: String, profession_exp: int
) -> ProfessionProgressionResultScript:
	var preparation: Dictionary = _prepare_profession_growth(
		character_state, target_profession_id, profession_exp
	)
	if preparation.has("failure_result"):
		return preparation["failure_result"]
	return _profession_result_from_plan(
		target_profession_id,
		profession_exp,
		preparation["progress_before"],
		preparation["plan"],
	)


func _prepare_profession_growth(
	character_state, target_profession_id: String, profession_exp: int
) -> Dictionary:
	if not _is_profession_state_compatible(character_state):
		return {
			"failure_result": _profession_failure_result(ERROR_INVALID_CHARACTER_STATE)
		}
	if target_profession_id.is_empty():
		return {
			"failure_result": _profession_failure_result(ERROR_INVALID_PROFESSION_ID)
		}
	var state_before: Dictionary = _snapshot_profession_state(character_state)
	if profession_exp < 0:
		return {
			"failure_result": _profession_failure_result(
				ERROR_INVALID_PROFESSION_EXP, target_profession_id
			)
		}
	var config_error: String = _get_profession_config_error()
	if not config_error.is_empty():
		return {
			"failure_result": _profession_failure_result(
				config_error, target_profession_id
			)
		}
	var profession: Dictionary = _find_profession(target_profession_id)
	if profession.is_empty():
		return {
			"failure_result": _profession_failure_result(
				ERROR_UNKNOWN_PROFESSION, target_profession_id
			)
		}

	var progress_value: Variant = character_state.get_profession_progress(
		target_profession_id
	)
	if typeof(progress_value) != TYPE_DICTIONARY:
		return {
			"failure_result": _profession_failure_result(
				ERROR_INVALID_PROFESSION_LEVEL, target_profession_id
			)
		}
	var progress_before: Dictionary = progress_value
	if (
		not _is_integer_value(progress_before.get("level"))
		or not _is_integer_value(progress_before.get("exp"))
	):
		return {
			"failure_result": _profession_failure_result(
				ERROR_INVALID_PROFESSION_LEVEL, target_profession_id
			)
		}
	var level_rules: Dictionary = _progression_config["profession_level"]
	var minimum_level: int = int(level_rules["minimum"])
	var maximum_level: int = int(level_rules["alpha_maximum"])
	var level_before: int = int(progress_before["level"])
	var exp_before: int = int(progress_before["exp"])
	if level_before < minimum_level or level_before > maximum_level:
		return {
			"failure_result": _profession_failure_result(
				ERROR_INVALID_PROFESSION_LEVEL,
				target_profession_id,
				progress_before,
			)
		}
	if exp_before < 0:
		return {
			"failure_result": _profession_failure_result(
				ERROR_INVALID_PROFESSION_CURRENT_EXP,
				target_profession_id,
				progress_before,
			)
		}

	var plan: Dictionary = _build_profession_plan(
		level_before,
		exp_before,
		profession_exp,
		maximum_level,
		profession,
	)
	var plan_error: String = String(plan.get("error", ""))
	if not plan_error.is_empty():
		return {
			"failure_result": _profession_failure_result(
				plan_error, target_profession_id, progress_before
			)
		}
	return {
		"state_before": state_before,
		"progress_before": progress_before,
		"plan": plan,
	}


func _build_profession_plan(
	level_before: int,
	exp_before: int,
	profession_exp: int,
	maximum_level: int,
	profession: Dictionary
) -> Dictionary:
	var available_exp: int = exp_before + profession_exp
	if available_exp < exp_before or available_exp < profession_exp:
		return {"error": ERROR_NUMERIC_OVERFLOW}
	var level_after: int = level_before
	var levels_gained: int = 0
	while level_after < maximum_level and available_exp > 0:
		var requirement: int = int(
			_progression_math.profession_exp_to_next(level_after)
		)
		if requirement <= 0:
			return {"error": ERROR_INVALID_EXP_REQUIREMENT}
		if available_exp < requirement:
			break
		available_exp -= requirement
		level_after += 1
		levels_gained += 1

	var exp_after: int = available_exp
	var discarded_exp: int = 0
	if level_after == maximum_level:
		discarded_exp = available_exp
		exp_after = 0
	var milestones_reached: Array = []
	for milestone_value in profession.get("milestones", []):
		var milestone_level: int = int((milestone_value as Dictionary)["level"])
		if level_before < milestone_level and milestone_level <= level_after:
			milestones_reached.append(milestone_level)
	milestones_reached.sort()
	return {
		"error": "",
		"level_after": level_after,
		"levels_gained": levels_gained,
		"exp_after": exp_after,
		"discarded_exp": discarded_exp,
		"milestones_reached": milestones_reached,
	}


func _commit_profession_plan(
	character_state,
	target_profession_id: String,
	profession_exp: int,
	progress_before: Dictionary,
	state_before: Dictionary,
	plan: Dictionary
) -> ProfessionProgressionResultScript:
	if not bool(
		character_state.set_profession_progress(
			target_profession_id,
			int(plan["level_after"]),
			int(plan["exp_after"]),
		)
	):
		_restore_profession_state(character_state, state_before)
		return _profession_failure_result(
			ERROR_PROFESSION_SET_FAILED, target_profession_id, progress_before
		)
	if not _committed_profession_state_matches_plan(
		character_state, target_profession_id, state_before, plan
	):
		_restore_profession_state(character_state, state_before)
		return _profession_failure_result(
			ERROR_COMMIT_STATE_MISMATCH, target_profession_id, progress_before
		)
	return _profession_result_from_plan(
		target_profession_id, profession_exp, progress_before, plan
	)


static func _profession_result_from_plan(
	target_profession_id: String,
	profession_exp: int,
	progress_before: Dictionary,
	plan: Dictionary
) -> ProfessionProgressionResultScript:
	return ProfessionProgressionResultScript.new(
		"",
		target_profession_id,
		profession_exp,
		int(progress_before["level"]),
		int(plan["level_after"]),
		int(plan["levels_gained"]),
		int(progress_before["exp"]),
		int(plan["exp_after"]),
		int(plan["discarded_exp"]),
		plan["milestones_reached"],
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
	return _character_result_from_plan(
		character_exp, base_cultivation, state_before, plan
	)


static func _character_result_from_plan(
	character_exp: int,
	base_cultivation: int,
	state_before: Dictionary,
	plan: Dictionary
) -> CharacterProgressionResultScript:
	return CharacterProgressionResultScript.new(
		"",
		character_exp,
		int(state_before["level"]),
		int(plan["level_after"]),
		int(plan["levels_gained"]),
		int(state_before["current_exp"]),
		int(plan["character_exp_after"]),
		state_before["foundation"],
		plan["foundation_after"],
		base_cultivation,
		int(plan["overflow_exp"]),
		int(plan["overflow_cultivation"]),
		int(plan["total_cultivation_gained"]),
		int(state_before["cultivation"]),
		int(plan["cultivation_after"]),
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


func _get_profession_config_error() -> String:
	var level_rules_value: Variant = _progression_config.get("profession_level")
	if typeof(level_rules_value) != TYPE_DICTIONARY:
		return ERROR_INVALID_CONFIG
	var level_rules: Dictionary = level_rules_value
	if (
		not _is_integer_value(level_rules.get("minimum"))
		or not _is_integer_value(level_rules.get("alpha_maximum"))
		or not _is_number(level_rules.get("base_exp"))
		or not _is_number(level_rules.get("exponent"))
	):
		return ERROR_INVALID_CONFIG
	var minimum_level: int = int(level_rules["minimum"])
	var maximum_level: int = int(level_rules["alpha_maximum"])
	if (
		minimum_level < 1
		or maximum_level < minimum_level
		or float(level_rules["base_exp"]) <= 0.0
		or float(level_rules["exponent"]) < 0.0
	):
		return ERROR_INVALID_CONFIG

	var professions_value: Variant = _professions_config.get("professions")
	if typeof(professions_value) != TYPE_ARRAY:
		return ERROR_INVALID_CONFIG
	var profession_ids: Dictionary = {}
	for profession_value in professions_value:
		if typeof(profession_value) != TYPE_DICTIONARY:
			return ERROR_INVALID_CONFIG
		var profession: Dictionary = profession_value
		var profession_id_value: Variant = profession.get("id")
		if typeof(profession_id_value) != TYPE_STRING:
			return ERROR_INVALID_CONFIG
		var profession_id: String = profession_id_value
		if profession_id.is_empty() or profession_ids.has(profession_id):
			return ERROR_INVALID_CONFIG
		profession_ids[profession_id] = true
		var milestones_value: Variant = profession.get("milestones", [])
		if typeof(milestones_value) != TYPE_ARRAY:
			return ERROR_INVALID_CONFIG
		var milestone_levels: Dictionary = {}
		for milestone_value in milestones_value:
			if typeof(milestone_value) != TYPE_DICTIONARY:
				return ERROR_INVALID_CONFIG
			var milestone: Dictionary = milestone_value
			if not _is_integer_value(milestone.get("level")):
				return ERROR_INVALID_CONFIG
			var milestone_level: int = int(milestone["level"])
			if (
				milestone_level < minimum_level
				or milestone_level > maximum_level
				or milestone_levels.has(milestone_level)
			):
				return ERROR_INVALID_CONFIG
			milestone_levels[milestone_level] = true
	return ""


func _find_profession(target_profession_id: String) -> Dictionary:
	for profession_value in _professions_config.get("professions", []):
		var profession: Dictionary = profession_value
		if String(profession["id"]) == target_profession_id:
			return profession
	return {}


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


static func _committed_profession_state_matches_plan(
	character_state,
	target_profession_id: String,
	state_before: Dictionary,
	plan: Dictionary
) -> bool:
	var actual_progress_value: Variant = character_state.get_profession_progress(
		target_profession_id
	)
	if typeof(actual_progress_value) != TYPE_DICTIONARY:
		return false
	var actual_progress: Dictionary = actual_progress_value
	if (
		int(actual_progress.get("level", -1)) != int(plan["level_after"])
		or int(actual_progress.get("exp", -1)) != int(plan["exp_after"])
		or character_state.profession_id != String(state_before["profession_id"])
	):
		return false
	var target_is_active: bool = target_profession_id == String(state_before["profession_id"])
	var expected_active_level: int = (
		int(plan["level_after"])
		if target_is_active
		else int(state_before["profession_level"])
	)
	var expected_active_exp: int = (
		int(plan["exp_after"])
		if target_is_active
		else int(state_before["profession_exp"])
	)
	if (
		character_state.profession_level != expected_active_level
		or character_state.profession_exp != expected_active_exp
	):
		return false
	var expected_progress: Dictionary = state_before["profession_progress"].duplicate(true)
	expected_progress[target_profession_id] = {
		"level": int(plan["level_after"]),
		"exp": int(plan["exp_after"]),
	}
	return character_state.profession_progress == expected_progress


static func _is_character_state_compatible(character_state) -> bool:
	return (
		typeof(character_state) == TYPE_OBJECT
		and character_state != null
		and character_state.has_method("level_up")
		and character_state.has_method("foundation_snapshot")
	)


static func _is_profession_state_compatible(character_state) -> bool:
	return (
		typeof(character_state) == TYPE_OBJECT
		and character_state != null
		and character_state.has_method("get_profession_progress")
		and character_state.has_method("set_profession_progress")
	)


static func _snapshot_state(character_state) -> Dictionary:
	return {
		"level": character_state.level,
		"current_exp": character_state.current_exp,
		"cultivation": character_state.cultivation,
		"foundation": character_state.foundation_snapshot(),
	}


static func _snapshot_profession_state(character_state) -> Dictionary:
	return {
		"profession_id": character_state.profession_id,
		"profession_level": character_state.profession_level,
		"profession_exp": character_state.profession_exp,
		"profession_progress": character_state.profession_progress.duplicate(true),
	}


static func _restore_state(character_state, snapshot: Dictionary) -> void:
	character_state.level = int(snapshot["level"])
	character_state.current_exp = int(snapshot["current_exp"])
	character_state.cultivation = int(snapshot["cultivation"])
	var foundation: Dictionary = snapshot["foundation"]
	character_state.foundation_hp = float(foundation["hp"])
	character_state.foundation_atk = float(foundation["atk"])
	character_state.foundation_def = float(foundation["def"])


static func _restore_profession_state(character_state, snapshot: Dictionary) -> void:
	character_state.profession_id = String(snapshot["profession_id"])
	character_state.profession_level = int(snapshot["profession_level"])
	character_state.profession_exp = int(snapshot["profession_exp"])
	character_state.profession_progress = snapshot["profession_progress"].duplicate(true)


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


static func _profession_failure_result(
	error: String,
	target_profession_id: String = "",
	progress_before: Dictionary = {}
) -> ProfessionProgressionResultScript:
	if progress_before.is_empty():
		return ProfessionProgressionResultScript.new(error, target_profession_id)
	return ProfessionProgressionResultScript.new(
		error,
		target_profession_id,
		0,
		int(progress_before["level"]),
		int(progress_before["level"]),
		0,
		int(progress_before["exp"]),
		int(progress_before["exp"]),
		0,
		[],
	)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_value(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), roundf(float(value)))
