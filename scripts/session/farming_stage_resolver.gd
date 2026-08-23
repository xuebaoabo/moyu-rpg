class_name FarmingStageResolver
extends RefCounted

const MODE_PROGRESSION := "progression"
const MODE_FARMING := "farming"
const ENEMY_TYPE_NORMAL := "normal"

const ERROR_INVALID_STATE := "invalid_progression_state"
const ERROR_INVALID_STAGE := "invalid_farming_stage"
const ERROR_INVALID_REPOSITORY := "invalid_stage_repository"


func resolve(progression: Dictionary, stage_repository) -> Dictionary:
	if not _valid_stage_repository(stage_repository):
		return _failure(ERROR_INVALID_REPOSITORY, "Stage repository is unavailable")
	for field_id in [
		"highest_cleared_stage",
		"highest_stable_normal_stage",
		"selected_farming_stage_number",
	]:
		if typeof(progression.get(field_id)) != TYPE_INT:
			return _failure(
				ERROR_INVALID_STATE,
				"%s must be an integer" % field_id,
			)

	var highest_cleared_stage := int(progression["highest_cleared_stage"])
	var highest_stable_normal_stage := int(
		progression["highest_stable_normal_stage"]
	)
	var selected_farming_stage_number := int(
		progression["selected_farming_stage_number"]
	)
	if (
		highest_cleared_stage < 0
		or highest_stable_normal_stage < 0
		or selected_farming_stage_number < 0
	):
		return _failure(ERROR_INVALID_STATE, "Progression Stage values cannot be negative")

	var candidate := selected_farming_stage_number
	var source := "selected"
	if candidate == 0:
		candidate = highest_stable_normal_stage
		source = "highest_stable_normal"
	if candidate == 0:
		if highest_cleared_stage != 0:
			return _failure(
				ERROR_INVALID_STATE,
				"Cleared progression requires a stable normal Stage",
			)
		return {
			"success": true,
			"error": "",
			"message": "",
			"has_stage": false,
			"stage_number": 0,
			"source": source,
		}
	if candidate > highest_cleared_stage:
		return _failure(
			ERROR_INVALID_STAGE,
			"Farming Stage %d has not been cleared" % candidate,
		)
	var stage: Dictionary = stage_repository.call("get_stage", candidate)
	if stage.is_empty() or int(stage.get("number", 0)) != candidate:
		return _failure(
			ERROR_INVALID_STAGE,
			"Farming Stage %d does not exist" % candidate,
		)
	if String(stage.get("enemy_type_id", "")) != ENEMY_TYPE_NORMAL:
		return _failure(
			ERROR_INVALID_STAGE,
			"Farming Stage %d must be Normal" % candidate,
		)
	return {
		"success": true,
		"error": "",
		"message": "",
		"has_stage": true,
		"stage_number": candidate,
		"source": source,
	}


func resolve_runtime_stage(
	progression: Dictionary, stage_repository
) -> Dictionary:
	if not _valid_stage_repository(stage_repository):
		return _failure(ERROR_INVALID_REPOSITORY, "Stage repository is unavailable")
	for field_id in [
		"highest_cleared_stage",
		"highest_stable_normal_stage",
		"selected_farming_stage_number",
	]:
		if typeof(progression.get(field_id)) != TYPE_INT:
			return _failure(
				ERROR_INVALID_STATE,
				"%s must be an integer" % field_id,
			)
	if typeof(progression.get("progression_complete")) != TYPE_BOOL:
		return _failure(
			ERROR_INVALID_STATE,
			"progression_complete must be a boolean",
		)
	if typeof(progression.get("online_activity_mode")) != TYPE_STRING:
		return _failure(
			ERROR_INVALID_STATE,
			"online_activity_mode must be a string",
		)

	var stage_numbers_value: Variant = stage_repository.call("get_stage_numbers")
	if typeof(stage_numbers_value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_REPOSITORY, "Stage numbers are unavailable")
	var stage_numbers: Array = stage_numbers_value
	if stage_numbers.is_empty():
		return _failure(ERROR_INVALID_REPOSITORY, "Stage repository is empty")
	var final_stage_number := int(stage_numbers[-1])
	var highest_cleared_stage := int(progression["highest_cleared_stage"])
	var complete := bool(progression["progression_complete"])
	var mode := String(progression["online_activity_mode"])
	if highest_cleared_stage < 0 or highest_cleared_stage > final_stage_number:
		return _failure(ERROR_INVALID_STATE, "highest_cleared_stage is out of range")
	if complete != (highest_cleared_stage == final_stage_number):
		return _failure(
			ERROR_INVALID_STATE,
			"progression_complete conflicts with highest_cleared_stage",
		)
	if mode not in [MODE_PROGRESSION, MODE_FARMING]:
		return _failure(ERROR_INVALID_STATE, "online_activity_mode is invalid")

	var automatic_progression := progression.duplicate(true)
	automatic_progression["selected_farming_stage_number"] = 0
	var automatic_result := resolve(automatic_progression, stage_repository)
	if not bool(automatic_result.get("success", false)):
		return automatic_result
	var farming_result := resolve(progression, stage_repository)
	if not bool(farming_result.get("success", false)):
		return farming_result
	if highest_cleared_stage == 0 and mode != MODE_PROGRESSION:
		return _failure(ERROR_INVALID_STATE, "A new game cannot start in farming mode")

	var runtime_stage_number := 0
	if mode == MODE_FARMING:
		if not bool(farming_result.get("has_stage", false)):
			return _failure(ERROR_INVALID_STATE, "Farming mode requires a resolved Stage")
		runtime_stage_number = int(farming_result["stage_number"])
	elif complete:
		runtime_stage_number = final_stage_number
	else:
		runtime_stage_number = highest_cleared_stage + 1

	var runtime_stage: Dictionary = stage_repository.call(
		"get_stage", runtime_stage_number
	)
	if (
		runtime_stage_number <= 0
		or runtime_stage.is_empty()
		or int(runtime_stage.get("number", 0)) != runtime_stage_number
	):
		return _failure(
			ERROR_INVALID_STAGE,
			"Runtime Stage %d does not exist" % runtime_stage_number,
		)
	return {
		"success": true,
		"error": "",
		"message": "",
		"stage_number": runtime_stage_number,
		"resolved_farming_stage_number": int(
			farming_result.get("stage_number", 0)
		),
		"has_farming_stage": bool(farming_result.get("has_stage", false)),
	}


static func _valid_stage_repository(stage_repository) -> bool:
	return (
		typeof(stage_repository) == TYPE_OBJECT
		and stage_repository != null
		and stage_repository.has_method("get_stage")
		and stage_repository.has_method("get_stage_numbers")
	)


static func _failure(error_id: String, message: String) -> Dictionary:
	return {
		"success": false,
		"error": error_id,
		"message": message,
	}
