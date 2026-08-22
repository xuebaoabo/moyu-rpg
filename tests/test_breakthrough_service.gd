extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BreakthroughResultScript = preload(
	"res://scripts/cultivation/breakthrough_result.gd"
)
const BreakthroughServiceScript = preload(
	"res://scripts/cultivation/breakthrough_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const FailingBreakthroughCharacterStateScript = preload(
	"res://tests/support/failing_breakthrough_character_state.gd"
)
const FailingBreakthroughRollbackServiceScript = preload(
	"res://tests/support/failing_breakthrough_rollback_service.gd"
)
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

var _configs: Dictionary = {}
var _resolver
var _service


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	for config_id in ["core_stats", "progression", "equipment_slots"]:
		_configs[config_id] = repository.get_config(config_id)
	_resolver = RealmLayerResolverScript.new(_configs["progression"])
	_service = BreakthroughServiceScript.new(_configs["progression"])
	_test_evaluation_is_pure_and_data_isolated()
	_test_readiness_and_blockers()
	_test_minor_breakthrough_success_cases()
	_test_long_term_state_is_preserved()
	_test_major_boundaries_and_cap_reject_without_mutation()
	_test_invalid_state_and_config_are_technical_failures()
	_test_commit_failure_and_mismatch_roll_back()
	_test_rollback_mismatch_is_reported()
	_test_result_data_is_isolated()


func _test_evaluation_is_pure_and_data_isolated() -> void:
	var character = _new_character(1, 99, 25000)
	character.profession_level = 19
	character.profession_exp = 876
	var state_before := _snapshot_without_side_effects(character)
	var evaluation = _service.evaluate_minor(character)
	assert_equal(
		_snapshot_without_side_effects(character),
		state_before,
		"Evaluation does not synchronize or mutate CharacterState",
	)
	assert_equal(
		(character.profession_progress["warrior"] as Dictionary).get("level"),
		12,
		"Evaluation avoids CharacterState.to_dictionary active-profession synchronization",
	)
	var blocker_copy: Array = evaluation.blockers
	blocker_copy.append("changed-by-test")
	assert_false(
		evaluation.blockers.has("changed-by-test"),
		"Evaluation blockers are isolated copies",
	)
	var dictionary_copy: Dictionary = evaluation.to_dictionary()
	(dictionary_copy["blockers"] as Array).clear()
	(dictionary_copy["required_materials"] as Array).append({"changed": true})
	(dictionary_copy["current_materials"] as Dictionary)["changed"] = 1
	assert_equal(
		evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM],
		"Evaluation dictionary mutation cannot change blockers",
	)
	assert_equal(evaluation.required_materials, [], "minor Evaluation materials stay empty")
	assert_equal(evaluation.current_materials, {}, "minor current materials stay empty")


func _test_readiness_and_blockers() -> void:
	var level_blocked = _service.evaluate_minor(_new_character(1, 99, 25000))
	assert_equal(
		level_blocked.blockers,
		[BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM],
		"Lv.99 exposes the stable level blocker",
	)
	assert_equal(level_blocked.readiness_percent, 99, "Lv.99 plus full Cultivation is 99% ready")
	assert_false(level_blocked.is_eligible, "Lv.99 is not eligible")

	var cultivation_blocked = _service.evaluate_minor(
		_new_character(1, 100, 12500)
	)
	assert_equal(
		cultivation_blocked.blockers,
		[BreakthroughServiceScript.BLOCKER_CULTIVATION_INSUFFICIENT],
		"insufficient Cultivation exposes the stable blocker",
	)
	assert_equal(
		cultivation_blocked.readiness_percent,
		75,
		"full Level plus half Cultivation is 75% ready",
	)

	var both_blocked = _service.evaluate_minor(_new_character(1, 50, 0))
	assert_equal(
		both_blocked.blockers,
		[
			BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM,
			BreakthroughServiceScript.BLOCKER_CULTIVATION_INSUFFICIENT,
		],
		"blocker order is stable",
	)
	assert_equal(both_blocked.readiness_percent, 25, "half Level and zero Cultivation is 25% ready")

	var eligible = _service.evaluate_minor(_new_character(1, 100, 25000))
	assert_true(eligible.is_eligible, "full explicit requirements are eligible")
	assert_equal(eligible.readiness_percent, 100, "eligible minor breakthrough is exactly 100% ready")
	assert_equal(eligible.blockers, [], "eligible minor breakthrough has no blockers")
	assert_equal(eligible.breakthrough_kind, "minor", "eligible transition is identified as minor")
	assert_equal(eligible.required_level, 100, "required Level comes from progression config")
	assert_equal(eligible.required_cultivation, 25000, "required Cultivation comes from ProgressionMath")


