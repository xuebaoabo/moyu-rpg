extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveV2ValidatorScript = preload(
	"res://scripts/save/save_v2_validator.gd"
)

var _factory
var _environment: Dictionary = {}
var _document: Dictionary = {}


func run() -> void:
	_factory = SaveRuntimeFactoryScript.new()
	_environment = _factory.create(true)
	assert_equal(_environment.get("error", "missing"), "", "Save v3 fixture initializes")
	if not String(_environment.get("error", "")).is_empty():
		return
	var build: Dictionary = _environment["service"].build_save_data(
		_environment["runtime"], 1700000000
	)
	assert_true(build.get("success", false), build.get("message", "Save v3 build failed"))
	if not bool(build.get("success", false)):
		return
	_document = (build["data"] as Dictionary).duplicate(true)
	_test_exact_schema()
	_test_selected_farming_validation()
	_test_stable_normal_consistency()
	_test_runtime_stage_rebuild()


func _test_exact_schema() -> void:
	assert_equal(_document["save_version"], 3, "build_save_data writes Save v3")
	assert_equal(
		_document.keys(),
		[
			"save_version",
			"saved_at_unix",
			"character",
			"progression",
			"wallet",
			"equipment",
			"cultivation",
			"collection",
			"gameplay_settings",
		],
		"Save v3 top-level fields are exact",
	)
	var progression: Dictionary = _document["progression"]
	assert_equal(
		progression.keys(),
		[
			"highest_cleared_stage",
			"highest_stable_normal_stage",
			"progression_complete",
			"selected_farming_stage_number",
			"online_activity_mode",
		],
		"Save v3 progression fields remain exact",
	)
	assert_false(
		progression.has("current_stage_number"),
		"Save v3 does not persist current_stage_number",
	)
	assert_equal(
		progression["selected_farming_stage_number"],
		0,
		"new M8 farming selection defaults to automatic",
	)
	assert_equal(
		progression["online_activity_mode"],
		"progression",
		"new M8 activity mode defaults to progression",
	)
	var serialized_document := JSON.stringify(_document)
	for client_setting_key in [
		"office_mode_enabled",
		"target_presentation_fps",
		"static_presentation_enabled",
	]:
		assert_false(
			serialized_document.contains(client_setting_key),
			"Save v3 excludes Client Settings field %s" % client_setting_key,
		)
	var unknown_top := _copy_document()
	unknown_top["future"] = true
	_assert_invalid(unknown_top, "unknown top-level field")
	var unknown_progression := _copy_document()
	unknown_progression["progression"]["current_stage_number"] = 10
	_assert_invalid(unknown_progression, "unknown progression field")
	var invalid_mode := _copy_document()
	invalid_mode["progression"]["online_activity_mode"] = "idle"
	_assert_invalid(invalid_mode, "invalid activity mode")


func _test_selected_farming_validation() -> void:
	var automatic := _copy_document()
	automatic["progression"]["selected_farming_stage_number"] = 0
	_assert_valid(automatic, "selected farming zero is valid automatic mode")
	var cleared_normal := _copy_document()
	cleared_normal["progression"]["selected_farming_stage_number"] = 8
	_assert_valid(cleared_normal, "cleared Normal selection is valid")
	var uncleared_normal := _copy_document()
	uncleared_normal["progression"]["selected_farming_stage_number"] = 11
	_assert_invalid(uncleared_normal, "uncleared Normal selection")
	var elite := _copy_document()
	elite["progression"]["selected_farming_stage_number"] = 9
	_assert_invalid(elite, "Elite selection")
	var boss := _copy_document()
	boss["progression"]["selected_farming_stage_number"] = 10
	_assert_invalid(boss, "Boss selection")
	var nonexistent := _copy_document()
	nonexistent["progression"]["selected_farming_stage_number"] = 51
	_assert_invalid(nonexistent, "nonexistent selection")


func _test_stable_normal_consistency() -> void:
	var new_game := _progression_document(0, 0, false, 0, "progression")
	_assert_valid(new_game, "new game zero/zero progression")
	var missing_stable := _progression_document(1, 0, false, 0, "progression")
	_assert_invalid(missing_stable, "cleared progression without stable Normal")
	var stable_above_clear := _progression_document(7, 8, false, 0, "progression")
	_assert_invalid(stable_above_clear, "stable Normal above highest clear")
	var stable_elite := _progression_document(9, 9, false, 0, "progression")
	_assert_invalid(stable_elite, "stable Elite")
	var stable_boss := _progression_document(10, 10, false, 0, "progression")
	_assert_invalid(stable_boss, "stable Boss")
	var new_game_farming := _progression_document(0, 0, false, 0, "farming")
	_assert_invalid(new_game_farming, "new game farming mode")


func _test_runtime_stage_rebuild() -> void:
	_assert_runtime_stage(
		_progression_document(0, 0, false, 0, "progression"),
		1,
		"new game rebuilds Stage 1",
	)
	_assert_runtime_stage(
		_progression_document(9, 8, false, 0, "progression"),
		10,
		"progression mode derives highest clear plus one",
	)
	_assert_runtime_stage(
		_progression_document(9, 8, false, 1, "farming"),
		1,
		"farming mode uses explicit Normal selection",
	)
	_assert_runtime_stage(
		_progression_document(9, 8, false, 0, "farming"),
		8,
		"farming automatic mode uses highest stable Normal",
	)
	_assert_runtime_stage(
		_progression_document(50, 48, true, 0, "progression"),
		50,
		"completed progression repeats the final Stage",
	)
	_assert_runtime_stage(
		_progression_document(50, 48, true, 8, "farming"),
		8,
		"completed farming preserves the resolved farming Stage",
	)


func _assert_runtime_stage(
	document: Dictionary, expected_stage: int, label: String
) -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "%s fixture initializes" % label)
	if not String(target.get("error", "")).is_empty():
		return
	var restore: Dictionary = target["service"].restore_data(
		document, target["runtime"]
	)
	assert_true(restore.get("success", false), "%s restores" % label)
	if not bool(restore.get("success", false)):
		return
	var state = target["runtime"]["session_state"]
	assert_equal(state.current_stage_number, expected_stage, label)
	assert_true(state.current_stage_number <= 50, "%s never creates Stage 51" % label)


func _progression_document(
	highest_cleared_stage: int,
	highest_stable_normal_stage: int,
	progression_complete: bool,
	selected_farming_stage_number: int,
	online_activity_mode: String
) -> Dictionary:
	var document := _copy_document()
	document["progression"] = {
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"progression_complete": progression_complete,
		"selected_farming_stage_number": selected_farming_stage_number,
		"online_activity_mode": online_activity_mode,
	}
	return document


func _assert_valid(document: Dictionary, label: String) -> void:
	var result: Dictionary = _environment["service"].encode_data(document)
	assert_true(result.get("success", false), "%s is accepted" % label)


func _assert_invalid(document: Dictionary, label: String) -> void:
	var result: Dictionary = _environment["service"].encode_data(document)
	assert_false(result.get("success", true), "%s is rejected" % label)


func _copy_document() -> Dictionary:
	return _document.duplicate(true)
