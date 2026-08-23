class_name SaveV2Validator
extends RefCounted

const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)
const SaveV1ValidatorScript = preload(
	"res://scripts/save/save_v1_validator.gd"
)

const SAVE_VERSION := 2
const MAX_SAFE_JSON_INTEGER := 9007199254740991

const ERROR_INVALID_CONFIGURATION := "invalid_configuration"
const ERROR_INVALID_DOCUMENT := "invalid_document"
const ERROR_MISSING_FIELD := "missing_field"
const ERROR_UNEXPECTED_FIELD := "unexpected_field"
const ERROR_UNSUPPORTED_VERSION := "unsupported_version"
const ERROR_INVALID_VALUE := "invalid_value"
const ERROR_UNKNOWN_REFERENCE := "unknown_reference"

const TOP_LEVEL_FIELDS: Array[String] = [
	"save_version",
	"saved_at_unix",
	"character",
	"progression",
	"wallet",
	"equipment",
	"gameplay_settings",
]
const PROGRESSION_FIELDS: Array[String] = [
	"highest_cleared_stage",
	"highest_stable_normal_stage",
	"progression_complete",
	"selected_farming_stage_number",
	"online_activity_mode",
]

var _v1_validator
var _stage_repository
var _farming_stage_resolver


func _init(dependencies: Dictionary = {}) -> void:
	_v1_validator = SaveV1ValidatorScript.new(dependencies)
	_stage_repository = dependencies.get("stage_repository")
	_farming_stage_resolver = FarmingStageResolverScript.new()


func validate_and_normalize(document: Variant) -> Dictionary:
	if typeof(document) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_DOCUMENT, "", "Save root must be an object")
	var source: Dictionary = document
	var exact_error := _exact_fields_error(source, TOP_LEVEL_FIELDS, "")
	if not exact_error.is_empty():
		return exact_error

	var version_value: Variant = _integer_value(
		source.get("save_version"), 0, MAX_SAFE_JSON_INTEGER
	)
	if version_value == null:
		return _failure(
			ERROR_INVALID_VALUE,
			"save_version",
			"save_version must be an integer",
		)
	if int(version_value) != SAVE_VERSION:
		return _failure(
			ERROR_UNSUPPORTED_VERSION,
			"save_version",
			"Unsupported save_version %d" % int(version_value),
		)

	var progression_result := _normalize_progression(source.get("progression"))
	if not bool(progression_result.get("success", false)):
		return progression_result
	var normalized_progression: Dictionary = progression_result["data"]
	var runtime_stage_number := int(progression_result["runtime_stage_number"])

	# Save v1 owns the frozen validation rules for every unchanged subtree.  A
	# synthetic historical progression object lets v2 reuse those exact rules
	# without widening or duplicating the v1 schema.
	var common_document := {
		"save_version": SaveV1ValidatorScript.SAVE_VERSION,
		"saved_at_unix": source.get("saved_at_unix"),
		"character": source.get("character"),
		"progression": {
			"current_stage_number": (
				int(normalized_progression["highest_cleared_stage"])
				if bool(normalized_progression["progression_complete"])
				else runtime_stage_number
			),
			"highest_cleared_stage": int(
				normalized_progression["highest_cleared_stage"]
			),
			"highest_stable_normal_stage": int(
				normalized_progression["highest_stable_normal_stage"]
			),
			"progression_complete": bool(
				normalized_progression["progression_complete"]
			),
		},
		"wallet": source.get("wallet"),
		"equipment": source.get("equipment"),
		"gameplay_settings": source.get("gameplay_settings"),
	}
	var common_result: Dictionary = _v1_validator.validate_and_normalize(
		common_document
	)
	if not bool(common_result.get("success", false)):
		return common_result
	var common: Dictionary = common_result["data"]
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": {
			"save_version": SAVE_VERSION,
			"saved_at_unix": int(common["saved_at_unix"]),
			"character": (common["character"] as Dictionary).duplicate(true),
			"progression": normalized_progression.duplicate(true),
			"wallet": (common["wallet"] as Dictionary).duplicate(true),
			"equipment": (common["equipment"] as Dictionary).duplicate(true),
			"gameplay_settings": (
				common["gameplay_settings"] as Dictionary
			).duplicate(true),
		},
	}


func get_profession_ids() -> Array[String]:
	return _v1_validator.get_profession_ids()