func _test_minor_breakthrough_success_cases() -> void:
	_assert_successful_transition(1, 2, 25000, 0)
	_assert_successful_transition(8, 9, 537479, 123)
	_assert_successful_transition(10, 11, 25017, 17)


func _test_long_term_state_is_preserved() -> void:
	var character = _new_character(2, 100, 40000)
	var equipped_marker := RefCounted.new()
	character.equipped_items["weapon"] = equipped_marker
	character.slot_enhancement_levels["weapon"] = 7
	var before := _snapshot_without_side_effects(character)
	var result = _service.attempt_minor_breakthrough(character)
	assert_true(result.is_success(), "eligible preservation fixture succeeds")
	assert_approx(character.foundation_hp, float(before["foundation_hp"]), "foundation HP is preserved")
	assert_approx(character.foundation_atk, float(before["foundation_atk"]), "foundation ATK is preserved")
	assert_approx(character.foundation_def, float(before["foundation_def"]), "foundation DEF is preserved")
	assert_equal(character.profession_id, before["profession_id"], "active profession is preserved")
	assert_equal(character.profession_level, before["profession_level"], "active profession Level is preserved")
	assert_equal(character.profession_exp, before["profession_exp"], "active profession EXP is preserved")
	assert_equal(character.profession_progress, before["profession_progress"], "all profession progress is preserved")
	assert_true(character.equipped_items["weapon"] == equipped_marker, "equipped item ownership is preserved")
	assert_equal(character.equipped_items, before["equipped_items"], "all equipped slots are preserved")
	assert_equal(character.slot_enhancement_levels, before["slot_enhancement_levels"], "enhancement levels are preserved")


func _test_major_boundaries_and_cap_reject_without_mutation() -> void:
	var major_boundary = _new_character(9, 100, 9999999)
	var major_before := _snapshot_without_side_effects(major_boundary)
	var major_evaluation = _service.evaluate_minor(major_boundary)
	assert_equal(major_evaluation.breakthrough_kind, "major", "Layer 9 next transition is major")
	assert_equal(major_evaluation.target_global_layer, 10, "major boundary still previews resolver next layer")
	assert_equal(
		major_evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_NOT_MINOR_BREAKTHROUGH],
		"minor API rejects cross-major transition",
	)
	assert_equal(major_evaluation.readiness_percent, 0, "major transition has no minor readiness")
	var major_result = _service.attempt_minor_breakthrough(major_boundary)
	assert_true(major_result.is_gameplay_rejection(), "major boundary is a gameplay rejection")
	assert_equal(major_result.cultivation_spent, 0, "gameplay rejection spends no Cultivation")
	assert_equal(major_result.cultivation_after, 9999999, "rejection reports unchanged Cultivation")
	assert_equal(_snapshot_without_side_effects(major_boundary), major_before, "major boundary does not mutate")

	var cap = _new_character(36, 100, 9999999)
	var cap_before := _snapshot_without_side_effects(cap)
	var cap_evaluation = _service.evaluate_minor(cap)
	assert_equal(cap_evaluation.breakthrough_kind, "cap", "Alpha cap is identified")
	assert_equal(
		cap_evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_NO_NEXT_LAYER],
		"Alpha cap exposes no-next-layer blocker",
	)
	var cap_result = _service.attempt_minor_breakthrough(cap)
	assert_true(cap_result.is_gameplay_rejection(), "Alpha cap is a gameplay rejection")
	assert_equal(_snapshot_without_side_effects(cap), cap_before, "Alpha cap does not mutate")


