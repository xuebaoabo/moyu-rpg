extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterProgressionResultScript = preload(
	"res://scripts/reward/character_progression_result.gd"
)
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const FailingCharacterStateScript = preload(
	"res://tests/support/failing_character_state.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")

var _core_stats: Dictionary = {}
var _progression: Dictionary = {}
var _equipment_slots: Dictionary = {}
var _growth: Dictionary = {}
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
	_equipment_slots = repository.get_config("equipment_slots")
	_growth = _core_stats["foundation_growth_per_level"]
	var level_rules: Dictionary = _progression["character_level"]
	_minimum_level = int(level_rules["minimum"])
	_maximum_level = int(level_rules["maximum"])
	_progression_math = ProgressionMathScript.new(_progression)

	_test_noop_and_single_level_paths()
	_test_multi_level_foundation_growth()
	_test_existing_exp_normalization()
	_test_global_layer_requirement()
	_test_maximum_level_overflow()
	_test_large_grant_to_maximum()
	_test_cultivation_without_breakthrough()
	_test_validation_failures()
	_test_atomic_rollback()
	_test_result_contract_and_isolation()
	_test_preview_contract()
	_test_config_snapshots_and_rng_boundary()


func _test_noop_and_single_level_paths() -> void:
	var service = _new_service()
	var noop_state = _new_state()
	var noop_result = service.apply_character_growth(noop_state, 0, 0)
	assert_true(noop_result.is_success(), "zero growth is a successful no-op")
	assert_equal(noop_state.level, _minimum_level, "no-op preserves level")
	assert_equal(noop_state.current_exp, 0, "no-op preserves Character EXP")
	assert_equal(noop_state.cultivation, 0, "no-op preserves cultivation")
	assert_equal(noop_result.character_levels_gained, 0, "no-op gains no levels")

	var first_requirement: int = int(
		_progression_math.exp_to_next_level(_minimum_level, 1)
	)
	var insufficient_state = _new_state()
	var insufficient_result = service.apply_character_growth(
		insufficient_state, first_requirement - 1, 0
	)
	assert_true(insufficient_result.is_success(), "insufficient EXP still applies successfully")
	assert_equal(insufficient_state.level, _minimum_level, "insufficient EXP does not level")
	assert_equal(
		insufficient_state.current_exp,
		first_requirement - 1,
		"insufficient EXP accumulates in current_exp"
	)

	var exact_state = _new_state()
	var exact_result = service.apply_character_growth(exact_state, first_requirement, 0)
	assert_true(exact_result.is_success(), "exact requirement succeeds")
	assert_equal(exact_state.level, _minimum_level + 1, "exact requirement gains one level")
	assert_equal(exact_state.current_exp, 0, "exact requirement leaves zero EXP")
	assert_equal(exact_result.character_levels_gained, 1, "result records one gained level")
	_assert_foundation_growth(exact_state, 1, "single level")

	var remainder_state = _new_state()
	var remainder_result = service.apply_character_growth(
		remainder_state, first_requirement + 17, 0
	)
	assert_true(remainder_result.is_success(), "level-up with remainder succeeds")
	assert_equal(remainder_state.level, _minimum_level + 1, "remainder case gains one level")
	assert_equal(remainder_state.current_exp, 17, "EXP remainder is preserved")


func _test_multi_level_foundation_growth() -> void:
	var service = _new_service()
	var state = _new_state()
	var expected_state = _new_state()
	var exp_for_three_levels := _requirements_for_levels(_minimum_level, 3, 1)
	for _level_index in range(3):
		assert_true(
			expected_state.level_up(_growth, _maximum_level),
			"expected sequential level_up succeeds"
		)
	var result = service.apply_character_growth(state, exp_for_three_levels, 0)
	assert_true(result.is_success(), "single grant can gain multiple levels")
	assert_equal(state.level, _minimum_level + 3, "single grant gains three levels")
	assert_equal(result.character_levels_gained, 3, "result records three gained levels")
	assert_equal(state.current_exp, 0, "exact multi-level grant leaves no EXP")
	assert_equal(
		state.foundation_snapshot(),
		expected_state.foundation_snapshot(),
		"multi-level foundation equals sequential CharacterState.level_up calls"
	)
	_assert_foundation_growth(state, 3, "three levels")


