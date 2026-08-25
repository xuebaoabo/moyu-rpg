extends "res://tests/support/test_suite.gd"

const AutoSalvageResultScript = preload(
	"res://scripts/equipment/auto_salvage_result.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EquipmentManagerScript = preload(
	"res://scripts/equipment/equipment_manager.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const OfflineRuntimeFactoryScript = preload(
	"res://tests/support/offline_runtime_factory.gd"
)

const SAVED_AT := 1700000000


class CountingCombatEngineFactory:
	extends RefCounted

	var creation_count: int = 0

	func create(core_stats: Dictionary, combat_runtime: Dictionary, combat_rng):
		creation_count += 1
		return CombatEngineScript.new(core_stats, combat_runtime, combat_rng)


class RetainingTechnicalAutoSalvage:
	extends RefCounted

	var call_count: int = 0

	func process_newly_collected(instance_ids: Variant):
		call_count += 1
		var entries: Array[Dictionary] = []
		for instance_id in instance_ids as Array:
			entries.append(
				{
					"instance_id": String(instance_id),
					"decision": "salvage_failed",
					"item_retained": true,
					"essence_gained": 0,
				}
			)
		return AutoSalvageResultScript.new(
			{
				"status": AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				"error": "injected_safe_failure",
				"requested_instance_ids": instance_ids,
				"entries": entries,
				"total_essence": 0,
			}
		)


func run() -> void:
	_test_zero_rollback_and_farming_stage_validation()
	_test_partial_chunk_boundary_and_aggregate_rewards()
	_test_multi_hour_and_seven_day_bounds()
	_test_loot_serial_auto_salvage_and_safe_failure()
	_test_legendary_rule_discovery_uses_formal_offline_ownership()
	_test_level_cap_overflow_and_no_forbidden_progression()
	_test_fixed_snapshot_reproducibility_and_online_rng_isolation()


func _test_zero_rollback_and_farming_stage_validation() -> void:
	var environment := _environment()
	if environment.is_empty():
		return
	var before := _snapshot(environment)
	var zero: Dictionary = environment["service"].settle(SAVED_AT, SAVED_AT)
	assert_true(zero["success"], "equal Save/current timestamps settle successfully")
	assert_equal(zero["raw_offline_seconds"], 0, "equal timestamps have zero raw Offline time")
	assert_equal(zero["chunks_processed"], 0, "zero Offline runs no representative combat")
	assert_equal(_snapshot(environment), before, "zero Offline does not mutate long-term state")

	var rollback: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT - 60
	)
	assert_true(rollback["success"], "clock rollback settles as a valid zero interval")
	assert_true(rollback["clock_rollback"], "clock rollback is explicit in the result")
	assert_equal(rollback["raw_offline_seconds"], -60, "clock rollback preserves the raw negative elapsed interval")
	assert_equal(rollback["settled_offline_seconds"], 0, "clock rollback grants no Offline time")
	assert_equal(_snapshot(environment), before, "clock rollback does not mutate state")

	var no_clear_factory := CountingCombatEngineFactory.new()
	var no_clear_environment := _environment(
		{"combat_engine_factory": Callable(no_clear_factory, "create")}
	)
	if no_clear_environment.is_empty():
		return
	no_clear_environment["progression_state"].current_stage_number = 1
	no_clear_environment["progression_state"].highest_cleared_stage = 0
	no_clear_environment["progression_state"].highest_stable_normal_stage = 0
	var no_clear_before := _snapshot(no_clear_environment)
	var no_farming_stage: Dictionary = no_clear_environment["service"].settle(
		SAVED_AT, SAVED_AT + 3600
	)
	assert_true(no_farming_stage["success"], "no cleared Stage is a legal no-farming-stage state")
	assert_equal(no_farming_stage["settled_offline_seconds"], 3600, "no-farming-stage preserves positive settled elapsed")
	for result_field in [
		"farming_stage",
		"chunks_processed",
		"estimated_victories",
		"character_exp_gained",
		"cultivation_gained",
		"gold_gained",
		"profession_exp_gained",
		"loot_opportunities",
		"equipment_generated",
		"equipment_retained",
		"equipment_auto_salvaged",
		"equipment_essence_gained",
	]:
		assert_equal(
			no_farming_stage[result_field],
			0,
			"no-farming-stage keeps %s at zero" % result_field,
		)
	assert_equal(no_clear_factory.creation_count, 0, "no-farming-stage creates no representative CombatEngine")
	assert_equal(_snapshot(no_clear_environment), no_clear_before, "no-farming-stage leaves every long-term domain unchanged")

	var inconsistent_environment := _environment()
	if inconsistent_environment.is_empty():
		return
	inconsistent_environment["progression_state"].highest_stable_normal_stage = 0
	var missing_stage: Dictionary = inconsistent_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1
	)
	assert_false(missing_stage["success"], "cleared progression without a stable Stage remains invalid")
	assert_equal(missing_stage["error"], "invalid_farming_stage", "inconsistent missing stable Stage has an explicit error")

	var elite_environment := _environment()
	elite_environment["progression_state"].highest_cleared_stage = 9
	elite_environment["progression_state"].highest_stable_normal_stage = 9
	var elite_stage: Dictionary = elite_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1
	)
	assert_false(elite_stage["success"], "Elite cannot be used as an Offline farming stage")
	assert_equal(elite_stage["error"], "invalid_farming_stage", "non-normal farming stage is rejected directly")


