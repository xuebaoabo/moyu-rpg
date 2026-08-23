extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const FailingSlotEnhancementStateScript = preload(
	"res://tests/support/failing_slot_enhancement_state.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SlotEnhancementResultScript = preload(
	"res://scripts/equipment/slot_enhancement_result.gd"
)
const SlotEnhancementServiceScript = preload(
	"res://scripts/equipment/slot_enhancement_service.gd"
)
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

var _configs: Dictionary = {}
var _equipment_repository
var _feature_unlock_resolver


class CountingRng:
	extends RefCounted
	var next_float_calls: int = 0
	var next_seed_calls: int = 0

	func next_float() -> float:
		next_float_calls += 1
		return 0.5

	func next_seed() -> int:
		next_seed_calls += 1
		return 1


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in ["core_stats", "progression", "equipment", "equipment_slots", "resources"]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_feature_unlock_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_feature_unlock_resolver.is_valid(), "formal feature resolver is valid")
	if not _equipment_repository.is_valid() or not _feature_unlock_resolver.is_valid():
		return

	_test_evaluation_is_pure_and_uses_global_layer()
	_test_data_driven_feature_gate()
	_test_invalid_slot_and_empty_slot_enhancement()
	_test_cost_and_multiplier_boundaries()
	_test_cap_transition_and_rejection()
	_test_insufficient_resource_rejections()
	_test_successful_atomic_commit_preserves_other_state()
	_test_wallet_commit_failures_rollback()
	_test_state_commit_failures_rollback()
	_test_post_commit_mismatch_rolls_back()
	_test_rollback_failures_are_explicit()
	_test_invalid_dependency_is_technical()
	_test_result_and_evaluation_snapshots_are_isolated()
	_test_enhancement_does_not_consume_rng()


func _test_evaluation_is_pure_and_uses_global_layer() -> void:
	var context := _new_context(null, null, null, 1)
	_seed_wallet(context.wallet, 1000, 100)
	context.character.slot_enhancement_levels["weapon"] = 40
	var state_before: Dictionary = context.state.levels_snapshot()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var evaluation = context.service.evaluate(EquipmentSlotScript.WEAPON)
	assert_equal(evaluation.slot, EquipmentSlotScript.WEAPON, "Evaluation exposes the requested slot")
	assert_equal(evaluation.slot_id, "weapon", "Evaluation exposes the stable slot id")
	assert_equal(evaluation.current_level, 0, "Evaluation reads independent production state")
	assert_equal(evaluation.next_level, 1, "Evaluation exposes the next level")
	assert_approx(evaluation.current_multiplier, 1.0, "Evaluation exposes current multiplier")
	assert_approx(evaluation.next_multiplier, 1.02, "Evaluation exposes next multiplier")
	assert_equal(evaluation.gold_cost, 100, "Evaluation reads N=0 Gold cost")
	assert_equal(evaluation.equipment_essence_cost, 2, "Evaluation reads N=0 Essence cost")
	assert_false(evaluation.feature_unlocked, "凡体一层 is feature locked")
	assert_true(evaluation.has_enough_gold, "Evaluation reports sufficient Gold")
	assert_true(evaluation.has_enough_equipment_essence, "Evaluation reports sufficient Essence")
	assert_false(evaluation.is_at_cap, "+0 is not at cap")
	assert_false(evaluation.is_eligible, "locked Evaluation is not eligible")
	assert_equal(evaluation.blockers, [SlotEnhancementServiceScript.BLOCKER_FEATURE_LOCKED], "locked blocker is stable")
	assert_equal(context.state.levels_snapshot(), state_before, "Evaluation does not mutate enhancement state")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "Evaluation does not mutate Wallet")
	assert_equal(context.character.slot_enhancement_levels["weapon"], 40, "Evaluation ignores CharacterState legacy enhancement")
	var locked_result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(locked_result.is_gameplay_rejection(), "feature locked attempt is gameplay rejection")
	assert_equal(locked_result.error, SlotEnhancementServiceScript.BLOCKER_FEATURE_LOCKED, "feature locked result is stable")
	assert_equal(locked_result.level_after, 0, "feature locked Result reports actual unchanged level")
	assert_equal(context.state.levels_snapshot(), state_before, "feature locked attempt changes no level")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "feature locked attempt consumes nothing")

	context.character.global_layer = 10
	context.character.major_realm = "mortal_body"
	var unlocked = context.service.evaluate(EquipmentSlotScript.WEAPON)
	assert_true(unlocked.feature_unlocked, "global_layer 10 unlocks even with stale realm name")
	assert_true(unlocked.is_eligible, "炼体一层 with resources is eligible")


