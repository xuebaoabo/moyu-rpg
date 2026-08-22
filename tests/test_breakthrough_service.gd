extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BreakthroughResultScript = preload(
	"res://scripts/cultivation/breakthrough_result.gd"
)
const BreakthroughServiceScript = preload(
	"res://scripts/cultivation/breakthrough_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FailingBreakthroughCharacterStateScript = preload(
	"res://tests/support/failing_breakthrough_character_state.gd"
)
const FailingBreakthroughRollbackServiceScript = preload(
	"res://tests/support/failing_breakthrough_rollback_service.gd"
)
const FailingBreakthroughFinalValidationServiceScript = preload(
	"res://tests/support/failing_breakthrough_final_validation_service.gd"
)
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")

var _configs: Dictionary = {}
var _resolver
var _service


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	for config_id in ["core_stats", "progression", "equipment_slots", "resources"]:
		_configs[config_id] = repository.get_config(config_id)
	_resolver = RealmLayerResolverScript.new(_configs["progression"])
	_service = BreakthroughServiceScript.new(_configs["progression"])
	_test_evaluation_is_pure_and_data_isolated()
	_test_readiness_and_blockers()
	_test_minor_breakthrough_success_cases()
	_test_long_term_state_is_preserved()
	_test_formal_m3_equipment_ownership_is_preserved()
	_test_major_boundaries_and_cap_reject_without_mutation()
	_test_invalid_state_and_config_are_technical_failures()
	_test_commit_failure_and_mismatch_roll_back()
	_test_rollback_mismatch_is_reported()
	_test_result_data_is_isolated()
	_test_major_evaluation_readiness_and_isolation()
	_test_major_breakthrough_success_boundaries()
	_test_generic_entry_and_major_rejections()
	_test_major_invalid_dependencies_and_config()
	_test_major_transaction_failures_and_rollbacks()
	_test_major_result_isolation_and_rng_boundary()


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


func _test_formal_m3_equipment_ownership_is_preserved() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var inventory_item = EquipmentInstanceScript.new(
		"m5-acceptance-inventory", "weapon_wooden_sword", 1
	)
	var equipped_item = EquipmentInstanceScript.new(
		"m5-acceptance-equipped", "weapon_wooden_sword", 1
	)
	assert_true(inventory.add_item(inventory_item), "formal Inventory fixture owns one item")
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, equipped_item),
		"formal Loadout fixture owns one equipped item",
	)
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()

	var minor_character = _new_character(2, 100, 38750)
	assert_true(
		_service.attempt_breakthrough(minor_character).is_success(),
		"minor acceptance fixture succeeds",
	)
	var major_character = _new_character(9, 100, 1250000)
	var wallet = ResourceWalletScript.new(_configs["resources"])
	assert_true(
		wallet.add_material("body_refinement_core", 1),
		"major acceptance fixture owns its required Core",
	)
	assert_true(
		_service.attempt_breakthrough(major_character, wallet).is_success(),
		"major acceptance fixture succeeds",
	)

	assert_equal(
		inventory.get_items(),
		inventory_before,
		"minor and major breakthrough preserve formal Inventory ownership",
	)
	assert_equal(
		loadout.get_items_by_slot(),
		loadout_before,
		"minor and major breakthrough preserve formal Loadout ownership",
	)
	assert_true(
		inventory.get_item("m5-acceptance-inventory") == inventory_item,
		"Inventory retains the exact EquipmentInstance identity",
	)
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == equipped_item,
		"Loadout retains the exact equipped EquipmentInstance identity",
	)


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


