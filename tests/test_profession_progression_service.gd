extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const FailingProfessionStateScript = preload(
	"res://tests/support/failing_profession_state.gd"
)
const ProfessionProgressionResultScript = preload(
	"res://scripts/reward/profession_progression_result.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

var _core_stats: Dictionary = {}
var _progression: Dictionary = {}
var _professions: Dictionary = {}
var _equipment_slots: Dictionary = {}
var _minimum_level: int = 0
var _maximum_level: int = 0
var _progression_math


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	_core_stats = repository.get_config("core_stats")
	_progression = repository.get_config("progression")
	_professions = repository.get_config("professions")
	_equipment_slots = repository.get_config("equipment_slots")
	var level_rules: Dictionary = _progression["profession_level"]
	_minimum_level = int(level_rules["minimum"])
	_maximum_level = int(level_rules["alpha_maximum"])
	_progression_math = ProgressionMathScript.new(_progression)

	_test_exp_paths_and_normalization()
	_test_active_and_non_active_mutation()
	_test_cap_and_discarded_exp()
	_test_milestone_crossing_and_stat_integration()
	_test_validation_and_compatibility()
	_test_atomic_rollback()
	_test_result_isolation_and_rng_boundary()
	_test_preview_contract()


func _test_exp_paths_and_normalization() -> void:
	var service = _new_service()
	var first_requirement := _requirement(_minimum_level)

	var insufficient_state = _new_state()
	var insufficient_result = service.apply_profession_growth(
		insufficient_state, "warrior", first_requirement - 1
	)
	assert_true(insufficient_result.is_success(), "insufficient Profession EXP applies")
	assert_equal(insufficient_state.profession_level, _minimum_level, "insufficient EXP gains no level")
	assert_equal(insufficient_state.profession_exp, first_requirement - 1, "insufficient EXP accumulates")

	var exact_state = _new_state()
	var exact_result = service.apply_profession_growth(
		exact_state, "warrior", first_requirement
	)
	assert_true(exact_result.is_success(), "exact Profession EXP requirement succeeds")
	assert_equal(exact_state.profession_level, _minimum_level + 1, "exact grant gains one level")
	assert_equal(exact_state.profession_exp, 0, "exact grant leaves zero EXP")
	assert_equal(exact_result.profession_levels_gained, 1, "result records one profession level")

	var remainder_state = _new_state()
	var remainder_result = service.apply_profession_growth(
		remainder_state, "warrior", first_requirement + 17
	)
	assert_true(remainder_result.is_success(), "Profession level-up with remainder succeeds")
	assert_equal(remainder_state.profession_level, _minimum_level + 1, "remainder grant gains one level")
	assert_equal(remainder_state.profession_exp, 17, "Profession EXP remainder is preserved")

	var multi_state = _new_state()
	var three_level_exp := _requirements_for_levels(_minimum_level, 3)
	var multi_result = service.apply_profession_growth(
		multi_state, "warrior", three_level_exp
	)
	assert_true(multi_result.is_success(), "single Profession EXP grant can gain multiple levels")
	assert_equal(multi_state.profession_level, _minimum_level + 3, "single grant gains three levels")
	assert_equal(multi_state.profession_exp, 0, "exact multi-level grant leaves no EXP")
	assert_equal(multi_result.profession_levels_gained, 3, "result records all gained levels")

	var normalized_state = _new_state()
	assert_true(
		normalized_state.set_profession_progress(
			"warrior", _minimum_level, first_requirement + 9
		),
		"test state accepts non-canonical existing EXP"
	)
	var normalized_result = service.apply_profession_growth(
		normalized_state, "warrior", 0
	)
	assert_true(normalized_result.is_success(), "existing overfilled Profession EXP normalizes")
	assert_equal(normalized_state.profession_level, _minimum_level + 1, "normalization gains due level")
	assert_equal(normalized_state.profession_exp, 9, "normalization preserves remainder")
	assert_equal(normalized_result.profession_exp_granted, 0, "normalization requires no new EXP")


func _test_active_and_non_active_mutation() -> void:
	var service = _new_service()
	var active_state = _new_state()
	var character_before := _character_growth_snapshot(active_state)
	var active_result = service.apply_profession_growth(
		active_state, "warrior", _requirement(_minimum_level)
	)
	assert_true(active_result.is_success(), "active profession growth succeeds")
	assert_equal(active_state.profession_level, _minimum_level + 1, "active level synchronizes")
	assert_equal(active_state.profession_exp, 0, "active EXP synchronizes")
	assert_equal(
		active_state.profession_progress["warrior"],
		{"level": _minimum_level + 1, "exp": 0},
		"active profession_progress synchronizes"
	)
	assert_equal(
		_character_growth_snapshot(active_state),
		character_before,
		"Profession Growth never changes Character growth, cultivation, or foundation"
	)

	var non_active_state = _new_state()
	non_active_state.set_active_profession_progress(7, 44)
	var active_before := _active_profession_snapshot(non_active_state)
	var character_before_non_active := _character_growth_snapshot(non_active_state)
	var non_active_result = service.apply_profession_growth(
		non_active_state, "mage", _requirement(_minimum_level) + 5
	)
	assert_true(non_active_result.is_success(), "non-active profession growth succeeds")
	assert_equal(
		non_active_state.get_profession_progress("mage"),
		{"level": _minimum_level + 1, "exp": 5},
		"non-active profession receives its own EXP"
	)
	assert_equal(
		_active_profession_snapshot(non_active_state),
		active_before,
		"non-active growth does not switch or alter the active profession"
	)
	assert_equal(
		_character_growth_snapshot(non_active_state),
		character_before_non_active,
		"non-active Profession Growth leaves Character growth untouched"
	)


func _test_cap_and_discarded_exp() -> void:
	var service = _new_service()
	var final_requirement := _requirement(_maximum_level - 1)

	var exact_state = _new_state()
	exact_state.set_profession_progress("warrior", _maximum_level - 1, 0)
	var exact_result = service.apply_profession_growth(
		exact_state, "warrior", final_requirement
	)
	assert_true(exact_result.is_success(), "exact final Profession level succeeds")
	assert_equal(exact_state.profession_level, _maximum_level, "exact grant reaches configured Alpha cap")
	assert_equal(exact_state.profession_exp, 0, "cap stores zero Profession EXP")
	assert_equal(exact_result.discarded_profession_exp, 0, "exact cap grant discards no excess")
	assert_equal(
		exact_result.milestones_reached,
		[_maximum_level],
		"parameter-only Lv.30 milestone is recorded without adding passive runtime"
	)

	var excess_state = _new_state()
	excess_state.set_profession_progress("warrior", _maximum_level - 1, 0)
	var excess_result = service.apply_profession_growth(
		excess_state, "warrior", final_requirement + 17
	)
	assert_true(excess_result.is_success(), "final Profession level with excess succeeds")
	assert_equal(excess_state.profession_level, _maximum_level, "excess case reaches cap")
	assert_equal(excess_state.profession_exp, 0, "excess EXP is not banked at cap")
	assert_equal(excess_result.discarded_profession_exp, 17, "cap excess is reported as discarded")

	var capped_state = _new_state()
	capped_state.set_profession_progress("warrior", _maximum_level, 23)
	var capped_result = service.apply_profession_growth(capped_state, "warrior", 7)
	assert_true(capped_result.is_success(), "already-capped non-canonical state normalizes")
	assert_equal(capped_state.profession_level, _maximum_level, "capped level remains unchanged")
	assert_equal(capped_state.profession_exp, 0, "existing cap EXP is cleared")
	assert_equal(
		capped_result.discarded_profession_exp,
		30,
		"existing plus new EXP is fully discarded when already capped"
	)


func _test_milestone_crossing_and_stat_integration() -> void:
	var service = _new_service()
	var state = _new_state()
	state.set_profession_progress("warrior", 9, 0)
	var stats_before: Dictionary = StatCalculatorScript.calculate(
		state, _core_stats, _professions
	)
	var single_result = service.apply_profession_growth(
		state, "warrior", _requirement(9)
	)
	assert_true(single_result.is_success(), "single milestone crossing succeeds")
	assert_equal(single_result.milestones_reached, [10], "crossed Lv.10 milestone is recorded")
	var stats_after: Dictionary = StatCalculatorScript.calculate(
		state, _core_stats, _professions
	)
	assert_approx(stats_before["hp"], 141.6, "pre-milestone stats exclude Warrior Lv.10 modifier")
	assert_approx(stats_after["hp"], 148.68, "updated active profession enables existing milestone modifier")

	var multiple_state = _new_state()
	multiple_state.set_profession_progress("warrior", 9, 0)
	var multiple_result = service.apply_profession_growth(
		multiple_state, "warrior", _requirements_for_levels(9, 12)
	)
	assert_true(multiple_result.is_success(), "multi-milestone crossing succeeds")
	assert_equal(
		multiple_result.milestones_reached,
		[10, 20],
		"one multi-level grant records every crossed milestone in ascending order"
	)

	var no_repeat_state = _new_state()
	no_repeat_state.set_profession_progress("warrior", 10, 0)
	var no_repeat_result = service.apply_profession_growth(
		no_repeat_state, "warrior", _requirement(10)
	)
	assert_true(no_repeat_result.is_success(), "growth after an existing milestone succeeds")
	assert_true(no_repeat_result.milestones_reached.is_empty(), "already reached milestone is not repeated")


func _test_validation_and_compatibility() -> void:
	var service = _new_service()
	assert_equal(
		service.apply_profession_growth(null, "warrior", 0).error,
		"invalid_character_state",
		"null CharacterState is rejected"
	)
	var empty_id_state = _new_state()
	_assert_failure_preserves_state(service, empty_id_state, "", 0, "empty profession id")
	var negative_state = _new_state()
	_assert_failure_preserves_state(service, negative_state, "warrior", -1, "negative Profession EXP")
	var unknown_state = _new_state()
	var unknown_result = service.apply_profession_growth(unknown_state, "unknown", 1)
	assert_false(unknown_result.is_success(), "unknown profession is rejected")
	assert_equal(unknown_result.error, "unknown_profession", "unknown profession reports explicit error")

	var invalid_level_state = _new_state()
	invalid_level_state.profession_level = 0
	invalid_level_state.profession_progress["warrior"] = {"level": 0, "exp": 0}
	_assert_failure_preserves_state(
		service, invalid_level_state, "warrior", 0, "profession level below minimum"
	)
	var invalid_exp_state = _new_state()
	invalid_exp_state.profession_exp = -1
	invalid_exp_state.profession_progress["warrior"] = {"level": 1, "exp": -1}
	_assert_failure_preserves_state(
		service, invalid_exp_state, "warrior", 0, "negative existing Profession EXP"
	)

	var invalid_progression := _progression.duplicate(true)
	(invalid_progression["profession_level"] as Dictionary).erase("alpha_maximum")
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(
			_core_stats, invalid_progression, _professions
		),
		_new_state(),
		"warrior",
		0,
		"missing Alpha profession cap config"
	)
	var invalid_professions := _professions.duplicate(true)
	var invalid_profession: Dictionary = (invalid_professions["professions"] as Array)[0]
	(invalid_profession["milestones"] as Array)[0]["level"] = 10.5
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(
			_core_stats, _progression, invalid_professions
		),
		_new_state(),
		"warrior",
		0,
		"invalid milestone config"
	)

	var legacy_service = CharacterProgressionServiceScript.new(
		_core_stats, _progression
	)
	var character_state = _new_state()
	var character_result = legacy_service.apply_character_growth(
		character_state,
		int(_progression_math.exp_to_next_level(character_state.level, 1)),
		0,
	)
	assert_true(character_result.is_success(), "legacy two-config Character Growth remains valid")
	assert_equal(character_state.level, 2, "legacy constructor still applies Character Growth")
	assert_equal(
		legacy_service.apply_profession_growth(_new_state(), "warrior", 0).error,
		"invalid_config",
		"missing optional professions config only blocks Profession Growth"
	)


