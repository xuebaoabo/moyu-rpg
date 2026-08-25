extends "res://tests/support/test_suite.gd"

const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")

var _factory
var _source_document: Dictionary = {}


func run() -> void:
	_factory = SaveRuntimeFactoryScript.new()
	var source: Dictionary = _factory.create(true)
	assert_equal(source.get("error", "missing"), "", "rollback source initializes")
	if not String(source.get("error", "")).is_empty():
		return
	assert_true(_customize_source(source), "rollback source covers every new domain")
	var build: Dictionary = source["service"].build_save_data(
		source["runtime"], 1700000400
	)
	assert_true(build.get("success", false), "rollback source Save v3 builds")
	if not bool(build.get("success", false)):
		return
	_source_document = (build["data"] as Dictionary).duplicate(true)
	_test_new_domain_apply_failure_rolls_back_all_state()
	_test_final_validation_failure_rolls_back_all_state()
	_test_rollback_failure_remains_a_safety_stop()


func _test_new_domain_apply_failure_rolls_back_all_state() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "apply-failure target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	assert_true(
		target["runtime"]["wallet"].add_material("insight_fruit", 7),
		"apply-failure target starts with distinct expanded Wallet state",
	)
	var wrapper := FaultingCultivationState.new(
		target["runtime"]["cultivation_state"]
	)
	wrapper.fail_next_restore = true
	target["runtime"]["cultivation_state"] = wrapper
	var before: Variant = _runtime_document(target, 1700000400)
	var result: Dictionary = target["service"].restore_data(
		_source_document, target["runtime"]
	)
	assert_false(result.get("success", true), "new-domain apply failure is reported")
	assert_equal(
		result.get("error"),
		SaveServiceScript.ERROR_RESTORE_FAILED,
		"new-domain apply failure uses restore_failed",
	)
	assert_true(result.get("rollback_succeeded", false), "new-domain rollback succeeds")
	var after: Variant = _runtime_document(target, 1700000400)
	assert_equal(
		after,
		before,
		"apply failure restores cultivation, collection, Equipment facts, Wallet, settings, ownership, and serial",
	)


func _test_final_validation_failure_rolls_back_all_state() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "commit-mismatch target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	assert_true(
		target["runtime"]["auto_salvage_settings"].restore_snapshot(
			{
				"safe_common_enabled": true,
				"rare_clear_downgrade_enabled": false,
			}
		),
		"commit-mismatch target starts with distinct expanded settings",
	)
	var wrapper := FaultingCultivationState.new(
		target["runtime"]["cultivation_state"]
	)
	wrapper.corrupt_next_post_restore_snapshot = true
	target["runtime"]["cultivation_state"] = wrapper
	var before: Variant = _runtime_document(target, 1700000400)
	var result: Dictionary = target["service"].restore_data(
		_source_document, target["runtime"]
	)
	assert_false(result.get("success", true), "final Save v3 validation mismatch is reported")
	assert_equal(
		result.get("error"),
		SaveServiceScript.ERROR_COMMIT_MISMATCH,
		"final validation mismatch stays explicit",
	)
	assert_true(result.get("rollback_succeeded", false), "final mismatch rollback succeeds")
	var after: Variant = _runtime_document(target, 1700000400)
	assert_equal(
		after,
		before,
		"final validation failure restores every live long-term domain",
	)


func _test_rollback_failure_remains_a_safety_stop() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "rollback-failure target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	var wrapper := FaultingCultivationState.new(
		target["runtime"]["cultivation_state"]
	)
	wrapper.fail_all_restores = true
	target["runtime"]["cultivation_state"] = wrapper
	var result: Dictionary = target["service"].restore_data(
		_source_document, target["runtime"]
	)
	assert_false(result.get("success", true), "rollback failure never reports Load success")
	assert_equal(
		result.get("error"),
		SaveServiceScript.ERROR_ROLLBACK_FAILED,
		"rollback failure preserves the existing safety-stop signal",
	)
	assert_false(
		result.get("rollback_succeeded", true),
		"rollback failure is explicit to startup",
	)


func _customize_source(environment: Dictionary) -> bool:
	var runtime: Dictionary = environment["runtime"]
	if not runtime["wallet"].add_material("insight_fruit", 9):
		return false
	if not runtime["auto_salvage_settings"].restore_snapshot(
		{
			"safe_common_enabled": true,
			"rare_clear_downgrade_enabled": true,
		}
	):
		return false
	var cultivation: Dictionary = runtime["cultivation_state"].to_dictionary()
	cultivation["selected_path_id"] = "bone_forging"
	cultivation["selected_study_technique_id"] = "bone_forging_art"
	cultivation["spirit_gathering_array_level"] = 4
	cultivation["techniques"]["bone_forging_art"]["level"] = 2
	cultivation["spiritual_root_allocations"]["earth"] = 2
	cultivation["garden_plots"][1] = {
		"crop_id": "body_tempering_flower",
		"progress_seconds": 1.0,
	}
	cultivation["pill_consumed_counts"]["body_tempering_pill"] = 1
	if not runtime["cultivation_state"].restore_snapshot(cultivation):
		return false
	if not runtime["collection_state"].discover_legendary_rule("burn_can_crit"):
		return false
	var generator = EquipmentGeneratorScript.new(
		environment["equipment_repository"],
		environment["affix_repository"],
	)
	var instance_id: String = runtime["equipment_instance_serial"].next_id(
		11, 7, 28, 0
	)
	var legendary = generator.generate(
		instance_id,
		environment["equipment_repository"].get_template("ring"),
		30,
		EquipmentRarityScript.LEGENDARY,
		GameRNGScript.new(1107),
	)
	if legendary == null:
		return false
	return environment["loot_inventory_collector"].apply_results(
		[LootResultScript.new(1, 1, 1, "test", 1107, [legendary])]
	)


func _runtime_document(environment: Dictionary, saved_at: int) -> Variant:
	var result: Dictionary = environment["service"].build_save_data(
		environment["runtime"], saved_at
	)
	assert_true(result.get("success", false), "runtime snapshot remains a valid Save v3")
	return result.get("data")


class FaultingCultivationState extends RefCounted:
	var fail_next_restore := false
	var fail_all_restores := false
	var corrupt_next_post_restore_snapshot := false
	var _delegate
	var _corrupt_next_snapshot := false

	func _init(delegate) -> void:
		_delegate = delegate

	func to_dictionary() -> Dictionary:
		var snapshot: Dictionary = _delegate.to_dictionary()
		if _corrupt_next_snapshot:
			_corrupt_next_snapshot = false
			snapshot["selected_path_id"] = "injected_invalid_path"
		return snapshot

	func restore_snapshot(snapshot: Dictionary) -> bool:
		var restored: bool = _delegate.restore_snapshot(snapshot)
		if fail_all_restores:
			return false
		if fail_next_restore:
			fail_next_restore = false
			return false
		if restored and corrupt_next_post_restore_snapshot:
			corrupt_next_post_restore_snapshot = false
			_corrupt_next_snapshot = true
		return restored