func _test_invalid_state_and_config_are_technical_failures() -> void:
	var inconsistent = _new_character(1, 100, 25000)
	inconsistent.major_realm = "body_refinement"
	var inconsistent_before := _snapshot_without_side_effects(inconsistent)
	var state_evaluation = _service.evaluate_minor(inconsistent)
	assert_equal(
		state_evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_INVALID_STATE],
		"resolver/state mismatch is invalid state",
	)
	var state_result = _service.attempt_minor_breakthrough(inconsistent)
	assert_true(state_result.is_technical_failure(), "invalid state is a technical failure")
	assert_equal(state_result.error, BreakthroughServiceScript.BLOCKER_INVALID_STATE, "invalid state error is stable")
	assert_equal(_snapshot_without_side_effects(inconsistent), inconsistent_before, "invalid state remains unchanged")

	var invalid_progression: Dictionary = _configs["progression"].duplicate(true)
	invalid_progression.erase("character_level")
	var invalid_service = BreakthroughServiceScript.new(invalid_progression)
	var valid_character = _new_character(1, 100, 25000)
	var config_evaluation = invalid_service.evaluate_minor(valid_character)
	assert_equal(
		config_evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_INVALID_CONFIG],
		"invalid progression config exposes stable blocker",
	)
	var config_result = invalid_service.attempt_minor_breakthrough(valid_character)
	assert_true(config_result.is_technical_failure(), "invalid config is a technical failure")
	assert_equal(config_result.error, BreakthroughServiceScript.BLOCKER_INVALID_CONFIG, "invalid config error is stable")

	var malformed_realms: Dictionary = _configs["progression"].duplicate(true)
	(((malformed_realms["major_realms"] as Array)[1]) as Dictionary)["id"] = ""
	var malformed_realm_evaluation = BreakthroughServiceScript.new(
		malformed_realms
	).evaluate_minor(valid_character)
	assert_equal(
		malformed_realm_evaluation.blockers,
		[BreakthroughServiceScript.BLOCKER_INVALID_CONFIG],
		"malformed realm mapping is invalid config rather than a false cap",
	)


func _test_commit_failure_and_mismatch_roll_back() -> void:
	var reject_state = _failing_character(
		FailingBreakthroughCharacterStateScript.MODE_REJECT_AFTER_MUTATION
	)
	var reject_before := _snapshot_without_side_effects(reject_state)
	var reject_result = _service.attempt_minor_breakthrough(reject_state)
	assert_true(reject_result.is_technical_failure(), "primitive rejection is technical")
	assert_equal(reject_result.error, BreakthroughServiceScript.ERROR_COMMIT_REJECTED, "commit rejection is stable")
	assert_equal(_snapshot_without_side_effects(reject_state), reject_before, "partial rejected commit rolls back")

	var mismatch_state = _failing_character(
		FailingBreakthroughCharacterStateScript.MODE_COMMIT_MISMATCH
	)
	var mismatch_before := _snapshot_without_side_effects(mismatch_state)
	var mismatch_result = _service.attempt_minor_breakthrough(mismatch_state)
	assert_true(mismatch_result.is_technical_failure(), "commit mismatch is technical")
	assert_equal(mismatch_result.error, BreakthroughServiceScript.ERROR_COMMIT_STATE_MISMATCH, "commit mismatch is stable")
	assert_equal(_snapshot_without_side_effects(mismatch_state), mismatch_before, "commit mismatch rolls back exactly")


func _test_rollback_mismatch_is_reported() -> void:
	var character = _failing_character(
		FailingBreakthroughCharacterStateScript.MODE_REJECT_AFTER_MUTATION
	)
	var before := _snapshot_without_side_effects(character)
	var failing_service = FailingBreakthroughRollbackServiceScript.new(
		_configs["progression"]
	)
	var result = failing_service.attempt_minor_breakthrough(character)
	assert_true(result.is_technical_failure(), "rollback mismatch is technical")
	assert_equal(result.error, BreakthroughServiceScript.ERROR_ROLLBACK_FAILED, "rollback mismatch is stable")
	assert_false(_snapshot_without_side_effects(character) == before, "injected rollback failure remains detectable")


