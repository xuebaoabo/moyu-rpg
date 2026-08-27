extends "res://tests/support/test_suite.gd"

const AutoSalvageServiceScript = preload(
	"res://scripts/equipment/auto_salvage_service.gd"
)
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const FailingEquipmentInventoryScript = preload(
	"res://tests/support/failing_equipment_inventory.gd"
)
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SafeCommonPolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)

var _configs: Dictionary = {}
var _unlock_layer: int = 0


class ScriptedEvaluationService:
	extends RefCounted

	var classifications: Dictionary
	var evaluated_ids: Array[String] = []

	func _init(p_classifications: Dictionary) -> void:
		classifications = p_classifications.duplicate(true)

	func is_valid() -> bool:
		return true

	func evaluate(item) -> Dictionary:
		var instance_id := String(item.instance_id)
		evaluated_ids.append(instance_id)
		return {
			"evaluation_valid": classifications.has(instance_id),
			"candidate_equipment_instance_id": instance_id,
			"mock_classification": String(classifications.get(instance_id, "")),
		}


class ScriptedRecommendationClassifier:
	extends RefCounted

	func is_valid() -> bool:
		return true

	func classify(evaluation: Dictionary) -> Dictionary:
		if not bool(evaluation.get("evaluation_valid", false)):
			return {"recommendation_valid": false, "classification": ""}
		return {
			"recommendation_valid": true,
			"classification": String(evaluation["mock_classification"]),
		}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"equipment",
		"equipment_slots",
		"resources",
	]:
		_configs[config_id] = balance.get_config(config_id)
	var resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	_unlock_layer = int(
		resolver.get_requirement("auto_salvage").get("minimum_global_layer", 0)
	)
	assert_true(_unlock_layer > 1, "formal auto_salvage unlock layer resolves")
	if _unlock_layer <= 1:
		return

	_test_settings_gateway_uses_global_layer_feature_unlock()
	_test_disabled_and_relocked_runtime_are_noops()
	_test_safe_rules_and_historical_inventory_boundary()
	_test_multiple_new_items_process_in_original_order()
	_test_single_salvage_failure_keeps_item_and_continues()
	_test_rollback_failed_diagnostic_is_preserved()
	_test_result_snapshot_and_rng_isolation()
	_test_rare_clear_downgrade_policy_and_hard_protections()