func _test_major_evaluation_readiness_and_isolation() -> void:
	var wallet = _new_wallet({"body_refinement_core": 1})
	var character = _new_character(9, 100, 1250000)
	var character_before := _snapshot_without_side_effects(character)
	var wallet_before: Dictionary = wallet.to_dictionary()
	var evaluation = _service.evaluate_major(character, wallet)
	assert_equal(
		_snapshot_without_side_effects(character),
		character_before,
		"major Evaluation is a pure Character query",
	)
	assert_equal(wallet.to_dictionary(), wallet_before, "major Evaluation is a pure Wallet query")
	assert_equal(evaluation.breakthrough_kind, "major", "layer 9 transition is major")
	assert_equal(evaluation.source_global_layer, 9, "major Evaluation exposes source layer")
	assert_equal(evaluation.target_global_layer, 10, "major target comes from resolver next")
	assert_equal(evaluation.source_major_realm, "mortal_body", "source realm comes from resolver")
	assert_equal(evaluation.target_major_realm, "body_refinement", "target realm comes from resolver")
	assert_equal(evaluation.source_minor_layer, 9, "source is realm layer 9")
	assert_equal(evaluation.target_minor_layer, 1, "target is next realm layer 1")
	assert_equal(evaluation.required_cultivation, 1250000, "major Cultivation comes from formal requirement")
	assert_equal(
		evaluation.required_materials,
		[{"resource_id": "body_refinement_core", "amount": 1}],
		"major required materials expose the complete formal requirement",
	)
	assert_equal(
		evaluation.current_materials,
		{"body_refinement_core": 1},
		"major current materials expose every required resource",
	)
	assert_true(evaluation.is_eligible, "all explicit major requirements are eligible")
	assert_equal(evaluation.readiness_percent, 100, "eligible major Evaluation is exactly 100%")

	var required_copy: Array = evaluation.required_materials
	(required_copy[0] as Dictionary)["amount"] = 999
	var current_copy: Dictionary = evaluation.current_materials
	current_copy["body_refinement_core"] = 999
	var dictionary_copy: Dictionary = evaluation.to_dictionary()
	(dictionary_copy["required_materials"] as Array).clear()
	(dictionary_copy["current_materials"] as Dictionary).clear()
	assert_equal(
		(evaluation.required_materials[0] as Dictionary)["amount"],
		1,
		"major required materials are deeply isolated",
	)
	assert_equal(
		evaluation.current_materials["body_refinement_core"],
		1,
		"major current materials are deeply isolated",
	)

	var level_blocked = _service.evaluate_major(
		_new_character(9, 99, 1250000),
		_new_wallet({"body_refinement_core": 1}),
	)
	assert_equal(level_blocked.blockers, [BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM], "major Level blocker is stable")
	assert_equal(level_blocked.readiness_percent, 99, "99%, full Cultivation and Core floors to 99")

	var cultivation_blocked = _service.evaluate_major(
		_new_character(9, 100, 625000),
		_new_wallet({"body_refinement_core": 1}),
	)
	assert_equal(cultivation_blocked.blockers, [BreakthroughServiceScript.BLOCKER_CULTIVATION_INSUFFICIENT], "major Cultivation blocker is stable")
	assert_equal(cultivation_blocked.readiness_percent, 83, "half Cultivation is one equal-weight component")

	var material_blocked = _service.evaluate_major(
		_new_character(9, 100, 1250000),
		_new_wallet(),
	)
	assert_equal(material_blocked.blockers, [BreakthroughServiceScript.BLOCKER_MATERIAL_INSUFFICIENT], "major material blocker is stable")
	assert_equal(material_blocked.readiness_percent, 66, "missing Core is one equal-weight component")

	var all_blocked = _service.evaluate_major(
		_new_character(9, 50, 0),
		_new_wallet(),
	)
	assert_equal(
		all_blocked.blockers,
		[
			BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM,
			BreakthroughServiceScript.BLOCKER_CULTIVATION_INSUFFICIENT,
			BreakthroughServiceScript.BLOCKER_MATERIAL_INSUFFICIENT,
		],
		"combined major blocker order is stable",
	)
	assert_equal(all_blocked.readiness_percent, 16, "combined ratios use the formal average")
	for fixture in [
		{"level": 99, "cultivation": 1250000, "core": 1},
		{"level": 100, "cultivation": 1249999, "core": 1},
		{"level": 100, "cultivation": 1250000, "core": 0},
		{"level": 50, "cultivation": 0, "core": 0},
	]:
		var blocked_character = _new_character(
			9,
			int(fixture["level"]),
			int(fixture["cultivation"]),
		)
		var blocked_wallet = _new_wallet(
			{"body_refinement_core": int(fixture["core"])}
		)
		var blocked_evaluation = _service.evaluate_major(
			blocked_character, blocked_wallet
		)
		assert_equal(
			blocked_evaluation.is_eligible,
			blocked_evaluation.readiness_percent == 100,
			"major eligible iff readiness is 100 for every blocker combination",
		)
		var blocked_state_before := _snapshot_without_side_effects(
			blocked_character
		)
		var blocked_wallet_before: Dictionary = blocked_wallet.to_dictionary()
		var blocked_result = _service.attempt_major_breakthrough(
			blocked_character, blocked_wallet
		)
		assert_true(blocked_result.is_gameplay_rejection(), "major requirement shortage is gameplay rejection")
		assert_equal(_snapshot_without_side_effects(blocked_character), blocked_state_before, "gameplay rejection preserves Character")
		assert_equal(blocked_wallet.to_dictionary(), blocked_wallet_before, "gameplay rejection preserves Wallet")

	var multi_progression: Dictionary = _configs["progression"].duplicate(true)
	var multi_requirements: Dictionary = (
		(multi_progression["cultivation"] as Dictionary)["major_breakthrough"]
	)
	(multi_requirements["mortal_body"] as Dictionary)["required_materials"] = [
		{"resource_id": "body_refinement_core", "amount": 2},
		{"resource_id": "qi_gathering_core", "amount": 4},
	]
	var multi_service = BreakthroughServiceScript.new(multi_progression)
	var multi_evaluation = multi_service.evaluate_major(
		_new_character(9, 50, 625000),
		_new_wallet({"body_refinement_core": 2, "qi_gathering_core": 2}),
	)
	assert_equal(multi_evaluation.required_materials.size(), 2, "readiness accepts any number of configured materials")
	assert_equal(multi_evaluation.current_materials.size(), 2, "all configured material balances are exposed")
	assert_equal(multi_evaluation.readiness_percent, 62, "four equal components average dynamically")
	assert_equal(
		multi_evaluation.blockers,
		[
			BreakthroughServiceScript.BLOCKER_LEVEL_NOT_MAXIMUM,
			BreakthroughServiceScript.BLOCKER_CULTIVATION_INSUFFICIENT,
			BreakthroughServiceScript.BLOCKER_MATERIAL_INSUFFICIENT,
		],
		"multi-material blockers use the same stable semantics",
	)
	var multi_eligible = multi_service.evaluate_major(
		_new_character(9, 100, 1250000),
		_new_wallet({"body_refinement_core": 2, "qi_gathering_core": 4}),
	)
	assert_true(multi_eligible.is_eligible, "multi-material Evaluation becomes eligible only when every component is full")
	assert_equal(multi_eligible.readiness_percent, 100, "multi-material eligible iff readiness is 100")