func _test_data_driven_feature_gate() -> void:
	var progression: Dictionary = _configs["progression"].duplicate(true)
	var unlocks: Array = progression["feature_unlocks"]
	(unlocks[0] as Dictionary)["minimum_global_layer"] = 19
	var resolver = FeatureUnlockResolverScript.new(progression)
	var context := _new_context(null, null, resolver, 10)
	_seed_wallet(context.wallet, 1000, 100)
	assert_false(context.service.evaluate(EquipmentSlotScript.WEAPON).feature_unlocked, "Service follows changed unlock data")
	context.character.global_layer = 19
	assert_true(context.service.evaluate(EquipmentSlotScript.WEAPON).feature_unlocked, "Service unlocks at changed global_layer")


func _test_invalid_slot_and_empty_slot_enhancement() -> void:
	var invalid_context := _new_context()
	_seed_wallet(invalid_context.wallet, 1000, 100)
	var state_before: Dictionary = invalid_context.state.levels_snapshot()
	var wallet_before: Dictionary = invalid_context.wallet.to_dictionary()
	var evaluation = invalid_context.service.evaluate(EquipmentSlotScript.INVALID)
	assert_equal(evaluation.blockers, [SlotEnhancementServiceScript.BLOCKER_INVALID_SLOT], "invalid slot has a stable blocker")
	var rejected = invalid_context.service.enhance(EquipmentSlotScript.INVALID)
	assert_true(rejected.is_gameplay_rejection(), "invalid slot is a gameplay rejection")
	assert_equal(rejected.error, SlotEnhancementServiceScript.BLOCKER_INVALID_SLOT, "invalid slot result is stable")
	assert_equal(invalid_context.state.levels_snapshot(), state_before, "invalid slot preserves all levels")
	assert_equal(invalid_context.wallet.to_dictionary(), wallet_before, "invalid slot consumes nothing")

	var empty_context := _new_context()
	_seed_wallet(empty_context.wallet, 1000, 100)
	var result = empty_context.service.enhance(EquipmentSlotScript.RING)
	assert_true(result.is_success(), "an empty equipment slot can be enhanced")
	assert_equal(empty_context.state.get_level(EquipmentSlotScript.RING), 1, "empty slot advances exactly once")


func _test_cost_and_multiplier_boundaries() -> void:
	var context := _new_context()
	_set_level(context.state, EquipmentSlotScript.WEAPON, 9)
	_seed_wallet(context.wallet, 1000, 100)
	var evaluation = context.service.evaluate(EquipmentSlotScript.WEAPON)
	assert_equal(evaluation.current_level, 9, "+9 Evaluation reads current level")
	assert_equal(evaluation.next_level, 10, "+9 Evaluation targets +10")
	assert_equal(evaluation.gold_cost, 443, "+9 to +10 uses N=9 Gold cost")
	assert_equal(evaluation.equipment_essence_cost, 6, "+9 to +10 uses N=9 Essence cost")
	assert_approx(evaluation.current_multiplier, 1.18, "+9 multiplier has no interval bonus")
	assert_approx(evaluation.next_multiplier, 1.25, "+10 multiplier includes first interval bonus")
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_success(), "+9 to +10 succeeds")
	assert_equal(context.state.get_level(EquipmentSlotScript.WEAPON), 10, "target reaches +10")
	assert_approx(context.service.evaluate(EquipmentSlotScript.WEAPON).current_multiplier, 1.25, "+10 current multiplier remains exact")