func _test_atomic_rollback() -> void:
	var service = _new_service()
	var failing_state = _new_failing_state()
	failing_state.fail_profession_set = true
	var before_failure := _full_state_snapshot(failing_state)
	var failure_result = service.apply_profession_growth(
		failing_state, "mage", _requirement(_minimum_level)
	)
	assert_false(failure_result.is_success(), "set_profession_progress failure rejects mutation")
	assert_equal(failure_result.error, "profession_set_failed", "setter failure reports explicit error")
	assert_equal(
		_full_state_snapshot(failing_state),
		before_failure,
		"setter partial mutation is rolled back exactly"
	)

	var corrupt_state = _new_failing_state()
	corrupt_state.corrupt_profession_set = true
	var before_corruption := _full_state_snapshot(corrupt_state)
	var corruption_result = service.apply_profession_growth(
		corrupt_state, "mage", _requirement(_minimum_level)
	)
	assert_false(corruption_result.is_success(), "commit mismatch rejects mutation")
	assert_equal(corruption_result.error, "commit_state_mismatch", "commit mismatch is explicit")
	assert_equal(
		_full_state_snapshot(corrupt_state),
		before_corruption,
		"commit mismatch restores the exact profession state"
	)


func _test_result_isolation_and_rng_boundary() -> void:
	var service = _new_service()
	var state = _new_state()
	state.set_profession_progress("warrior", 9, 5)
	var result = service.apply_profession_growth(
		state, "warrior", _requirement(9) - 5
	)
	assert_equal(result.get_script(), ProfessionProgressionResultScript, "service returns ProfessionProgressionResult")
	assert_true(result.is_success(), "result reports success")
	assert_equal(result.profession_id, "warrior", "result records profession id")
	assert_equal(result.profession_exp_granted, _requirement(9) - 5, "result records new EXP grant")
	assert_equal(result.profession_level_before, 9, "result records level before")
	assert_equal(result.profession_level_after, 10, "result records level after")
	assert_equal(result.profession_levels_gained, 1, "result records levels gained")
	assert_equal(result.profession_exp_before, 5, "result records EXP before")
	assert_equal(result.profession_exp_after, 0, "result records EXP after")
	assert_equal(result.discarded_profession_exp, 0, "result records discarded EXP")

	var milestones_copy: Array = result.milestones_reached
	milestones_copy.append(99)
	assert_equal(result.milestones_reached, [10], "milestone getter returns an independent array")
	var snapshot: Dictionary = result.to_dictionary()
	(snapshot["milestones_reached"] as Array).append(99)
	assert_equal(
		result.to_dictionary()["milestones_reached"],
		[10],
		"result dictionary does not expose mutable milestone state"
	)
	assert_true(bool(snapshot["success"]), "serialized result includes success state")

	var file := FileAccess.open(
		"res://scripts/reward/character_progression_service.gd", FileAccess.READ
	)
	assert_true(file != null, "progression service source is readable")
	if file != null:
		var source := file.get_as_text()
		assert_false(source.contains("GameRNG"), "Profession Growth has no GameRNG dependency")
		assert_false(source.contains("randf("), "Profession Growth does not call random float APIs")
		assert_false(source.contains("randi("), "Profession Growth does not call random integer APIs")
		assert_false(source.contains("switch_profession"), "Profession Growth never switches active profession")