func _test_major_breakthrough_success_boundaries() -> void:
	_assert_successful_major_transition(
		9, 10, 1250000, "body_refinement_core"
	)
	_assert_successful_major_transition(
		18, 19, 2875000, "qi_gathering_core"
	)
	_assert_successful_major_transition(
		27, 28, 6612500, "foundation_establishment_core"
	)


func _test_generic_entry_and_major_rejections() -> void:
	var minor_character = _new_character(1, 100, 25000)
	var minor_evaluation = _service.evaluate_breakthrough(minor_character, null)
	assert_equal(minor_evaluation.breakthrough_kind, "minor", "generic Evaluation selects minor without Wallet")
	var minor_result = _service.attempt_breakthrough(minor_character, null)
	assert_true(minor_result.is_success(), "generic mutation preserves minor breakthrough behavior")
	assert_equal(minor_result.materials_spent, {}, "minor success spends no materials")
	assert_equal(minor_result.wallet_before, {}, "minor success has no Wallet transaction snapshot")
	assert_equal(minor_result.wallet_after, {}, "minor success leaves Wallet snapshots empty")

	var non_boundary = _new_character(8, 100, 9999999)
	var non_boundary_wallet = _new_wallet({"body_refinement_core": 3}, 77)
	var non_boundary_state_before := _snapshot_without_side_effects(non_boundary)
	var non_boundary_wallet_before: Dictionary = non_boundary_wallet.to_dictionary()
	var non_boundary_evaluation = _service.evaluate_major(non_boundary, non_boundary_wallet)
	assert_equal(non_boundary_evaluation.breakthrough_kind, "minor", "direct major API identifies a minor transition")
	assert_equal(non_boundary_evaluation.blockers, [BreakthroughServiceScript.BLOCKER_NOT_MAJOR_BREAKTHROUGH], "direct major API rejects non-layer-9 source")
	var non_boundary_result = _service.attempt_major_breakthrough(non_boundary, non_boundary_wallet)
	assert_true(non_boundary_result.is_gameplay_rejection(), "non-layer-9 major attempt is gameplay rejection")
	assert_equal(_snapshot_without_side_effects(non_boundary), non_boundary_state_before, "non-layer-9 rejection preserves Character")
	assert_equal(non_boundary_wallet.to_dictionary(), non_boundary_wallet_before, "non-layer-9 rejection preserves Wallet")

	var cap = _new_character(36, 100, 9999999)
	var cap_wallet = _new_wallet(
		{
			"body_refinement_core": 2,
			"qi_gathering_core": 2,
			"foundation_establishment_core": 2,
		},
		99,
	)
	var cap_state_before := _snapshot_without_side_effects(cap)
	var cap_wallet_before: Dictionary = cap_wallet.to_dictionary()
	var cap_evaluation = _service.evaluate_breakthrough(cap, cap_wallet)
	assert_equal(cap_evaluation.breakthrough_kind, "cap", "generic API identifies Alpha cap")
	assert_equal(cap_evaluation.blockers, [BreakthroughServiceScript.BLOCKER_NO_NEXT_LAYER], "Alpha cap exposes no-next-layer")
	var cap_result = _service.attempt_breakthrough(cap, cap_wallet)
	assert_true(cap_result.is_gameplay_rejection(), "Alpha cap is a gameplay rejection")
	assert_equal(_snapshot_without_side_effects(cap), cap_state_before, "Alpha cap consumes no Character resource")
	assert_equal(cap_wallet.to_dictionary(), cap_wallet_before, "Alpha cap consumes no Wallet resource")