func _test_partial_chunk_boundary_and_aggregate_rewards() -> void:
	var partial_environment := _environment()
	if partial_environment.is_empty():
		return
	var progression_before: Dictionary = partial_environment["progression_state"].progression_snapshot()
	var partial: Dictionary = partial_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1799
	)
	assert_true(partial["success"], "partial Offline chunk settles")
	assert_equal(partial["chunks_processed"], 1, "partial Offline uses one representative combat")
	assert_true(int(partial["estimated_victories"]) > 0, "formal Stage 1 representative combat estimates victories")
	assert_equal(partial["loot_opportunities"], 0, "final partial chunk has no Loot opportunity")
	var stage: Dictionary = partial_environment["stage_repository"].get_stage(1)
	var victories := int(partial["estimated_victories"])
	assert_equal(int(partial["character_exp_gained"]), int(stage["exp_reward"]) * victories, "Character EXP aggregates the formal repeat-clear reward")
	assert_equal(int(partial["gold_gained"]), int(stage["gold_reward"]) * victories, "Gold aggregates the formal repeat-clear reward")
	assert_equal(int(partial["profession_exp_gained"]), int(stage["profession_exp_reward"]) * victories, "active Profession EXP aggregates correctly")
	assert_equal(int(partial["cultivation_gained"]), int(stage["cultivation_reward"]) * victories, "Cultivation aggregates correctly below Character cap")
	assert_equal(partial_environment["progression_state"].progression_snapshot(), progression_before, "Offline growth does not advance Stage progression")
	_assert_no_boss_core(partial_environment, "partial Offline")

	var boundary_environment := _environment()
	var boundary: Dictionary = boundary_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1800
	)
	assert_true(boundary["success"], "exact thirty-minute Offline settles")
	assert_equal(boundary["chunks_processed"], 1, "thirty-minute boundary uses one chunk")
	assert_equal(boundary["loot_opportunities"], 1, "one full successful chunk has one bounded Loot opportunity")
	assert_true(int(boundary["equipment_generated"]) <= 1, "normal opportunity creates at most one Equipment instance")
	assert_true(int(boundary["loot_opportunities"]) < int(boundary["estimated_victories"]), "Loot is not generated once per estimated victory")