func _test_cap_transition_and_rejection() -> void:
	var context := _new_context()
	_set_level(context.state, EquipmentSlotScript.WEAPON, 49)
	_seed_wallet(context.wallet, 332826, 517)
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_success(), "+49 to +50 succeeds")
	assert_equal(result.gold_spent, 332826, "+49 transaction spends exact Gold")
	assert_equal(result.equipment_essence_spent, 517, "+49 transaction spends exact Essence")
	assert_equal(context.state.get_level(EquipmentSlotScript.WEAPON), 50, "successful cap transition reaches +50")
	var state_at_cap: Dictionary = context.state.levels_snapshot()
	var wallet_at_cap: Dictionary = context.wallet.to_dictionary()
	var cap_evaluation = context.service.evaluate(EquipmentSlotScript.WEAPON)
	assert_true(cap_evaluation.is_at_cap, "+50 Evaluation reports cap")
	assert_equal(cap_evaluation.next_level, -1, "cap has no next level")
	assert_approx(cap_evaluation.current_multiplier, 2.25, "+50 multiplier is exact")
	assert_equal(cap_evaluation.blockers, [SlotEnhancementServiceScript.BLOCKER_AT_MAXIMUM], "cap blocker is stable")
	var rejected = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(rejected.is_gameplay_rejection(), "+50 request is gameplay rejection")
	assert_equal(rejected.error, SlotEnhancementServiceScript.BLOCKER_AT_MAXIMUM, "cap result error is stable")
	assert_equal(context.state.levels_snapshot(), state_at_cap, "cap rejection changes no level")
	assert_equal(context.wallet.to_dictionary(), wallet_at_cap, "cap rejection consumes nothing")


func _test_insufficient_resource_rejections() -> void:
	var cases := [
		{
			"gold": 99,
			"essence": 2,
			"blockers": [SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_GOLD],
			"error": SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_GOLD,
		},
		{
			"gold": 100,
			"essence": 1,
			"blockers": [SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE],
			"error": SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE,
		},
		{
			"gold": 0,
			"essence": 0,
			"blockers": [
				SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_GOLD,
				SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE,
			],
			"error": SlotEnhancementServiceScript.BLOCKER_INSUFFICIENT_GOLD,
		},
	]
	for case in cases:
		var context := _new_context()
		_seed_wallet(context.wallet, int(case["gold"]), int(case["essence"]))
		var state_before: Dictionary = context.state.levels_snapshot()
		var wallet_before: Dictionary = context.wallet.to_dictionary()
		var evaluation = context.service.evaluate(EquipmentSlotScript.WEAPON)
		assert_equal(evaluation.blockers, case["blockers"], "resource blockers are stable and complete")
		var result = context.service.enhance(EquipmentSlotScript.WEAPON)
		assert_true(result.is_gameplay_rejection(), "insufficient resources are gameplay rejection")
		assert_equal(result.error, case["error"], "resource rejection uses stable primary blocker")
		assert_equal(context.state.levels_snapshot(), state_before, "resource rejection preserves all levels")
		assert_equal(context.wallet.to_dictionary(), wallet_before, "resource rejection consumes nothing")


func _test_successful_atomic_commit_preserves_other_state() -> void:
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var context := _new_context(null, wallet)
	_set_level(context.state, EquipmentSlotScript.BOOTS, 7)
	_seed_wallet(wallet, 1000, 100)
	wallet.add_material("body_refinement_core", 3)
	_reset_wallet_counts(wallet)
	context.character.slot_enhancement_levels["weapon"] = 33
	var state_before: Dictionary = context.state.levels_snapshot()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_success(), "eligible enhancement succeeds")
	assert_equal(result.status, SlotEnhancementResultScript.STATUS_SUCCESS, "success status is typed")
	assert_equal(result.level_before, 0, "Result exposes source level")
	assert_equal(result.level_after, 1, "Result exposes target level")
	assert_equal(context.wallet.get_gold(), 900, "success deducts exact Gold")
	assert_equal(context.wallet.get_material("equipment_essence"), 98, "success deducts exact Essence")
	assert_equal(context.wallet.get_material("body_refinement_core"), 3, "success preserves every other Wallet material")
	assert_equal(wallet.can_apply_delta_call_count, 1, "success uses one atomic Wallet preflight")
	assert_equal(wallet.apply_delta_call_count, 1, "success commits Gold and Essence in one Wallet delta")
	assert_equal(context.state.get_level(EquipmentSlotScript.WEAPON), 1, "success advances target exactly once")
	for slot in EquipmentSlotScript.all_values():
		if slot == EquipmentSlotScript.WEAPON:
			continue
		var slot_id := EquipmentSlotScript.to_id(slot)
		assert_equal(context.state.get_level(slot), int(state_before[slot_id]), "%s remains unchanged" % slot_id)
	assert_equal(context.character.slot_enhancement_levels["weapon"], 33, "production transaction never writes legacy CharacterState enhancement")
	assert_equal(result.wallet_before, wallet_before, "Result captures complete Wallet before snapshot")
	assert_equal(result.wallet_after, context.wallet.to_dictionary(), "Result captures complete Wallet after snapshot")


