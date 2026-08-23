extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveV1FixtureScript = preload("res://tests/support/save_v1_fixture.gd")
const SaveV1ToV2MigratorScript = preload(
	"res://scripts/save/save_v1_to_v2_migrator.gd"
)
const SaveV1ValidatorScript = preload(
	"res://scripts/save/save_v1_validator.gd"
)

var _environment: Dictionary = {}
var _base_v2: Dictionary = {}
var _migrator
var _v1_validator


func run() -> void:
	_environment = SaveRuntimeFactoryScript.new().create(true)
	assert_equal(_environment.get("error", "missing"), "", "migration fixture initializes")
	if not String(_environment.get("error", "")).is_empty():
		return
	var build: Dictionary = _environment["service"].build_save_data(
		_environment["runtime"], 1700000000
	)
	assert_true(build.get("success", false), "migration base Save v2 builds")
	if not bool(build.get("success", false)):
		return
	_base_v2 = (build["data"] as Dictionary).duplicate(true)
	_migrator = SaveV1ToV2MigratorScript.new(_environment["save_dependencies"])
	_v1_validator = SaveV1ValidatorScript.new(_environment["save_dependencies"])
	_test_progression_migration_modes()
	_test_new_game_and_completion()
	_test_consistency_and_invalid_v1_failures()


func _test_progression_migration_modes() -> void:
	var normal_progression := _v1_progression(3, 2, 2, false)
	_assert_migration_mode(
		normal_progression,
		"progression",
		"normal v1 progression remains progression",
	)
	var boss_fallback := _v1_progression(8, 9, 8, false)
	var fallback_result := _assert_migration_mode(
		boss_fallback,
		"farming",
		"v1 Boss fallback migrates to farming",
	)
	if bool(fallback_result.get("success", false)):
		assert_equal(
			fallback_result["data"]["progression"]["selected_farming_stage_number"],
			0,
			"v1 Boss fallback migration uses automatic farming selection",
		)
		var target := SaveRuntimeFactoryScript.new().create(false)
		var restored: Dictionary = target["service"].restore_data(
			fallback_result["data"], target["runtime"]
		)
		assert_true(restored.get("success", false), "migrated Boss fallback v2 restores")
		assert_equal(
			target["runtime"]["session_state"].current_stage_number,
			8,
			"migrated Boss fallback restores the resolved stable Normal",
		)
		assert_true(
			target["runtime"]["session_state"].progression_blocked_by_boss,
			"migrated Boss fallback rebuilds legacy continue-challenge compatibility",
		)
	var normal_repeat := _v1_progression(2, 2, 2, false)
	_assert_migration_mode(
		normal_repeat,
		"progression",
		"v1 normal repeat is not guessed as farming",
	)
	var elite_retry := _v1_progression(9, 8, 8, false)
	_assert_migration_mode(
		elite_retry,
		"progression",
		"v1 Elite retry remains progression",
	)


func _test_new_game_and_completion() -> void:
	var new_game := _v1_progression(1, 0, 0, false)
	var new_game_result := _assert_migration_mode(
		new_game,
		"progression",
		"v1 new game migrates to progression",
	)
	if bool(new_game_result.get("success", false)):
		assert_equal(
			new_game_result["data"]["progression"]["highest_stable_normal_stage"],
			0,
			"v1 new game preserves no stable Stage",
		)
	var completed := _v1_progression(50, 50, 48, true)
	var completed_result := _assert_migration_mode(
		completed,
		"progression",
		"completed Stage 50 migrates to progression",
	)
	if bool(completed_result.get("success", false)):
		assert_true(
			completed_result["data"]["progression"]["progression_complete"],
			"Stage 50 completion remains complete",
		)
		var target := SaveRuntimeFactoryScript.new().create(false)
		var restored: Dictionary = target["service"].restore_data(
			completed_result["data"], target["runtime"]
		)
		assert_true(restored.get("success", false), "completed migrated v2 restores")
		assert_equal(
			target["runtime"]["session_state"].current_stage_number,
			50,
			"completed migrated v2 restores final Stage terminal repeat",
		)


func _test_consistency_and_invalid_v1_failures() -> void:
	var missing_stable := _v1_progression(2, 1, 0, false)
	var old_schema_result: Dictionary = _v1_validator.validate_and_normalize(
		missing_stable
	)
	assert_true(
		old_schema_result.get("success", false),
		"historical v1 schema alone accepts cleared progression without stable Normal",
	)
	var migration_result: Dictionary = _migrator.migrate(missing_stable)
	assert_false(
		migration_result.get("success", true),
		"M8 narrow migration rejects cleared progression without stable Normal",
	)
	assert_equal(
		migration_result.get("error"),
		SaveV1ToV2MigratorScript.ERROR_MIGRATION_CONSISTENCY,
		"migration consistency failure is explicit",
	)
	var invalid_v1 := _v1_progression(3, 2, 2, false)
	invalid_v1["progression"]["selected_farming_stage_number"] = 0
	var invalid_result: Dictionary = _migrator.migrate(invalid_v1)
	assert_false(invalid_result.get("success", true), "invalid v1 is rejected before migration")
	assert_equal(
		invalid_result.get("error"),
		SaveV1ValidatorScript.ERROR_UNEXPECTED_FIELD,
		"invalid v1 exposes the historical exact-schema failure",
	)


func _assert_migration_mode(
	v1_document: Dictionary, expected_mode: String, label: String
) -> Dictionary:
	var result: Dictionary = _migrator.migrate(v1_document)
	assert_true(result.get("success", false), "%s succeeds" % label)
	if not bool(result.get("success", false)):
		return result
	assert_equal(result["data"]["save_version"], 2, "%s produces Save v2" % label)
	assert_equal(
		result["data"]["progression"]["online_activity_mode"],
		expected_mode,
		label,
	)
	assert_equal(
		result["data"]["saved_at_unix"],
		1700000000,
		"%s preserves saved_at_unix" % label,
	)
	return result


func _v1_progression(
	current_stage_number: int,
	highest_cleared_stage: int,
	highest_stable_normal_stage: int,
	progression_complete: bool
) -> Dictionary:
	var document := SaveV1FixtureScript.from_v2(
		_base_v2, current_stage_number
	)
	document["progression"] = {
		"current_stage_number": current_stage_number,
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"progression_complete": progression_complete,
	}
	return document