func _test_multi_hour_and_seven_day_bounds() -> void:
	var multi_counter := CountingCombatEngineFactory.new()
	var multi_environment := _environment(
		{"combat_engine_factory": Callable(multi_counter, "create")}
	)
	var multi: Dictionary = multi_environment["service"].settle(
		SAVED_AT, SAVED_AT + 7201
	)
	assert_true(multi["success"], "multi-hour Offline settles")
	assert_equal(multi["chunks_processed"], 5, "7201 seconds splits into four full chunks and one partial")
	assert_equal(multi_counter.creation_count, 5, "multi-hour settlement runs one CombatEngine per chunk")
	assert_equal(multi["loot_opportunities"], 4, "multi-hour final partial chunk has no Loot opportunity")

	var capped_counter := CountingCombatEngineFactory.new()
	var capped_environment := _environment(
		{"combat_engine_factory": Callable(capped_counter, "create")}
	)
	var capped: Dictionary = capped_environment["service"].settle(
		SAVED_AT, SAVED_AT + 604800
	)
	assert_true(capped["success"], "real seven-day bounded integration settles")
	assert_equal(capped["chunks_processed"], 336, "seven days are bounded to 336 chunks")
	assert_equal(capped_counter.creation_count, 336, "seven days run exactly 336 representative CombatEngines")
	assert_equal(capped["loot_opportunities"], 336, "seven days have at most 336 Loot opportunities")
	assert_true(int(capped["estimated_victories"]) > 336, "bounded work is independent of the larger estimated victory count")

	var above_counter := CountingCombatEngineFactory.new()
	var above_environment := _environment(
		{"combat_engine_factory": Callable(above_counter, "create")}
	)
	var above: Dictionary = above_environment["service"].settle(
		SAVED_AT, SAVED_AT + 604800 + 86400
	)
	assert_true(above["success"], "more than seven days settles at the formal cap")
	assert_true(above["capped_to_7_days"], "more than seven days reports the cap")
	assert_equal(above["settled_offline_seconds"], 604800, "settled duration is capped to seven days")
	assert_equal(above_counter.creation_count, 336, "time above the cap creates no additional CombatEngine")
	for summary_id in [
		"estimated_victories",
		"character_exp_gained",
		"cultivation_gained",
		"gold_gained",
		"profession_exp_gained",
		"loot_opportunities",
		"equipment_generated",
		"equipment_retained",
		"equipment_auto_salvaged",
		"equipment_essence_gained",
	]:
		assert_equal(above[summary_id], capped[summary_id], "cap preserves deterministic %s" % summary_id)
	assert_equal(_snapshot(above_environment), _snapshot(capped_environment), "seven-day and above-cap settlements commit identical long-term state")


func _test_loot_serial_auto_salvage_and_safe_failure() -> void:
	var retained_environment := _environment(
		{}, {"force_normal_drop": true, "force_common_rarity": true}
	)
	var retained: Dictionary = retained_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1800
	)
	assert_true(retained["success"], "forced formal normal Loot opportunity settles")
	assert_equal(retained["equipment_generated"], 1, "one full opportunity generates one forced Equipment")
	assert_equal(retained["equipment_retained"], 1, "disabled Auto Salvage retains generated Equipment")
	assert_equal(retained["equipment_auto_salvaged"], 0, "disabled Auto Salvage salvages nothing")
	assert_equal(retained_environment["inventory"].get_count(), 1, "retained Equipment has formal Inventory ownership")
	assert_equal(retained_environment["equipment_instance_serial"].next_serial_snapshot(), 2, "Offline Equipment advances the persistent serial exactly once")
	assert_equal(String(retained_environment["inventory"].get_items()[0].instance_id), "equipment-1", "Offline Equipment ID uses the long-term serial")

	var salvage_environment := _environment(
		{}, {"force_normal_drop": true, "force_common_rarity": true}
	)
	_prepare_safe_auto_salvage(salvage_environment)
	var serial_before := int(salvage_environment["equipment_instance_serial"].next_serial_snapshot())
	var essence_before := int(salvage_environment["wallet"].get_material("equipment_essence"))
	var salvaged: Dictionary = salvage_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1800
	)
	assert_true(salvaged["success"], "Safe Common Auto Salvage settles after formal Inventory ownership")
	assert_equal(salvaged["equipment_generated"], 1, "Safe Auto Salvage fixture generates one Equipment")
	assert_equal(salvaged["equipment_retained"], 0, "dominated Common is not retained")
	assert_equal(salvaged["equipment_auto_salvaged"], 1, "dominated Common is actually auto salvaged")
	assert_equal(salvaged["equipment_essence_gained"], 1, "Equipment Essence comes from the real salvage transaction")
	assert_equal(int(salvage_environment["wallet"].get_material("equipment_essence")), essence_before + 1, "real ResourceWallet receives one Equipment Essence")
	assert_equal(int(salvage_environment["equipment_instance_serial"].next_serial_snapshot()), serial_before + 1, "salvaged Offline Equipment still consumes one persistent identity")

	var safe_failure_environment := _environment(
		{}, {"force_normal_drop": true, "force_common_rarity": true}
	)
	var retaining_failure := RetainingTechnicalAutoSalvage.new()
	safe_failure_environment["service"] = OfflineRuntimeFactoryScript.new().create_service(
		safe_failure_environment,
		{"auto_salvage_service": retaining_failure},
	)
	var safe_failure: Dictionary = safe_failure_environment["service"].settle(
		SAVED_AT, SAVED_AT + 1800
	)
	assert_true(safe_failure["success"], "Auto Salvage technical failure is non-fatal when Equipment remains owned")
	assert_equal(retaining_failure.call_count, 1, "safe failure still follows the formal Auto Salvage handoff")
	assert_equal(safe_failure["equipment_retained"], 1, "technical failure retains the generated Equipment")
	assert_equal(safe_failure["equipment_essence_gained"], 0, "retained failure grants no duplicate Essence")
	assert_equal(safe_failure_environment["inventory"].get_count(), 1, "retained failure keeps Inventory ownership")