func _test_wallet_commit_failures_rollback() -> void:
	var rejecting_wallet = FailingResourceWalletScript.new(_configs["resources"])
	var rejecting_context := _new_context(null, rejecting_wallet)
	_seed_wallet(rejecting_wallet, 1000, 100)
	_reset_wallet_counts(rejecting_wallet)
	rejecting_wallet.fail_apply_delta_on_call = 1
	var rejecting_state_before: Dictionary = rejecting_context.state.levels_snapshot()
	var rejecting_wallet_before: Dictionary = rejecting_wallet.to_dictionary()
	var rejected = rejecting_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(rejected.is_technical_failure(), "Wallet commit rejection is technical")
	assert_equal(rejected.error, SlotEnhancementServiceScript.ERROR_WALLET_COMMIT_FAILED, "Wallet commit error is stable")
	assert_equal(rejecting_context.state.levels_snapshot(), rejecting_state_before, "Wallet rejection preserves State")
	assert_equal(rejecting_wallet.to_dictionary(), rejecting_wallet_before, "Wallet rejection preserves Wallet")

	var mutating_wallet = FailingResourceWalletScript.new(_configs["resources"])
	var mutating_context := _new_context(null, mutating_wallet)
	_seed_wallet(mutating_wallet, 1000, 100)
	_reset_wallet_counts(mutating_wallet)
	mutating_wallet.mutate_then_fail_apply_delta_on_call = 1
	var mutating_state_before: Dictionary = mutating_context.state.levels_snapshot()
	var mutating_wallet_before: Dictionary = mutating_wallet.to_dictionary()
	var mutated = mutating_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(mutated.is_technical_failure(), "Wallet mutation-then-failure is technical")
	assert_equal(mutated.error, SlotEnhancementServiceScript.ERROR_WALLET_COMMIT_FAILED, "mutating Wallet failure keeps commit error")
	assert_equal(mutating_context.state.levels_snapshot(), mutating_state_before, "mutating Wallet failure preserves State")
	assert_equal(mutating_wallet.to_dictionary(), mutating_wallet_before, "mutating Wallet failure fully rolls back")
	assert_equal(mutating_wallet.apply_delta_call_count, 2, "mutating Wallet failure performs one inverse delta")


func _test_state_commit_failures_rollback() -> void:
	var state = FailingSlotEnhancementStateScript.new(_configs["equipment_slots"])
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var context := _new_context(state, wallet)
	_seed_wallet(wallet, 1000, 100)
	_reset_wallet_counts(wallet)
	state.fail_advance_on_call = 1
	var state_before: Dictionary = state.levels_snapshot()
	var wallet_before: Dictionary = wallet.to_dictionary()
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_technical_failure(), "State commit rejection is technical")
	assert_equal(result.error, SlotEnhancementServiceScript.ERROR_STATE_COMMIT_FAILED, "State commit error is stable")
	assert_equal(state.levels_snapshot(), state_before, "State rejection preserves every slot")
	assert_equal(wallet.to_dictionary(), wallet_before, "State rejection rolls Wallet back")
	assert_equal(wallet.apply_delta_call_count, 2, "State rejection commits and reverses one Wallet delta")

	var mutating_state = FailingSlotEnhancementStateScript.new(_configs["equipment_slots"])
	var mutating_wallet = FailingResourceWalletScript.new(_configs["resources"])
	var mutating_context := _new_context(mutating_state, mutating_wallet)
	_seed_wallet(mutating_wallet, 1000, 100)
	_reset_wallet_counts(mutating_wallet)
	mutating_state.mutate_then_fail_advance_on_call = 1
	var mutating_state_before: Dictionary = mutating_state.levels_snapshot()
	var mutating_wallet_before: Dictionary = mutating_wallet.to_dictionary()
	var mutated = mutating_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_equal(mutated.error, SlotEnhancementServiceScript.ERROR_STATE_COMMIT_FAILED, "mutating State failure keeps commit error")
	assert_equal(mutating_state.levels_snapshot(), mutating_state_before, "mutating State failure restores every slot")
	assert_equal(mutating_wallet.to_dictionary(), mutating_wallet_before, "mutating State failure restores Wallet")
	assert_equal(mutating_state.restore_call_count, 1, "mutating State failure invokes controlled restore")