func _test_preview_contract() -> void:
	var service = _new_service()
	var state = _new_state()
	state.set_profession_progress("mage", 9, 5)
	var before := _full_state_snapshot(state)
	var grant := _requirements_for_levels(9, 12) - 5
	var preview = service.preview_profession_growth(state, "mage", grant)
	assert_true(preview.is_success(), "Profession Growth preview succeeds")
	assert_equal(_full_state_snapshot(state), before, "Profession Growth preview never mutates state")
	var applied = service.apply_profession_growth(state, "mage", grant)
	assert_true(applied.is_success(), "Profession Growth apply after preview succeeds")
	assert_equal(
		applied.to_dictionary(),
		preview.to_dictionary(),
		"Profession Growth preview exactly matches the successful apply result"
	)

	var invalid_state = _new_state()
	var invalid_before := _full_state_snapshot(invalid_state)
	var invalid_preview = service.preview_profession_growth(
		invalid_state, "unknown", 1
	)
	assert_false(invalid_preview.is_success(), "invalid Profession Growth preview is rejected")
	assert_equal(
		_full_state_snapshot(invalid_state),
		invalid_before,
		"failed Profession Growth preview also leaves state unchanged"
	)


func _new_service():
	return CharacterProgressionServiceScript.new(
		_core_stats, _progression, _professions
	)