func _test_result_data_is_isolated() -> void:
	var character = _new_character(1, 100, 26000)
	var result = _service.attempt_minor_breakthrough(character)
	assert_equal(result.status, BreakthroughResultScript.STATUS_SUCCESS, "result exposes stable success status")
	var evaluation_copy: Dictionary = result.evaluation
	evaluation_copy["source_global_layer"] = 999
	(result.state_before["profession_progress"] as Dictionary).clear()
	var dictionary_copy: Dictionary = result.to_dictionary()
	(dictionary_copy["evaluation"] as Dictionary)["target_global_layer"] = 999
	(dictionary_copy["state_after"] as Dictionary)["cultivation"] = 999
	assert_equal(result.evaluation.get("source_global_layer"), 1, "Result Evaluation is isolated")
	assert_equal(result.evaluation.get("target_global_layer"), 2, "Result dictionary cannot mutate Evaluation")
	assert_false(result.state_before["profession_progress"].is_empty(), "Result state_before is isolated")
	assert_equal(result.state_after.get("cultivation"), 1000, "Result state_after is isolated")
	assert_true(result.is_success(), "success helper is stable")
	assert_false(result.is_gameplay_rejection(), "success is not gameplay rejection")
	assert_false(result.is_technical_failure(), "success is not technical failure")


func _assert_successful_transition(
	source_global_layer: int,
	target_global_layer: int,
	cultivation_before: int,
	expected_cultivation_after: int
) -> void:
	var character = _new_character(source_global_layer, 100, cultivation_before)
	var source_mapping: Dictionary = _resolver.resolve(source_global_layer)
	var target_mapping: Dictionary = _resolver.resolve(target_global_layer)
	var requirement := int(
		_service.evaluate_minor(character).required_cultivation
	)
	var result = _service.attempt_minor_breakthrough(character)
	assert_true(result.is_success(), "minor transition %d succeeds" % source_global_layer)
	assert_equal(character.global_layer, target_global_layer, "global layer advances exactly once")
	assert_equal(character.major_realm, target_mapping["major_realm_id"], "target realm comes from resolver")
	assert_equal(character.minor_layer, target_mapping["minor_layer"], "target minor layer comes from resolver")
	assert_equal(character.major_realm, source_mapping["major_realm_id"], "minor transition stays in same realm")
	assert_equal(character.level, 1, "successful breakthrough resets Level to config minimum")
	assert_equal(character.current_exp, 0, "successful breakthrough resets current EXP")
	assert_equal(character.cultivation, expected_cultivation_after, "successful breakthrough preserves excess Cultivation")
	assert_equal(result.cultivation_spent, requirement, "Result reports exact Cultivation spend")
	assert_equal(result.cultivation_after, expected_cultivation_after, "Result reports Cultivation after")


func _new_character(global_layer: int, level: int, cultivation: int):
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var mapping: Dictionary = _resolver.resolve(global_layer)
	character.global_layer = global_layer
	character.major_realm = String(mapping.get("major_realm_id", ""))
	character.minor_layer = int(mapping.get("minor_layer", 0))
	character.level = level
	character.current_exp = 777
	character.cultivation = cultivation
	character.foundation_hp = 1234.5
	character.foundation_atk = 234.5
	character.foundation_def = 34.5
	character.set_active_profession_progress(12, 345)
	character.set_profession_progress("mage", 8, 901)
	character.slot_enhancement_levels["weapon"] = 4
	return character


func _failing_character(failure_mode: String):
	var source = _new_character(1, 100, 26000)
	var character = FailingBreakthroughCharacterStateScript.new()
	character.copy_from(source, 1)
	character.failure_mode = failure_mode
	return character


func _snapshot_without_side_effects(character) -> Dictionary:
	return {
		"level": character.level,
		"current_exp": character.current_exp,
		"global_layer": character.global_layer,
		"major_realm": character.major_realm,
		"minor_layer": character.minor_layer,
		"cultivation": character.cultivation,
		"foundation_hp": character.foundation_hp,
		"foundation_atk": character.foundation_atk,
		"foundation_def": character.foundation_def,
		"profession_id": character.profession_id,
		"profession_level": character.profession_level,
		"profession_exp": character.profession_exp,
		"profession_progress": character.profession_progress.duplicate(true),
		"equipped_items": character.equipped_items.duplicate(true),
		"slot_enhancement_levels": character.slot_enhancement_levels.duplicate(true),
	}