func _normalize_progression(value: Variant) -> Dictionary:
	const PATH := "progression"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "progression must be an object")
	var progression: Dictionary = value
	var exact_error := _exact_fields_error(
		progression, PROGRESSION_FIELDS, PATH
	)
	if not exact_error.is_empty():
		return exact_error
	if not _valid_stage_repository():
		return _failure(
			ERROR_INVALID_CONFIGURATION,
			PATH,
			"Stage repository is unavailable or empty",
		)
	var stage_numbers: Array = _stage_repository.call("get_stage_numbers")
	if stage_numbers.is_empty():
		return _failure(
			ERROR_INVALID_CONFIGURATION,
			PATH,
			"Stage repository is unavailable or empty",
		)
	var maximum_stage := int(stage_numbers[-1])
	var cleared_value: Variant = _integer_value(
		progression.get("highest_cleared_stage"), 0, maximum_stage
	)
	var stable_value: Variant = _integer_value(
		progression.get("highest_stable_normal_stage"), 0, maximum_stage
	)
	var selected_value: Variant = _integer_value(
		progression.get("selected_farming_stage_number"), 0, maximum_stage
	)
	if cleared_value == null or stable_value == null or selected_value == null:
		return _failure(
			ERROR_INVALID_VALUE,
			PATH,
			"Invalid progression Stage value",
		)
	var complete_value: Variant = progression.get("progression_complete")
	if typeof(complete_value) != TYPE_BOOL:
		return _failure(
			ERROR_INVALID_VALUE,
			PATH + ".progression_complete",
			"progression_complete must be a boolean",
		)
	var mode_value: Variant = progression.get("online_activity_mode")
	if typeof(mode_value) != TYPE_STRING:
		return _failure(
			ERROR_INVALID_VALUE,
			PATH + ".online_activity_mode",
			"online_activity_mode must be a string",
		)

	var normalized := {
		"highest_cleared_stage": int(cleared_value),
		"highest_stable_normal_stage": int(stable_value),
		"progression_complete": bool(complete_value),
		"selected_farming_stage_number": int(selected_value),
		"online_activity_mode": String(mode_value),
	}
	if (
		int(cleared_value) == 0
		and int(stable_value) != 0
	):
		return _failure(
			ERROR_INVALID_VALUE,
			PATH + ".highest_stable_normal_stage",
			"A new game cannot have a stable normal Stage",
		)
	if int(cleared_value) > 0 and int(stable_value) == 0:
		return _failure(
			ERROR_INVALID_VALUE,
			PATH + ".highest_stable_normal_stage",
			"Cleared progression requires a stable normal Stage",
		)
	var automatic_progression := normalized.duplicate(true)
	automatic_progression["selected_farming_stage_number"] = 0
	var automatic_result: Dictionary = _farming_stage_resolver.resolve(
		automatic_progression, _stage_repository
	)
	if not bool(automatic_result.get("success", false)):
		var automatic_message := String(
			automatic_result.get("message", "Invalid stable normal Stage")
		)
		return _failure(
			(
				ERROR_UNKNOWN_REFERENCE
				if automatic_message.contains("does not exist")
				else ERROR_INVALID_VALUE
			),
			PATH + ".highest_stable_normal_stage",
			automatic_message,
		)

	var runtime_result: Dictionary = _farming_stage_resolver.resolve_runtime_stage(
		normalized, _stage_repository
	)
	if not bool(runtime_result.get("success", false)):
		var message := String(runtime_result.get("message", "Invalid progression state"))
		var path := PATH
		if message.contains("online_activity_mode") or message.contains("farming mode"):
			path = PATH + ".online_activity_mode"
		elif int(selected_value) > 0:
			path = PATH + ".selected_farming_stage_number"
		elif message.contains("stable normal") or message.contains("Farming Stage"):
			path = PATH + ".highest_stable_normal_stage"
		elif message.contains("progression_complete"):
			path = PATH + ".progression_complete"
		var error_id := (
			ERROR_UNKNOWN_REFERENCE
			if message.contains("does not exist")
			else ERROR_INVALID_VALUE
		)
		return _failure(error_id, path, message)
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": normalized,
		"runtime_stage_number": int(runtime_result["stage_number"]),
	}


func _valid_stage_repository() -> bool:
	return (
		typeof(_stage_repository) == TYPE_OBJECT
		and _stage_repository != null
		and _stage_repository.has_method("get_stage")
		and _stage_repository.has_method("get_stage_numbers")
	)


static func _exact_fields_error(
	dictionary: Dictionary, expected_fields: Array[String], path: String
) -> Dictionary:
	var expected: Dictionary = {}
	for field_id in expected_fields:
		expected[field_id] = true
		if not dictionary.has(field_id):
			return _failure(
				ERROR_MISSING_FIELD,
				_join_path(path, field_id),
				"Missing required field '%s'" % field_id,
			)
	for field_id_value in dictionary:
		if (
			typeof(field_id_value) != TYPE_STRING
			and typeof(field_id_value) != TYPE_STRING_NAME
		):
			return _failure(
				ERROR_UNEXPECTED_FIELD,
				path,
				"Object contains a non-string field",
			)
		var field_id := String(field_id_value)
		if not expected.has(field_id):
			return _failure(
				ERROR_UNEXPECTED_FIELD,
				_join_path(path, field_id),
				"Unexpected field '%s'" % field_id,
			)
	return {}


static func _integer_value(value: Variant, minimum: int, maximum: int) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	var numeric := float(value)
	if not is_finite(numeric) or numeric < float(minimum) or numeric > float(maximum):
		return null
	if numeric != floor(numeric):
		return null
	return int(value)


static func _join_path(path: String, field_id: String) -> String:
	return field_id if path.is_empty() else path + "." + field_id


static func _failure(error_id: String, path: String, message: String) -> Dictionary:
	return {
		"success": false,
		"error": error_id,
		"path": path,
		"message": message,
	}