func _new_state():
	return CharacterStateScript.create_default(
		_core_stats, _progression, _equipment_slots, "warrior"
	)


func _new_failing_state():
	var state = FailingProfessionStateScript.new()
	var initial_stats: Dictionary = _core_stats["initial_stats"]
	state.level = int((_progression["character_level"] as Dictionary)["minimum"])
	state.current_exp = 11
	state.global_layer = 1
	state.major_realm = "mortal_body"
	state.minor_layer = 1
	state.cultivation = 13
	state.foundation_hp = float(initial_stats["hp"])
	state.foundation_atk = float(initial_stats["atk"])
	state.foundation_def = float(initial_stats["def"])
	state.profession_id = "warrior"
	state.profession_level = 7
	state.profession_exp = 33
	state.profession_progress = {
		"warrior": {"level": 7, "exp": 33},
		"mage": {"level": _minimum_level, "exp": 0},
	}
	return state


func _requirement(level: int) -> int:
	return int(_progression_math.profession_exp_to_next(level))


func _requirements_for_levels(starting_level: int, level_count: int) -> int:
	var total := 0
	for level in range(starting_level, starting_level + level_count):
		total += _requirement(level)
	return total


func _assert_failure_preserves_state(
	service, state, profession_id: String, profession_exp: int, message: String
) -> void:
	var before := _full_state_snapshot(state)
	var result = service.apply_profession_growth(state, profession_id, profession_exp)
	assert_false(result.is_success(), "%s is rejected" % message)
	assert_true(not result.error.is_empty(), "%s reports an explicit error" % message)
	assert_equal(_full_state_snapshot(state), before, "%s leaves CharacterState unchanged" % message)


func _active_profession_snapshot(state) -> Dictionary:
	return {
		"profession_id": state.profession_id,
		"profession_level": state.profession_level,
		"profession_exp": state.profession_exp,
	}


func _character_growth_snapshot(state) -> Dictionary:
	return {
		"level": state.level,
		"current_exp": state.current_exp,
		"global_layer": state.global_layer,
		"major_realm": state.major_realm,
		"minor_layer": state.minor_layer,
		"cultivation": state.cultivation,
		"foundation": state.foundation_snapshot(),
	}


func _full_state_snapshot(state) -> Dictionary:
	var snapshot := _character_growth_snapshot(state)
	snapshot["profession_id"] = state.profession_id
	snapshot["profession_level"] = state.profession_level
	snapshot["profession_exp"] = state.profession_exp
	snapshot["profession_progress"] = state.profession_progress.duplicate(true)
	return snapshot