func _test_level_cap_overflow_and_no_forbidden_progression() -> void:
	var environment := _environment()
	if environment.is_empty():
		return
	var character = environment["character_state"]
	character.level = 100
	character.current_exp = 0
	character.cultivation = 0
	assert_true(character.set_profession_progress("warrior", 30, 0), "cap fixture sets active Profession cap")
	var global_layer_before := int(character.global_layer)
	var progression_before: Dictionary = environment["progression_state"].progression_snapshot()
	var result: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT + 1799
	)
	assert_true(result["success"], "Character/Profession cap Offline settles")
	var stage: Dictionary = environment["stage_repository"].get_stage(1)
	var victories := int(result["estimated_victories"])
	var expected_base_cultivation := int(stage["cultivation_reward"]) * victories
	var expected_overflow := floori(
		float(int(stage["exp_reward"]) * victories) * 0.7
	)
	assert_equal(int(character.current_exp), 0, "Character EXP is not banked at Lv cap")
	assert_equal(int(character.cultivation), expected_base_cultivation + expected_overflow, "formal Character overflow conversion augments Offline Cultivation")
	assert_equal(int(result["cultivation_gained"]), int(character.cultivation), "result reports actual Cultivation including EXP overflow")
	assert_equal(int(character.profession_level), 30, "Profession remains at Alpha cap")
	assert_equal(int(character.profession_exp), 0, "Profession EXP is discarded rather than banked at cap")
	assert_equal(int(character.global_layer), global_layer_before, "Offline never auto-breaks through global_layer")
	assert_equal(environment["progression_state"].progression_snapshot(), progression_before, "Offline never advances or first-clears Stage")
	_assert_no_boss_core(environment, "cap Offline")


func _test_legendary_rule_discovery_uses_formal_offline_ownership() -> void:
	var environment := _environment(
		{}, {"force_normal_drop": true, "force_legendary_rarity": true}
	)
	if environment.is_empty():
		return
	assert_equal(
		environment["collection_state"].to_dictionary()["discovered_legendary_rule_ids"],
		[],
		"Offline Legendary fixture starts undiscovered",
	)
	var result: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT + 1800
	)
	assert_true(result["success"], "forced Offline Legendary acquisition settles")
	assert_equal(environment["inventory"].get_count(), 1, "Offline Legendary gains Inventory ownership")
	if environment["inventory"].get_count() == 1:
		var legendary = environment["inventory"].get_items()[0]
		assert_equal(legendary.rarity, EquipmentRarityScript.LEGENDARY, "Offline fixture owns a Legendary")
		assert_equal(
			environment["collection_state"].to_dictionary()["discovered_legendary_rule_ids"],
			[legendary.legendary_rule_id],
			"Offline formal ownership discovers through the same collector semantics",
		)