func _test_existing_exp_normalization() -> void:
	var service = _new_service()
	var requirement: int = int(
		_progression_math.exp_to_next_level(_minimum_level, 1)
	)
	var combined_state = _new_state()
	combined_state.current_exp = requirement - 10
	var combined_result = service.apply_character_growth(combined_state, 10, 0)
	assert_true(combined_result.is_success(), "existing and new EXP combine")
	assert_equal(combined_state.level, _minimum_level + 1, "combined EXP levels correctly")
	assert_equal(combined_state.current_exp, 0, "combined exact EXP is consumed")
	assert_equal(
		combined_result.character_exp_before,
		requirement - 10,
		"result records existing Character EXP"
	)
	assert_equal(combined_result.character_exp_granted, 10, "result records only newly granted EXP")

	var overfilled_state = _new_state()
	overfilled_state.current_exp = requirement + 9
	var normalized_result = service.apply_character_growth(overfilled_state, 0, 0)
	assert_true(normalized_result.is_success(), "overfilled existing EXP normalizes")
	assert_equal(overfilled_state.level, _minimum_level + 1, "overfilled state gains its due level")
	assert_equal(overfilled_state.current_exp, 9, "overfilled state preserves its remainder")
	assert_equal(normalized_result.character_exp_granted, 0, "normalization needs no new EXP")


func _test_global_layer_requirement() -> void:
	var service = _new_service()
	var state = _new_state()
	state.global_layer = 2
	var layer_two_requirement: int = int(
		_progression_math.exp_to_next_level(_minimum_level, 2)
	)
	assert_true(
		layer_two_requirement
		> _progression_math.exp_to_next_level(_minimum_level, 1),
		"GlobalLayer 2 requirement is higher"
	)
	var first_result = service.apply_character_growth(state, layer_two_requirement - 1, 0)
	assert_true(first_result.is_success(), "layer-two partial EXP applies")
	assert_equal(state.level, _minimum_level, "layer-two requirement prevents early level")
	var second_result = service.apply_character_growth(state, 1, 0)
	assert_true(second_result.is_success(), "final layer-two EXP applies")
	assert_equal(state.level, _minimum_level + 1, "GlobalLayer 2 uses its formal requirement")


func _test_maximum_level_overflow() -> void:
	var service = _new_service()
	var level_99_state = _state_at_level(_maximum_level - 1)
	var final_requirement: int = int(
		_progression_math.exp_to_next_level(
			level_99_state.level, level_99_state.global_layer
		)
	)
	var exact_result = service.apply_character_growth(level_99_state, final_requirement, 0)
	assert_true(exact_result.is_success(), "Lv.99 to maximum succeeds")
	assert_equal(level_99_state.level, _maximum_level, "final requirement reaches maximum")
	assert_equal(level_99_state.current_exp, 0, "maximum level stores zero current EXP")
	assert_equal(exact_result.overflow_exp, 0, "exact final requirement has no overflow")

	var remainder_state = _state_at_level(_maximum_level - 1)
	var remainder_result = service.apply_character_growth(
		remainder_state, final_requirement + 10, 0
	)
	assert_true(remainder_result.is_success(), "final level with overflow succeeds")
	assert_equal(remainder_state.level, _maximum_level, "overflow case reaches maximum")
	assert_equal(remainder_state.current_exp, 0, "overflow is not banked at maximum")
	assert_equal(remainder_result.overflow_exp, 10, "remaining EXP becomes overflow")
	assert_equal(remainder_result.overflow_cultivation, 7, "overflow conversion uses 70 percent floor")
	assert_equal(remainder_state.cultivation, 7, "overflow cultivation is committed")

	var one_exp_state = _state_at_level(_maximum_level)
	var one_exp_result = service.apply_character_growth(one_exp_state, 1, 0)
	assert_true(one_exp_result.is_success(), "maximum-level one EXP succeeds")
	assert_equal(one_exp_result.overflow_exp, 1, "one EXP is explicit overflow")
	assert_equal(one_exp_result.overflow_cultivation, 0, "one EXP floors to zero cultivation")
	assert_equal(one_exp_state.current_exp, 0, "one overflow EXP is discarded after conversion")

	var existing_exp_state = _state_at_level(_maximum_level)
	existing_exp_state.current_exp = 5
	var existing_exp_result = service.apply_character_growth(existing_exp_state, 5, 0)
	assert_true(existing_exp_result.is_success(), "maximum-level existing EXP normalizes")
	assert_equal(existing_exp_result.overflow_exp, 10, "existing and new maximum EXP both overflow")
	assert_equal(existing_exp_result.overflow_cultivation, 7, "combined maximum EXP converts")
	assert_equal(existing_exp_state.current_exp, 0, "maximum-level existing EXP is cleared")