func _test_major_invalid_dependencies_and_config() -> void:
	var character = _new_character(9, 100, 1250000)
	var before := _snapshot_without_side_effects(character)
	var missing_wallet = _service.evaluate_major(character, null)
	assert_equal(missing_wallet.blockers, [BreakthroughServiceScript.BLOCKER_INVALID_WALLET], "missing Wallet is technical invalidity")
	var missing_wallet_result = _service.attempt_major_breakthrough(character, null)
	assert_true(missing_wallet_result.is_technical_failure(), "missing Wallet attempt is technical")
	assert_equal(missing_wallet_result.error, BreakthroughServiceScript.BLOCKER_INVALID_WALLET, "invalid Wallet error is stable")
	assert_equal(_snapshot_without_side_effects(character), before, "invalid Wallet does not mutate Character")

	var invalid_progression: Dictionary = _configs["progression"].duplicate(true)
	var requirements: Dictionary = (
		(invalid_progression["cultivation"] as Dictionary)["major_breakthrough"]
	)
	(requirements["mortal_body"] as Dictionary)["target_major_realm_id"] = "qi_gathering"
	var invalid_service = BreakthroughServiceScript.new(invalid_progression)
	var invalid_evaluation = invalid_service.evaluate_major(
		character,
		_new_wallet({"body_refinement_core": 1}),
	)
	assert_equal(invalid_evaluation.blockers, [BreakthroughServiceScript.BLOCKER_INVALID_CONFIG], "resolver/config target mismatch is technical config invalidity")