func _test_post_commit_mismatch_rolls_back() -> void:
	var state = FailingSlotEnhancementStateScript.new(_configs["equipment_slots"])
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var context := _new_context(state, wallet)
	_seed_wallet(wallet, 1000, 100)
	_reset_wallet_counts(wallet)
	state.corrupt_advance_on_call = 1
	var state_before: Dictionary = state.levels_snapshot()
	var wallet_before: Dictionary = wallet.to_dictionary()
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_technical_failure(), "post-commit State mismatch is technical")
	assert_equal(result.error, SlotEnhancementServiceScript.ERROR_FINAL_STATE_MISMATCH, "State mismatch error is stable")
	assert_equal(state.levels_snapshot(), state_before, "State mismatch restores all levels")
	assert_equal(wallet.to_dictionary(), wallet_before, "State mismatch restores Wallet")

	var wallet_state = FailingSlotEnhancementStateScript.new(_configs["equipment_slots"])
	var corrupt_wallet = FailingResourceWalletScript.new(_configs["resources"])
	var wallet_context := _new_context(wallet_state, corrupt_wallet)
	_seed_wallet(corrupt_wallet, 1000, 100)
	_reset_wallet_counts(corrupt_wallet)
	corrupt_wallet.corrupt_apply_delta_on_call = 1
	var wallet_state_before: Dictionary = wallet_state.levels_snapshot()
	var corrupt_wallet_before: Dictionary = corrupt_wallet.to_dictionary()
	var wallet_result = wallet_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_equal(wallet_result.error, SlotEnhancementServiceScript.ERROR_FINAL_STATE_MISMATCH, "Wallet mismatch error is stable")
	assert_equal(wallet_state.levels_snapshot(), wallet_state_before, "Wallet mismatch restores State")
	assert_equal(corrupt_wallet.to_dictionary(), corrupt_wallet_before, "Wallet mismatch restores all resources")


func _test_rollback_failures_are_explicit() -> void:
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var wallet_context := _new_context(null, wallet)
	_seed_wallet(wallet, 1000, 100)
	_reset_wallet_counts(wallet)
	wallet.mutate_then_fail_apply_delta_on_call = 1
	wallet.fail_apply_delta_on_call = 2
	var wallet_before: Dictionary = wallet.to_dictionary()
	var wallet_result = wallet_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(wallet_result.is_technical_failure(), "Wallet rollback failure remains technical")
	assert_equal(wallet_result.error, SlotEnhancementServiceScript.ERROR_ROLLBACK_FAILED, "Wallet rollback has stable error")
	assert_equal(wallet_result.error_source, SlotEnhancementServiceScript.SOURCE_TRANSACTION, "rollback failure identifies transaction source")
	assert_contains(wallet_result.diagnostic, SlotEnhancementServiceScript.ERROR_WALLET_COMMIT_FAILED, "rollback diagnostic retains originating failure")
	assert_false(wallet.to_dictionary() == wallet_before, "Wallet rollback failure remains observable")
	assert_equal(wallet_context.state.get_level(EquipmentSlotScript.WEAPON), 0, "Wallet rollback failure never advances State")

	var state = FailingSlotEnhancementStateScript.new(_configs["equipment_slots"])
	var state_wallet = FailingResourceWalletScript.new(_configs["resources"])
	var state_context := _new_context(state, state_wallet)
	_seed_wallet(state_wallet, 1000, 100)
	_reset_wallet_counts(state_wallet)
	state.mutate_then_fail_advance_on_call = 1
	state.fail_restore = true
	var state_before: Dictionary = state.levels_snapshot()
	var state_wallet_before: Dictionary = state_wallet.to_dictionary()
	var state_result = state_context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(state_result.is_technical_failure(), "State rollback failure remains technical")
	assert_equal(state_result.error, SlotEnhancementServiceScript.ERROR_ROLLBACK_FAILED, "State rollback has stable error")
	assert_equal(state_result.error_source, SlotEnhancementServiceScript.SOURCE_TRANSACTION, "State rollback failure identifies transaction source")
	assert_contains(state_result.diagnostic, SlotEnhancementServiceScript.ERROR_STATE_COMMIT_FAILED, "State rollback diagnostic retains originating failure")
	assert_false(state.levels_snapshot() == state_before, "State rollback failure remains observable")
	assert_equal(state_wallet.to_dictionary(), state_wallet_before, "State rollback failure still restores Wallet")