func _test_large_grant_to_maximum() -> void:
	var service = _new_service()
	var state = _new_state()
	var cumulative_requirement: int = int(
		_progression_math.cumulative_character_exp(1)
	)
	var overflow_exp := 101
	var result = service.apply_character_growth(
		state, cumulative_requirement + overflow_exp, 0
	)
	assert_true(result.is_success(), "large grant reaches maximum in one application")
	assert_equal(state.level, _maximum_level, "large grant ends at configured maximum")
	assert_equal(state.current_exp, 0, "large grant banks no EXP at maximum")
	assert_equal(
		result.character_levels_gained,
		_maximum_level - _minimum_level,
		"large grant gains exactly the configured number of levels"
	)
	assert_equal(result.overflow_exp, overflow_exp, "only EXP beyond cumulative requirements overflows")
	assert_equal(result.overflow_cultivation, 70, "large-grant overflow uses formal floor conversion")
	assert_equal(state.cultivation, 70, "large-grant overflow cultivation commits")
	_assert_foundation_growth(
		state, _maximum_level - _minimum_level, "large grant to maximum"
	)


func _test_cultivation_without_breakthrough() -> void:
	var service = _new_service()
	var base_state = _new_state()
	var base_result = service.apply_character_growth(base_state, 0, 23)
	assert_true(base_result.is_success(), "base cultivation applies")
	assert_equal(base_state.cultivation, 23, "base cultivation accumulates")
	assert_equal(base_result.base_cultivation_reward, 23, "result separates base cultivation")
	assert_equal(base_result.overflow_cultivation, 0, "base-only result has no overflow cultivation")
	assert_equal(base_result.total_cultivation_gained, 23, "base-only total is correct")

	var combined_state = _state_at_level(_maximum_level)
	combined_state.cultivation = 11
	var combined_result = service.apply_character_growth(combined_state, 10, 3)
	assert_true(combined_result.is_success(), "base and overflow cultivation combine")
	assert_equal(combined_result.base_cultivation_reward, 3, "combined result retains base amount")
	assert_equal(combined_result.overflow_cultivation, 7, "combined result retains overflow amount")
	assert_equal(combined_result.total_cultivation_gained, 10, "combined cultivation total is correct")
	assert_equal(combined_state.cultivation, 21, "combined cultivation adds to existing value")

	var threshold_state = _new_state()
	threshold_state.cultivation = _progression_math.cultivation_required(1) - 1
	var identity_before := _progression_identity(threshold_state)
	var threshold_result = service.apply_character_growth(threshold_state, 0, 1)
	assert_true(threshold_result.is_success(), "cultivation can reach breakthrough requirement")
	assert_equal(
		threshold_state.cultivation,
		_progression_math.cultivation_required(1),
		"cultivation reaches requirement without being consumed"
	)
	assert_equal(
		_progression_identity(threshold_state),
		identity_before,
		"growth service never performs a layer breakthrough"
	)