func _test_major_transaction_failures_and_rollbacks() -> void:
	var reject_character = _failing_character_for_layer(
		FailingBreakthroughCharacterStateScript.MODE_REJECT_AFTER_MUTATION,
		9,
		1250100,
	)
	var reject_wallet = FailingResourceWalletScript.new(_configs["resources"])
	reject_wallet.add_material("body_refinement_core", 1)
	var reject_state_before := _snapshot_without_side_effects(reject_character)
	var reject_wallet_before: Dictionary = reject_wallet.to_dictionary()
	var reject_result = _service.attempt_major_breakthrough(reject_character, reject_wallet)
	assert_true(reject_result.is_technical_failure(), "major Character rejection is technical")
	assert_equal(reject_result.error, BreakthroughServiceScript.ERROR_COMMIT_REJECTED, "major Character rejection is stable")
	assert_equal(_snapshot_without_side_effects(reject_character), reject_state_before, "major Character rejection rolls back Character")
	assert_equal(reject_wallet.to_dictionary(), reject_wallet_before, "Character rejection never changes Wallet")
	assert_equal(reject_wallet.apply_delta_call_count, 0, "Wallet commit is not called after Character rejection")

	var preflight_character = _new_character(9, 100, 1250100)
	var preflight_wallet = FailingResourceWalletScript.new(_configs["resources"])
	preflight_wallet.add_material("body_refinement_core", 1)
	preflight_wallet.fail_can_apply_delta = true
	var preflight_state_before := _snapshot_without_side_effects(preflight_character)
	var preflight_wallet_before: Dictionary = preflight_wallet.to_dictionary()
	var preflight_result = _service.attempt_major_breakthrough(preflight_character, preflight_wallet)
	assert_true(preflight_result.is_technical_failure(), "eligible Wallet preflight rejection is technical")
	assert_equal(preflight_result.error, BreakthroughServiceScript.ERROR_WALLET_PREFLIGHT_FAILED, "Wallet preflight error is stable")
	assert_equal(_snapshot_without_side_effects(preflight_character), preflight_state_before, "Wallet preflight failure precedes Character commit")
	assert_equal(preflight_wallet.to_dictionary(), preflight_wallet_before, "Wallet preflight failure is pure")
	assert_equal(preflight_wallet.apply_delta_call_count, 0, "failed Wallet preflight performs no commit")

	var commit_character = _new_character(9, 100, 1250100)
	var commit_wallet = FailingResourceWalletScript.new(_configs["resources"])
	commit_wallet.add_material("body_refinement_core", 1)
	commit_wallet.fail_apply_delta = true
	var commit_state_before := _snapshot_without_side_effects(commit_character)
	var commit_wallet_before: Dictionary = commit_wallet.to_dictionary()
	var commit_result = _service.attempt_major_breakthrough(commit_character, commit_wallet)
	assert_true(commit_result.is_technical_failure(), "Wallet commit rejection is technical")
	assert_equal(commit_result.error, BreakthroughServiceScript.ERROR_WALLET_COMMIT_FAILED, "Wallet commit error is stable")
	assert_equal(_snapshot_without_side_effects(commit_character), commit_state_before, "Wallet commit failure rolls Character back")
	assert_equal(commit_wallet.to_dictionary(), commit_wallet_before, "Wallet commit failure leaves Wallet unchanged")

	var final_service = FailingBreakthroughFinalValidationServiceScript.new(
		_configs["progression"]
	)
	var final_character = _new_character(9, 100, 1250100)
	var final_wallet = FailingResourceWalletScript.new(_configs["resources"])
	final_wallet.add_material("body_refinement_core", 1)
	var final_state_before := _snapshot_without_side_effects(final_character)
	var final_wallet_before: Dictionary = final_wallet.to_dictionary()
	var final_result = final_service.attempt_major_breakthrough(final_character, final_wallet)
	assert_true(final_result.is_technical_failure(), "injected final mismatch is technical")
	assert_equal(final_result.error, BreakthroughServiceScript.ERROR_FINAL_STATE_MISMATCH, "final mismatch error is stable after successful rollback")
	assert_equal(_snapshot_without_side_effects(final_character), final_state_before, "final mismatch restores Character")
	assert_equal(final_wallet.to_dictionary(), final_wallet_before, "final mismatch restores Wallet through atomic delta")
	assert_equal(final_wallet.apply_delta_call_count, 2, "final mismatch performs one commit and one rollback delta")

	var rollback_character = _new_character(9, 100, 1250100)
	var rollback_wallet = FailingResourceWalletScript.new(_configs["resources"])
	rollback_wallet.add_material("body_refinement_core", 1)
	rollback_wallet.fail_apply_delta_on_call = 2
	var rollback_state_before := _snapshot_without_side_effects(rollback_character)
	var rollback_wallet_before: Dictionary = rollback_wallet.to_dictionary()
	var rollback_result = final_service.attempt_major_breakthrough(rollback_character, rollback_wallet)
	assert_true(rollback_result.is_technical_failure(), "rollback mismatch remains technical")
	assert_equal(rollback_result.error, BreakthroughServiceScript.ERROR_ROLLBACK_FAILED, "failed Wallet rollback is explicitly detected")
	assert_equal(_snapshot_without_side_effects(rollback_character), rollback_state_before, "rollback mismatch still restores Character where possible")
	assert_false(rollback_wallet.to_dictionary() == rollback_wallet_before, "injected Wallet rollback failure remains observable")
	assert_equal(rollback_result.wallet_before, rollback_wallet_before, "rollback failure Result preserves original Wallet snapshot")
	assert_equal(rollback_result.wallet_after, rollback_wallet.to_dictionary(), "rollback failure Result exposes mismatched Wallet snapshot")


