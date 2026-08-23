class_name SaveV1ToV2Migrator
extends RefCounted

const SaveV1ValidatorScript = preload(
	"res://scripts/save/save_v1_validator.gd"
)
const SaveV2ValidatorScript = preload(
	"res://scripts/save/save_v2_validator.gd"
)

const ERROR_MIGRATION_CONSISTENCY := "migration_consistency_failure"

var _v1_validator
var _v2_validator
var _stage_repository


func _init(dependencies: Dictionary = {}) -> void:
	_v1_validator = SaveV1ValidatorScript.new(dependencies)
	_v2_validator = SaveV2ValidatorScript.new(dependencies)
	_stage_repository = dependencies.get("stage_repository")


func migrate(document: Variant) -> Dictionary:
	var v1_result: Dictionary = _v1_validator.validate_and_normalize(document)
	if not bool(v1_result.get("success", false)):
		return v1_result
	var v1: Dictionary = v1_result["data"]
	var old_progression: Dictionary = v1["progression"]
	var highest_cleared_stage := int(old_progression["highest_cleared_stage"])
	var highest_stable_normal_stage := int(
		old_progression["highest_stable_normal_stage"]
	)
	if highest_cleared_stage > 0 and highest_stable_normal_stage == 0:
		return _failure(
			"progression.highest_stable_normal_stage",
			"A cleared Save v1 requires a stable normal Stage for v2 migration",
		)

	var migrated := {
		"save_version": SaveV2ValidatorScript.SAVE_VERSION,
		"saved_at_unix": int(v1["saved_at_unix"]),
		"character": (v1["character"] as Dictionary).duplicate(true),
		"progression": {
			"highest_cleared_stage": highest_cleared_stage,
			"highest_stable_normal_stage": highest_stable_normal_stage,
			"progression_complete": bool(old_progression["progression_complete"]),
			"selected_farming_stage_number": 0,
			"online_activity_mode": _derive_activity_mode(old_progression),
		},
		"wallet": (v1["wallet"] as Dictionary).duplicate(true),
		"equipment": (v1["equipment"] as Dictionary).duplicate(true),
		"gameplay_settings": (
			v1["gameplay_settings"] as Dictionary
		).duplicate(true),
	}
	return _v2_validator.validate_and_normalize(migrated)


func _derive_activity_mode(old_progression: Dictionary) -> String:
	if bool(old_progression["progression_complete"]):
		return "progression"
	var current_stage_number := int(old_progression["current_stage_number"])
	var highest_cleared_stage := int(old_progression["highest_cleared_stage"])
	var highest_stable_normal_stage := int(
		old_progression["highest_stable_normal_stage"]
	)
	var progression_target_stage := highest_cleared_stage + 1
	if (
		highest_stable_normal_stage <= 0
		or current_stage_number != highest_stable_normal_stage
		or current_stage_number == progression_target_stage
	):
		return "progression"
	if (
		typeof(_stage_repository) != TYPE_OBJECT
		or _stage_repository == null
		or not _stage_repository.has_method("get_stage")
	):
		return "progression"
	var target_stage: Dictionary = _stage_repository.call(
		"get_stage", progression_target_stage
	)
	if (
		target_stage.is_empty()
		or int(target_stage.get("number", 0)) != progression_target_stage
		or String(target_stage.get("enemy_type_id", "")) != "boss"
	):
		return "progression"
	return "farming"


static func _failure(path: String, message: String) -> Dictionary:
	return {
		"success": false,
		"error": ERROR_MIGRATION_CONSISTENCY,
		"path": path,
		"message": message,
	}