func _test_invalid_dependency_is_technical() -> void:
	var invalid_wallet = ResourceWalletScript.new()
	var context := _new_context(null, invalid_wallet)
	var state_before: Dictionary = context.state.levels_snapshot()
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_technical_failure(), "Wallet without formal Essence contract is technical")
	assert_equal(result.error, SlotEnhancementServiceScript.ERROR_INVALID_WALLET, "invalid Wallet error is stable")
	assert_equal(context.state.levels_snapshot(), state_before, "invalid dependency mutates no enhancement state")


func _test_result_and_evaluation_snapshots_are_isolated() -> void:
	var context := _new_context()
	_seed_wallet(context.wallet, 1000, 100)
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	var evaluation_copy: Dictionary = result.evaluation
	(evaluation_copy["blockers"] as Array).append("changed")
	var state_copy: Dictionary = result.enhancement_state_after
	state_copy["weapon"] = 50
	var wallet_copy: Dictionary = result.wallet_after
	(wallet_copy["materials"] as Dictionary)["equipment_essence"] = 999
	var dictionary_copy: Dictionary = result.to_dictionary()
	(dictionary_copy["enhancement_state_before"] as Dictionary)["ring"] = 50
	assert_true((result.evaluation["blockers"] as Array).is_empty(), "Result Evaluation is isolated")
	assert_equal(result.enhancement_state_after["weapon"], 1, "Result State snapshot is isolated")
	assert_equal(result.wallet_after["materials"]["equipment_essence"], 98, "Result Wallet snapshot is isolated")
	assert_equal(result.enhancement_state_before["ring"], 0, "Result dictionary export is isolated")

	var evaluation = context.service.evaluate(EquipmentSlotScript.WEAPON)
	var blockers_copy: Array[String] = evaluation.blockers
	blockers_copy.append("changed")
	var evaluation_dictionary: Dictionary = evaluation.to_dictionary()
	(evaluation_dictionary["blockers"] as Array).append("changed-again")
	assert_true(evaluation.blockers.is_empty(), "Evaluation blockers are isolated")


func _test_enhancement_does_not_consume_rng() -> void:
	var counting_rng := CountingRng.new()
	var context := _new_context(null, null, null, 10, {"loot_rng": counting_rng})
	_seed_wallet(context.wallet, 1000, 100)
	var result = context.service.enhance(EquipmentSlotScript.WEAPON)
	assert_true(result.is_success(), "0 RNG enhancement fixture succeeds")
	assert_equal(counting_rng.next_float_calls, 0, "enhancement never reads an injected RNG")
	assert_equal(counting_rng.next_seed_calls, 0, "enhancement never advances an injected seed stream")


func _new_context(
	state = null,
	wallet = null,
	feature_resolver = null,
	global_layer: int = 10,
	extra_dependencies: Dictionary = {}
) -> Dictionary:
	var resolved_state = state if state != null else SlotEnhancementStateScript.new(_configs["equipment_slots"])
	var resolved_wallet = wallet if wallet != null else ResourceWalletScript.new(_configs["resources"])
	var resolved_resolver = feature_resolver if feature_resolver != null else _feature_unlock_resolver
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	character.global_layer = global_layer
	var dependencies := {
		"equipment_repository": _equipment_repository,
		"feature_unlock_resolver": resolved_resolver,
		"character_state": character,
		"slot_enhancement_state": resolved_state,
		"wallet": resolved_wallet,
	}
	for key in extra_dependencies:
		dependencies[key] = extra_dependencies[key]
	return {
		"character": character,
		"state": resolved_state,
		"wallet": resolved_wallet,
		"service": SlotEnhancementServiceScript.new(dependencies),
	}


func _seed_wallet(wallet, gold: int, essence: int) -> void:
	wallet.add_gold(gold)
	wallet.add_material("equipment_essence", essence)


func _set_level(state, slot: int, level: int) -> void:
	var snapshot: Dictionary = state.levels_snapshot()
	snapshot[EquipmentSlotScript.to_id(slot)] = level
	state._restore_levels(snapshot)


func _reset_wallet_counts(wallet) -> void:
	wallet.can_apply_delta_call_count = 0
	wallet.apply_delta_call_count = 0