func _test_major_result_isolation_and_rng_boundary() -> void:
	var character = _new_character(9, 100, 1250100)
	var wallet = _new_wallet({"body_refinement_core": 2}, 55)
	var result = _service.attempt_major_breakthrough(character, wallet)
	assert_true(result.is_success(), "major isolation fixture succeeds")
	var spent_copy: Dictionary = result.materials_spent
	spent_copy["body_refinement_core"] = 999
	var wallet_before_copy: Dictionary = result.wallet_before
	(wallet_before_copy["materials"] as Dictionary).clear()
	var dictionary_copy: Dictionary = result.to_dictionary()
	(dictionary_copy["materials_spent"] as Dictionary).clear()
	(dictionary_copy["wallet_after"] as Dictionary)["gold"] = 999
	assert_equal(result.materials_spent, {"body_refinement_core": 1}, "materials_spent is deeply isolated")
	assert_equal(result.wallet_before["gold"], 55, "wallet_before is deeply isolated")
	assert_equal(result.wallet_after["gold"], 55, "wallet_after is deeply isolated")
	var source := FileAccess.get_file_as_string(
		"res://scripts/cultivation/breakthrough_service.gd"
	)
	for forbidden in [
		"GameRNG",
		"randf(",
		"randi(",
		"rand_from_seed",
		"LootGenerator",
		"spend_material(",
		"global_layer +=",
	]:
		assert_false(source.contains(forbidden), "Breakthrough domain remains 0 RNG and Loot-isolated: %s" % forbidden)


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