func _test_validation_failures() -> void:
	var service = _new_service()
	var null_result = service.apply_character_growth(null, 0, 0)
	assert_false(null_result.is_success(), "null CharacterState is rejected")
	assert_equal(null_result.error, "invalid_character_state", "null state reports explicit error")

	var negative_exp_state = _new_state()
	_assert_failure_preserves_state(
		service, negative_exp_state, -1, 0, "negative Character EXP"
	)
	var negative_cultivation_state = _new_state()
	_assert_failure_preserves_state(
		service, negative_cultivation_state, 0, -1, "negative base cultivation"
	)
	var invalid_current_exp_state = _new_state()
	invalid_current_exp_state.current_exp = -1
	_assert_failure_preserves_state(
		service, invalid_current_exp_state, 0, 0, "negative current Character EXP"
	)
	var invalid_cultivation_state = _new_state()
	invalid_cultivation_state.cultivation = -1
	_assert_failure_preserves_state(
		service, invalid_cultivation_state, 0, 0, "negative CharacterState cultivation"
	)
	for invalid_level in [_minimum_level - 1, _maximum_level + 1]:
		var invalid_level_state = _new_state()
		invalid_level_state.level = invalid_level
		_assert_failure_preserves_state(
			service, invalid_level_state, 0, 0, "out-of-range Character level"
		)

	var missing_minimum := _progression.duplicate(true)
	(missing_minimum["character_level"] as Dictionary).erase("minimum")
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(_core_stats, missing_minimum),
		_new_state(),
		0,
		0,
		"missing minimum level config"
	)
	var reversed_levels := _progression.duplicate(true)
	(reversed_levels["character_level"] as Dictionary)["maximum"] = 0
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(_core_stats, reversed_levels),
		_new_state(),
		0,
		0,
		"invalid maximum level config"
	)
	var missing_rate := _progression.duplicate(true)
	(missing_rate["character_level"] as Dictionary).erase(
		"overflow_exp_to_cultivation_rate"
	)
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(_core_stats, missing_rate),
		_new_state(),
		0,
		0,
		"missing overflow conversion rate"
	)
	var invalid_rate := _progression.duplicate(true)
	(invalid_rate["character_level"] as Dictionary)[
		"overflow_exp_to_cultivation_rate"
	] = 1.1
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(_core_stats, invalid_rate),
		_new_state(),
		0,
		0,
		"invalid overflow conversion rate"
	)
	var missing_growth := _core_stats.duplicate(true)
	(missing_growth["foundation_growth_per_level"] as Dictionary).erase("hp")
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(missing_growth, _progression),
		_new_state(),
		0,
		0,
		"missing foundation growth"
	)
	var invalid_growth := _core_stats.duplicate(true)
	(invalid_growth["foundation_growth_per_level"] as Dictionary)["atk"] = -1.0
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(invalid_growth, _progression),
		_new_state(),
		0,
		0,
		"negative foundation growth"
	)
	var invalid_requirement := _progression.duplicate(true)
	(invalid_requirement["character_level"] as Dictionary)["base_exp"] = 0.0
	_assert_failure_preserves_state(
		CharacterProgressionServiceScript.new(_core_stats, invalid_requirement),
		_new_state(),
		1,
		0,
		"non-positive ProgressionMath requirement"
	)