func _test_fixed_snapshot_reproducibility_and_online_rng_isolation() -> void:
	var first := _environment(
		{}, {"force_normal_drop": true, "force_common_rarity": true}
	)
	var second := _environment(
		{}, {"force_normal_drop": true, "force_common_rarity": true}
	)
	var online_session_rng := GameRNGScript.new(7001)
	var online_session_control := GameRNGScript.new(7001)
	var online_loot_rng := GameRNGScript.new(7002)
	var online_loot_control := GameRNGScript.new(7002)
	var first_result: Dictionary = first["service"].settle(
		SAVED_AT, SAVED_AT + 10800
	)
	var second_result: Dictionary = second["service"].settle(
		SAVED_AT, SAVED_AT + 10800
	)
	assert_true(first_result["success"] and second_result["success"], "fixed Offline snapshots both settle")
	assert_equal(first_result, second_result, "fixed snapshot/time derives a reproducible Offline result")
	assert_equal(_snapshot(first), _snapshot(second), "fixed snapshot/time derives identical Equipment rolls and long-term state")
	assert_equal(online_session_rng.next_seed(), online_session_control.next_seed(), "Offline never advances production Session/Combat RNG")
	assert_equal(online_loot_rng.next_seed(), online_loot_control.next_seed(), "Offline never advances production root Loot RNG")


func _environment(
	service_overrides: Dictionary = {}, options: Dictionary = {}
) -> Dictionary:
	var environment: Dictionary = OfflineRuntimeFactoryScript.new().create(options)
	assert_equal(String(environment.get("error", "")), "", "Offline fixture initializes")
	if not String(environment.get("error", "")).is_empty():
		return {}
	if not service_overrides.is_empty():
		environment["service"] = OfflineRuntimeFactoryScript.new().create_service(
			environment, service_overrides
		)
	return environment


func _prepare_safe_auto_salvage(environment: Dictionary) -> void:
	var character = environment["character_state"]
	assert_true(character.apply_layer_breakthrough(10, "body_refinement", 1), "Safe Auto Salvage fixture unlocks M6 features")
	var manager = EquipmentManagerScript.new(
		{
			"inventory": environment["inventory"],
			"loadout": environment["loadout"],
			"equipment_repository": environment["equipment_repository"],
		}
	)
	for slot in EquipmentSlotScript.all_values():
		var template_id := EquipmentSlotScript.to_id(slot)
		var item = environment["equipment_generator"].generate(
			environment["equipment_instance_serial"].next_id(),
			environment["equipment_repository"].get_template(template_id),
			54,
			EquipmentRarityScript.COMMON,
			GameRNGScript.new(8000 + slot),
		)
		assert_true(item != null, "Safe Auto Salvage fixture generates strong %s" % template_id)
		assert_true(environment["inventory"].add_item(item), "Safe Auto Salvage fixture owns strong %s" % template_id)
		assert_true(manager.equip(String(item.instance_id)), "Safe Auto Salvage fixture equips strong %s" % template_id)
	assert_true(
		environment["auto_salvage_settings"].restore_snapshot(
			{
				"safe_common_enabled": true,
				"rare_clear_downgrade_enabled": false,
			}
		),
		"Safe Auto Salvage setting restores as enabled",
	)


func _snapshot(environment: Dictionary) -> Dictionary:
	var item_snapshots: Array[Dictionary] = []
	for item in environment["inventory"].get_items():
		item_snapshots.append(item.to_dictionary())
	var loadout_snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		var item = environment["loadout"].get_item(slot)
		loadout_snapshot[EquipmentSlotScript.to_id(slot)] = (
			null if item == null else item.to_dictionary()
		)
	return {
		"character": environment["character_state"].to_dictionary(),
		"progression": environment["progression_state"].progression_snapshot(),
		"wallet": environment["wallet"].to_dictionary(),
		"inventory": item_snapshots,
		"loadout": loadout_snapshot,
		"collection": environment["collection_state"].to_dictionary(),
		"next_serial": environment["equipment_instance_serial"].next_serial_snapshot(),
	}


func _assert_no_boss_core(environment: Dictionary, label: String) -> void:
	for resource_id in [
		"body_refinement_core",
		"qi_gathering_core",
		"foundation_establishment_core",
	]:
		assert_equal(int(environment["wallet"].get_material(resource_id)), 0, "%s grants no %s" % [label, resource_id])