func _assert_successful_major_transition(
	source_global_layer: int,
	target_global_layer: int,
	required_cultivation: int,
	required_core_id: String
) -> void:
	var character = _new_character(
		source_global_layer,
		100,
		required_cultivation + 123,
	)
	var equipped_marker := RefCounted.new()
	character.equipped_items["weapon"] = equipped_marker
	character.slot_enhancement_levels["weapon"] = 8
	var wallet_materials := {
		"body_refinement_core": 4,
		"qi_gathering_core": 4,
		"foundation_establishment_core": 4,
	}
	wallet_materials[required_core_id] = 2
	var wallet = _new_wallet(wallet_materials, 321)
	var character_before := _snapshot_without_side_effects(character)
	var wallet_before: Dictionary = wallet.to_dictionary()
	var source_mapping: Dictionary = _resolver.resolve(source_global_layer)
	var target_mapping: Dictionary = _resolver.resolve(target_global_layer)
	var evaluation = _service.evaluate_breakthrough(character, wallet)
	assert_equal(evaluation.breakthrough_kind, "major", "generic Evaluation selects major at layer %d" % source_global_layer)
	assert_equal(evaluation.target_global_layer, target_global_layer, "major target is exact resolver next")
	var result = _service.attempt_breakthrough(character, wallet)
	assert_true(result.is_success(), "major transition %d -> %d succeeds" % [source_global_layer, target_global_layer])
	assert_equal(character.global_layer, target_global_layer, "major global layer advances exactly once")
	assert_equal(character.major_realm, target_mapping["major_realm_id"], "major target realm comes from resolver")
	assert_equal(character.minor_layer, target_mapping["minor_layer"], "major target minor layer comes from resolver")
	assert_false(character.major_realm == source_mapping["major_realm_id"], "major transition changes realm")
	assert_equal(character.level, 1, "major success resets Level to config minimum")
	assert_equal(character.current_exp, 0, "major success resets current EXP")
	assert_equal(character.cultivation, 123, "major success preserves excess Cultivation")
	assert_equal(result.cultivation_spent, required_cultivation, "major Result reports exact Cultivation spend")
	assert_equal(result.cultivation_after, 123, "major Result reports Cultivation after")
	assert_equal(wallet.get_gold(), 321, "major breakthrough preserves Gold")
	assert_equal(wallet.get_material(required_core_id), 1, "major breakthrough consumes exactly one required Core")
	for resource_id in wallet_materials:
		if resource_id == required_core_id:
			continue
		assert_equal(
			wallet.get_material(resource_id),
			int((wallet_before["materials"] as Dictionary)[resource_id]),
			"major breakthrough preserves unrelated material %s" % resource_id,
		)
	assert_equal(result.materials_spent, {required_core_id: 1}, "major Result exposes exact material spend")
	for preserved_key in [
		"foundation_hp",
		"foundation_atk",
		"foundation_def",
		"profession_id",
		"profession_level",
		"profession_exp",
		"profession_progress",
		"equipped_items",
		"slot_enhancement_levels",
	]:
		assert_equal(
			_snapshot_without_side_effects(character)[preserved_key],
			character_before[preserved_key],
			"major breakthrough preserves %s" % preserved_key,
		)
	assert_true(character.equipped_items["weapon"] == equipped_marker, "major breakthrough preserves equipment identity")


func _new_wallet(materials: Dictionary = {}, gold: int = 0):
	var wallet = ResourceWalletScript.new(_configs["resources"])
	assert_true(wallet.add_gold(gold), "Wallet fixture seeds Gold")
	for resource_id in materials:
		assert_true(
			wallet.add_material(String(resource_id), int(materials[resource_id])),
			"Wallet fixture seeds %s" % resource_id,
		)
	return wallet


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


func _failing_character_for_layer(
	failure_mode: String,
	global_layer: int,
	cultivation: int
):
	var source = _new_character(global_layer, 100, cultivation)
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