func _test_atomic_rollback() -> void:
	var service = _new_service()
	var state = FailingCharacterStateScript.new()
	state.level = _minimum_level
	state.current_exp = 0
	state.global_layer = 1
	state.major_realm = "mortal_body"
	state.minor_layer = 1
	state.cultivation = 4
	var initial_stats: Dictionary = _core_stats["initial_stats"]
	state.foundation_hp = float(initial_stats["hp"])
	state.foundation_atk = float(initial_stats["atk"])
	state.foundation_def = float(initial_stats["def"])
	state.profession_id = "warrior"
	state.profession_level = 8
	state.profession_exp = 55
	var before := _state_snapshot(state)
	var exp_for_two_levels := _requirements_for_levels(_minimum_level, 2, 1)
	var result = service.apply_character_growth(state, exp_for_two_levels, 10)
	assert_false(result.is_success(), "unexpected level_up failure rejects the mutation")
	assert_equal(result.error, "level_up_failed", "rollback reports level_up failure")
	assert_equal(_state_snapshot(state), before, "partial level and foundation mutation is rolled back")
	assert_equal(result.character_levels_gained, 0, "failed result reports no committed levels")
	assert_equal(result.total_cultivation_gained, 0, "failed result reports no committed cultivation")


func _test_result_contract_and_isolation() -> void:
	var service = _new_service()
	var state = _new_state()
	state.current_exp = 7
	state.cultivation = 2
	var profession_before := _profession_snapshot(state)
	var first_requirement: int = int(
		_progression_math.exp_to_next_level(_minimum_level, 1)
	)
	var result = service.apply_character_growth(state, first_requirement - 7, 5)
	assert_equal(
		result.get_script(),
		CharacterProgressionResultScript,
		"service returns CharacterProgressionResult"
	)
	assert_true(result.is_success(), "result error is empty on success")
	assert_equal(result.error, "", "successful result has no error")
	assert_equal(result.character_exp_granted, first_requirement - 7, "result records granted EXP")
	assert_equal(result.character_level_before, _minimum_level, "result records level before")
	assert_equal(result.character_level_after, _minimum_level + 1, "result records level after")
	assert_equal(result.character_levels_gained, 1, "result records levels gained")
	assert_equal(result.character_exp_before, 7, "result records EXP before")
	assert_equal(result.character_exp_after, 0, "result records EXP after")
	assert_equal(result.base_cultivation_reward, 5, "result records base cultivation")
	assert_equal(result.overflow_exp, 0, "result records zero overflow")
	assert_equal(result.overflow_cultivation, 0, "result records zero overflow cultivation")
	assert_equal(result.total_cultivation_gained, 5, "result records total cultivation")
	assert_equal(result.cultivation_before, 2, "result records cultivation before")
	assert_equal(result.cultivation_after, 7, "result records cultivation after")
	assert_equal(_profession_snapshot(state), profession_before, "service does not modify Profession state")

	var foundation_before_copy: Dictionary = result.foundation_before
	foundation_before_copy["hp"] = -1.0
	assert_approx(
		float(result.foundation_before["hp"]),
		120.0,
		"foundation_before getter returns a deep copy"
	)
	var serialized: Dictionary = result.to_dictionary()
	(serialized["foundation_after"] as Dictionary)["hp"] = -1.0
	assert_approx(
		float(result.to_dictionary()["foundation_after"]["hp"]),
		126.0,
		"to_dictionary does not expose mutable foundation state"
	)
	assert_true(bool(serialized.get("success")), "serialized result includes success state")


func _test_preview_contract() -> void:
	var service = _new_service()
	var state = _new_state()
	state.current_exp = 7
	state.cultivation = 3
	var before := _state_snapshot(state)
	var grant := _requirements_for_levels(_minimum_level, 3, 1) - 7
	var preview = service.preview_character_growth(state, grant, 5)
	assert_true(preview.is_success(), "Character Growth preview succeeds")
	assert_equal(_state_snapshot(state), before, "Character Growth preview never mutates state")
	var applied = service.apply_character_growth(state, grant, 5)
	assert_true(applied.is_success(), "Character Growth apply after preview succeeds")
	assert_equal(
		applied.to_dictionary(),
		preview.to_dictionary(),
		"Character Growth preview exactly matches the successful apply result"
	)

	var invalid_state = _new_state()
	var invalid_before := _state_snapshot(invalid_state)
	var invalid_preview = service.preview_character_growth(invalid_state, -1, 0)
	assert_false(invalid_preview.is_success(), "invalid Character Growth preview is rejected")
	assert_equal(
		_state_snapshot(invalid_state),
		invalid_before,
		"failed Character Growth preview also leaves state unchanged"
	)