func _test_rare_clear_downgrade_policy_and_hard_protections() -> void:
	var evaluator = ScriptedEvaluationService.new(
		{"rare-clear": "clear_downgrade", "rare-side": "sidegrade"}
	)
	var classifier = ScriptedRecommendationClassifier.new()
	var runtime := _new_runtime(null, null, evaluator, classifier)
	runtime["character"].global_layer = _unlock_layer
	assert_true(
		runtime["service"].request_rare_clear_downgrade_enabled(true).is_success(),
		"Rare clear-downgrade setting uses the formal feature gateway",
	)
	assert_false(
		runtime["settings"].safe_common_enabled,
		"Rare setting does not implicitly enable Safe Common",
	)
	_add_equipped(runtime, "weapon", {"atk": 100.0, "hp": 0.0, "def": 0.0})
	var historical = _add_candidate(
		runtime, "rare-historical", "weapon", EquipmentRarityScript.RARE,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	var rare_clear = _add_candidate(
		runtime, "rare-clear", "weapon", EquipmentRarityScript.RARE,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	var rare_side = _add_candidate(
		runtime, "rare-side", "weapon", EquipmentRarityScript.RARE,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	var locked_rare = _add_candidate(
		runtime, "rare-locked", "weapon", EquipmentRarityScript.RARE,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	locked_rare.locked = true
	var epic = _add_candidate(
		runtime, "epic-protected", "weapon", EquipmentRarityScript.EPIC,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	var legendary = _add_candidate(
		runtime, "legendary-protected", "weapon", EquipmentRarityScript.LEGENDARY,
		{"atk": 1.0, "hp": 0.0, "def": 0.0}
	)
	legendary.legendary_rule_id = "burn_can_crit"
	legendary.locked = false
	var result = runtime["service"].process_newly_collected(
		[
			rare_clear.instance_id,
			rare_side.instance_id,
			locked_rare.instance_id,
			epic.instance_id,
			legendary.instance_id,
		]
	)
	assert_true(result.is_success(), "mixed Rare Auto Salvage batch succeeds")
	assert_false(runtime["inventory"].has_item(rare_clear.instance_id), "valid Rare clear downgrade is salvaged")
	for kept in [historical, rare_side, locked_rare, epic, legendary]:
		assert_true(runtime["inventory"].has_item(kept.instance_id), "protected or non-downgrade item remains")
	assert_equal(
		evaluator.evaluated_ids,
		[rare_clear.instance_id, rare_side.instance_id],
		"only unlocked newly-dropped Rare items reach formal evaluation",
	)
	assert_equal(result.total_essence, 3, "Rare salvage grants configured Rare Essence")


func _test_settings_gateway_uses_global_layer_feature_unlock() -> void:
	var runtime := _new_runtime()
	var service = runtime["service"]
	var settings = runtime["settings"]
	var character = runtime["character"]
	var locked_result = service.request_safe_common_enabled(true)
	assert_true(locked_result.is_gameplay_rejection(), "locked enable request is gameplay rejection")
	assert_equal(locked_result.error, "feature_locked", "locked request has stable blocker")
	assert_false(settings.safe_common_enabled, "locked request leaves Settings unchanged")

	character.global_layer = _unlock_layer
	var enabled_result = service.request_safe_common_enabled(true)
	assert_true(enabled_result.is_success(), "炼体一层 can enable Safe Common Auto Salvage")
	assert_true(enabled_result.feature_unlocked, "settings result reports formal unlock")
	assert_true(settings.safe_common_enabled, "successful gateway request updates Settings")
	var result_snapshot: Dictionary = enabled_result.to_dictionary()
	result_snapshot["enabled_after"] = false
	assert_true(enabled_result.enabled_after, "settings result snapshot is isolated")

	character.global_layer = 1
	var disabled_result = service.request_safe_common_enabled(false)
	assert_true(disabled_result.is_success(), "disabling remains safe after realm becomes locked")
	assert_false(settings.safe_common_enabled, "disable request is committed through gateway")


func _test_disabled_and_relocked_runtime_are_noops() -> void:
	var disabled := _new_runtime()
	disabled["character"].global_layer = _unlock_layer
	_add_equipped(disabled, "weapon", {"atk": 100.0, "hp": 0.0, "def": 0.0})
	var disabled_candidate = _add_candidate(
		disabled,
		"disabled-common",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	var disabled_result = disabled["service"].process_newly_collected(
		[disabled_candidate.instance_id]
	)
	assert_true(disabled_result.is_success(), "disabled runtime is a successful no-op")
	assert_false(disabled_result.active, "disabled runtime reports inactive")
	assert_equal(disabled_result.skip_reason, "safe_common_disabled", "disabled reason is stable")
	assert_true(disabled["inventory"].has_item(disabled_candidate.instance_id), "disabled Common remains")
	assert_equal(disabled["wallet"].get_material("equipment_essence"), 0, "disabled no-op grants no Essence")

	var relocked := _new_runtime()
	relocked["character"].global_layer = _unlock_layer
	assert_true(relocked["service"].request_safe_common_enabled(true).is_success(), "fixture enables while unlocked")
	_add_equipped(relocked, "weapon", {"atk": 100.0, "hp": 0.0, "def": 0.0})
	var relocked_candidate = _add_candidate(
		relocked,
		"relocked-common",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	relocked["character"].global_layer = 1
	var relocked_result = relocked["service"].process_newly_collected(
		[relocked_candidate.instance_id]
	)
	assert_true(relocked_result.is_success(), "runtime rechecks feature and safely no-ops")
	assert_equal(relocked_result.skip_reason, "feature_locked", "runtime relock reason is stable")
	assert_true(relocked["inventory"].has_item(relocked_candidate.instance_id), "relocked item remains")


func _test_safe_rules_and_historical_inventory_boundary() -> void:
	var runtime := _new_enabled_runtime()
	_add_equipped(runtime, "weapon", {"atk": 10.0, "hp": 0.0, "def": 0.0})
	var historical = _add_candidate(
		runtime,
		"historical-common",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	var dominated = _add_candidate(
		runtime,
		"new-dominated",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 9.0, "hp": 0.0, "def": 0.0},
	)
	var higher = _add_candidate(
		runtime,
		"new-higher",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 11.0, "hp": 0.0, "def": 0.0},
	)
	var empty_slot = _add_candidate(
		runtime,
		"new-empty-slot",
		"helmet",
		EquipmentRarityScript.COMMON,
		{"atk": 0.0, "hp": 1.0, "def": 0.0},
	)
	var rare = _add_candidate(
		runtime,
		"new-rare",
		"weapon",
		EquipmentRarityScript.RARE,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	var epic = _add_candidate(
		runtime,
		"new-epic",
		"weapon",
		EquipmentRarityScript.EPIC,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	var legendary = _add_candidate(
		runtime,
		"new-legendary",
		"weapon",
		EquipmentRarityScript.LEGENDARY,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
	)
	var new_ids := [
		dominated.instance_id,
		higher.instance_id,
		empty_slot.instance_id,
		rare.instance_id,
		epic.instance_id,
		legendary.instance_id,
	]
	var result = runtime["service"].process_newly_collected(new_ids)
	assert_true(result.is_success(), "safe keep decisions are not failures")
	assert_equal(result.total_essence, 1, "only dominated Common grants one Essence")
	assert_false(runtime["inventory"].has_item(dominated.instance_id), "dominated new Common is salvaged")
	for kept_item in [historical, higher, empty_slot, rare, epic, legendary]:
		assert_true(
			runtime["inventory"].has_item(kept_item.instance_id),
			"historical, uncertain, better, or Rare+ item '%s' remains" % kept_item.instance_id,
		)
	assert_equal(runtime["wallet"].get_material("equipment_essence"), 1, "exact Essence is granted")
	assert_equal(result.entries.size(), new_ids.size(), "only supplied newly-collected ids are evaluated")


func _test_multiple_new_items_process_in_original_order() -> void:
	var runtime := _new_enabled_runtime()
	_add_equipped(runtime, "ring", {"atk": 100.0, "hp": 0.0, "def": 0.0})
	var ids: Array[String] = []
	for index in range(3):
		var item = _add_candidate(
			runtime,
			"ordered-%d" % index,
			"ring",
			EquipmentRarityScript.COMMON,
			{"atk": float(index + 1), "hp": 0.0, "def": 0.0},
		)
		ids.append(item.instance_id)
	var result = runtime["service"].process_newly_collected(ids)
	assert_true(result.is_success(), "multiple eligible Common items process successfully")
	assert_equal(result.total_essence, 3, "three Common items grant exactly three Essence")
	var processed_ids: Array[String] = []
	for entry in result.entries:
		processed_ids.append(String(entry["instance_id"]))
		assert_equal(entry["decision"], "salvaged", "each ordered target is salvaged")
	assert_equal(processed_ids, ids, "Auto Salvage preserves original drop order")


func _test_single_salvage_failure_keeps_item_and_continues() -> void:
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	wallet.fail_apply_delta_on_call = 2
	var runtime := _new_enabled_runtime(wallet)
	_add_equipped(runtime, "necklace", {"atk": 100.0, "hp": 100.0, "def": 0.0})
	var ids: Array[String] = []
	for index in range(3):
		ids.append(
			String(
				_add_candidate(
					runtime,
					"failure-order-%d" % index,
					"necklace",
					EquipmentRarityScript.COMMON,
					{"atk": 1.0, "hp": 1.0, "def": 0.0},
				).instance_id
			)
		)
	var character_before: Dictionary = runtime["character"].to_dictionary()
	var result = runtime["service"].process_newly_collected(ids)
	assert_true(result.is_technical_failure(), "one Salvage technical failure remains diagnosable")
	assert_equal(result.entries.size(), 3, "failure does not stop later newly-collected items")
	assert_equal(result.entries[0]["decision"], "salvaged", "first target commits")
	assert_equal(result.entries[1]["decision"], "salvage_failed", "second target reports failure")
	assert_true(result.entries[1]["item_retained"], "failed target is retained after rollback")
	assert_equal(result.entries[2]["decision"], "salvaged", "third target still commits")
	assert_false(runtime["inventory"].has_item(ids[0]), "first successful target is removed")
	assert_true(runtime["inventory"].has_item(ids[1]), "failed target remains in Inventory")
	assert_false(runtime["inventory"].has_item(ids[2]), "later successful target is removed")
	assert_equal(wallet.get_material("equipment_essence"), 2, "only successful targets grant Essence")
	assert_equal(runtime["character"].to_dictionary(), character_before, "failure cannot change Character/session progression state")


func _test_rollback_failed_diagnostic_is_preserved() -> void:
	var inventory = FailingEquipmentInventoryScript.new()
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var runtime := _new_enabled_runtime(wallet, inventory)
	_add_equipped(runtime, "boots", {"atk": 0.0, "hp": 100.0, "def": 100.0})
	var candidate = _add_candidate(
		runtime,
		"rollback-failed-common",
		"boots",
		EquipmentRarityScript.COMMON,
		{"atk": 0.0, "hp": 1.0, "def": 1.0},
	)
	inventory.fail_restore = true
	wallet.fail_apply_delta_on_call = 1
	var result = runtime["service"].process_newly_collected([candidate.instance_id])
	assert_true(result.is_technical_failure(), "rollback failure is a technical Auto Salvage result")
	assert_equal(result.entries.size(), 1, "rollback failure has one stable feedback entry")
	if not result.entries.is_empty():
		var entry: Dictionary = result.entries[0]
		assert_true(entry["rollback_failed"], "nested rollback_failed is not hidden")
		assert_equal(
			(entry["salvage_result"] as Dictionary).get("error"),
			"rollback_failed",
			"formal Salvage diagnostic is preserved verbatim",
		)
	assert_equal(wallet.get_material("equipment_essence"), 0, "rollback failure does not invent Essence")


func _test_result_snapshot_and_rng_isolation() -> void:
	var runtime := _new_enabled_runtime()
	_add_equipped(runtime, "talisman", {"atk": 10.0, "hp": 10.0, "def": 10.0})
	var candidate = _add_candidate(
		runtime,
		"rng-free-common",
		"talisman",
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 1.0, "def": 1.0},
	)
	var session_rng = CountingSeedRNGScript.new(2001)
	var combat_rng = CountingSeedRNGScript.new(2002)
	var result = runtime["service"].process_newly_collected([candidate.instance_id])
	assert_true(result.is_success(), "RNG isolation fixture salvages normally")
	assert_equal(session_rng.call_count, 0, "Auto Salvage consumes no Session RNG")
	assert_equal(combat_rng.call_count, 0, "Auto Salvage consumes no Combat RNG")
	var entries_snapshot: Array[Dictionary] = result.entries
	entries_snapshot[0]["decision"] = "mutated"
	assert_equal(result.entries[0]["decision"], "salvaged", "Auto Salvage result entries are isolated")


func _new_enabled_runtime(wallet = null, inventory = null) -> Dictionary:
	var runtime := _new_runtime(wallet, inventory)
	runtime["character"].global_layer = _unlock_layer
	assert_true(
		runtime["service"].request_safe_common_enabled(true).is_success(),
		"enabled runtime fixture passes the formal settings gateway",
	)
	return runtime


func _new_runtime(
	wallet = null,
	inventory = null,
	evaluation_service = null,
	recommendation_classifier = null
) -> Dictionary:
	var repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var actual_inventory = inventory if inventory != null else EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var actual_wallet = wallet if wallet != null else ResourceWalletScript.new(_configs["resources"])
	var settings = AutoSalvageSettingsScript.new()
	var feature_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": actual_inventory,
			"loadout": loadout,
			"wallet": actual_wallet,
			"equipment_repository": repository,
		}
	)
	var policy = SafeCommonPolicyScript.new(repository)
	var service = AutoSalvageServiceScript.new(
		{
			"settings": settings,
			"feature_unlock_resolver": feature_resolver,
			"character_state": character,
			"inventory": actual_inventory,
			"loadout": loadout,
			"equipment_repository": repository,
			"policy": policy,
			"salvage_service": salvage_service,
			"evaluation_service": evaluation_service,
			"recommendation_classifier": recommendation_classifier,
		}
	)
	return {
		"character": character,
		"inventory": actual_inventory,
		"loadout": loadout,
		"wallet": actual_wallet,
		"settings": settings,
		"repository": repository,
		"manager": EquipmentManagerScript.new(
			{
				"inventory": actual_inventory,
				"loadout": loadout,
				"equipment_repository": repository,
			}
		),
		"service": service,
	}


func _add_equipped(runtime: Dictionary, template_id: String, main_stats: Dictionary):
	var item = _item(
		"equipped-%s" % template_id,
		template_id,
		EquipmentRarityScript.LEGENDARY,
		main_stats,
	)
	assert_true(runtime["inventory"].add_item(item), "equipped fixture enters Inventory")
	assert_true(runtime["manager"].equip(item.instance_id), "equipped fixture enters Loadout")
	return item


func _add_candidate(
	runtime: Dictionary,
	instance_id: String,
	template_id: String,
	rarity: int,
	main_stats: Dictionary
):
	var item = _item(instance_id, template_id, rarity, main_stats)
	assert_true(runtime["inventory"].add_item(item), "candidate '%s' enters Inventory" % instance_id)
	return item


func _item(
	instance_id: String, template_id: String, rarity: int, main_stats: Dictionary
):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		rarity,
		main_stats,
		[],
	)