func _test_config_snapshots_and_rng_boundary() -> void:
	var core_copy := _core_stats.duplicate(true)
	var progression_copy := _progression.duplicate(true)
	var service = CharacterProgressionServiceScript.new(core_copy, progression_copy)
	(core_copy["foundation_growth_per_level"] as Dictionary)["hp"] = 999.0
	(progression_copy["character_level"] as Dictionary)["maximum"] = 1
	var state = _new_state()
	var result = service.apply_character_growth(
		state, _progression_math.exp_to_next_level(_minimum_level, 1), 0
	)
	assert_true(result.is_success(), "service owns deep-copied configs")
	assert_equal(state.level, _minimum_level + 1, "mutating injected config does not affect service")
	assert_approx(state.foundation_hp, 126.0, "service keeps original foundation growth snapshot")

	var file := FileAccess.open(
		"res://scripts/reward/character_progression_service.gd", FileAccess.READ
	)
	assert_true(file != null, "service source is readable for RNG boundary check")
	if file != null:
		var source := file.get_as_text()
		assert_false(source.contains("GameRNG"), "service has no GameRNG dependency")
		assert_false(source.contains("randf("), "service does not call random float APIs")
		assert_false(source.contains("randi("), "service does not call random integer APIs")


func _new_service():
	return CharacterProgressionServiceScript.new(_core_stats, _progression)


func _new_state():
	return CharacterStateScript.create_default(
		_core_stats, _progression, _equipment_slots, "warrior"
	)


func _state_at_level(target_level: int):
	var state = _new_state()
	while state.level < target_level:
		if not state.level_up(_growth, _maximum_level):
			break
	return state


func _requirements_for_levels(starting_level: int, level_count: int, global_layer: int) -> int:
	var total := 0
	for level in range(starting_level, starting_level + level_count):
		total += _progression_math.exp_to_next_level(level, global_layer)
	return total


func _assert_foundation_growth(state, levels_gained: int, message: String) -> void:
	var initial_stats: Dictionary = _core_stats["initial_stats"]
	assert_approx(
		state.foundation_hp,
		float(initial_stats["hp"]) + float(_growth["hp"]) * levels_gained,
		"%s applies permanent HP growth" % message
	)
	assert_approx(
		state.foundation_atk,
		float(initial_stats["atk"]) + float(_growth["atk"]) * levels_gained,
		"%s applies permanent ATK growth" % message
	)
	assert_approx(
		state.foundation_def,
		float(initial_stats["def"]) + float(_growth["def"]) * levels_gained,
		"%s applies permanent DEF growth" % message
	)


func _assert_failure_preserves_state(
	service, state, character_exp: int, base_cultivation: int, message: String
) -> void:
	var before := _state_snapshot(state)
	var result = service.apply_character_growth(state, character_exp, base_cultivation)
	assert_false(result.is_success(), "%s is rejected" % message)
	assert_true(not result.error.is_empty(), "%s reports an explicit error" % message)
	assert_equal(_state_snapshot(state), before, "%s leaves CharacterState unchanged" % message)


func _state_snapshot(state) -> Dictionary:
	return {
		"level": state.level,
		"current_exp": state.current_exp,
		"global_layer": state.global_layer,
		"major_realm": state.major_realm,
		"minor_layer": state.minor_layer,
		"cultivation": state.cultivation,
		"foundation": state.foundation_snapshot(),
		"profession": _profession_snapshot(state),
	}


func _progression_identity(state) -> Dictionary:
	return {
		"global_layer": state.global_layer,
		"major_realm": state.major_realm,
		"minor_layer": state.minor_layer,
	}


func _profession_snapshot(state) -> Dictionary:
	return {
		"profession_id": state.profession_id,
		"profession_level": state.profession_level,
		"profession_exp": state.profession_exp,
		"profession_progress": state.profession_progress.duplicate(true),
	}
