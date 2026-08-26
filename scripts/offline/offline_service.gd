class_name OfflineService
extends RefCounted

const AutoSalvageResultScript = preload(
	"res://scripts/equipment/auto_salvage_result.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const StatCalculatorScript = preload(
	"res://scripts/character/stat_calculator.gd"
)
const VictoryRewardContextScript = preload(
	"res://scripts/reward/victory_reward_context.gd"
)

const ERROR_INVALID_CONFIG := "invalid_offline_config"
const ERROR_INVALID_RUNTIME := "invalid_offline_runtime"
const ERROR_INVALID_TIME := "invalid_offline_time"
const ERROR_INVALID_FARMING_STAGE := "invalid_farming_stage"
const ERROR_REPRESENTATIVE_COMBAT := "representative_combat_failed"
const ERROR_INVALID_CYCLE := "invalid_combat_cycle"
const ERROR_REWARD_RESOLUTION := "reward_resolution_failed"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const ERROR_GROWTH_SETTLEMENT := "growth_settlement_failed"
const ERROR_LOOT_GENERATION := "offline_loot_generation_failed"
const ERROR_LOOT_OWNERSHIP := "offline_loot_ownership_failed"

const MAX_INTEGER := 9223372036854775807
const SEED_MODULUS := 2147483647
const COMBAT_SEED_DOMAIN := 104729
const LOOT_SEED_DOMAIN := 130363

var _offline_config: Dictionary = {}
var _core_stats_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _session_runtime_config: Dictionary = {}

var _character_state
var _progression_source
var _stage_repository
var _enemy_factory
var _skill_repository
var _active_skill_resolver
var _legendary_rule_active_set_resolver
var _equipment_loadout
var _equipment_stat_aggregator
var _reward_resolver
var _character_progression_service
var _wallet
var _loot_repository
var _equipment_repository
var _equipment_generator
var _equipment_inventory
var _collection_state
var _equipment_instance_serial
var _auto_salvage_service
var _cultivation_state
var _cultivation_contribution_calculator
var _settlement_cultivation_contribution: Dictionary = {}
var _settlement_profession_exp_multiplier := 1.0

var _combat_rng_factory: Callable
var _combat_engine_factory: Callable
var _loot_rng_factory: Callable


func _init(dependencies: Dictionary = {}) -> void:
	_offline_config = _dictionary_copy(dependencies.get("offline_config"))
	_core_stats_config = _dictionary_copy(dependencies.get("core_stats"))
	_professions_config = _dictionary_copy(dependencies.get("professions"))
	_combat_runtime_config = _dictionary_copy(dependencies.get("combat_runtime"))
	_session_runtime_config = _dictionary_copy(dependencies.get("session_runtime"))
	_character_state = dependencies.get("character_state")
	_progression_source = dependencies.get("progression_source")
	_stage_repository = dependencies.get("stage_repository")
	_enemy_factory = dependencies.get("enemy_factory")
	_skill_repository = dependencies.get("skill_repository")
	_active_skill_resolver = dependencies.get("active_skill_resolver")
	_legendary_rule_active_set_resolver = dependencies.get(
		"legendary_rule_active_set_resolver"
	)
	_equipment_loadout = dependencies.get("equipment_loadout")
	_equipment_stat_aggregator = dependencies.get("equipment_stat_aggregator")
	_reward_resolver = dependencies.get("reward_resolver")
	_character_progression_service = dependencies.get(
		"character_progression_service"
	)
	_wallet = dependencies.get("wallet")
	_loot_repository = dependencies.get("loot_repository")
	_equipment_repository = dependencies.get("equipment_repository")
	_equipment_generator = dependencies.get("equipment_generator")
	_equipment_inventory = dependencies.get("equipment_inventory")
	_collection_state = dependencies.get("collection_state")
	_equipment_instance_serial = dependencies.get("equipment_instance_serial")
	_auto_salvage_service = dependencies.get("auto_salvage_service")
	_cultivation_state = dependencies.get("cultivation_state")
	_cultivation_contribution_calculator = dependencies.get(
		"cultivation_contribution_calculator"
	)

	var combat_rng_factory_value: Variant = dependencies.get("combat_rng_factory")
	_combat_rng_factory = (
		combat_rng_factory_value
		if typeof(combat_rng_factory_value) == TYPE_CALLABLE
		else Callable(self, "_create_default_rng")
	)
	var combat_engine_factory_value: Variant = dependencies.get(
		"combat_engine_factory"
	)
	_combat_engine_factory = (
		combat_engine_factory_value
		if typeof(combat_engine_factory_value) == TYPE_CALLABLE
		else Callable(self, "_create_default_combat_engine")
	)
	var loot_rng_factory_value: Variant = dependencies.get("loot_rng_factory")
	if typeof(loot_rng_factory_value) == TYPE_CALLABLE:
		_loot_rng_factory = loot_rng_factory_value


func settle(saved_at_unix: int, now_unix: int) -> Dictionary:
	var result := _empty_result()
	if saved_at_unix < 0 or now_unix < 0:
		return _fail(result, ERROR_INVALID_TIME, "Offline timestamps must be non-negative")
	var config_error := _configuration_error()
	if not config_error.is_empty():
		return _fail(result, ERROR_INVALID_CONFIG, config_error)

	result["clock_rollback"] = now_unix < saved_at_unix
	result["raw_offline_seconds"] = now_unix - saved_at_unix
	var max_offline_seconds := int(_offline_config["max_offline_seconds"])
	var raw_offline_seconds := int(result["raw_offline_seconds"])
	result["settled_offline_seconds"] = clampi(
		raw_offline_seconds, 0, max_offline_seconds
	)
	result["capped_to_7_days"] = raw_offline_seconds > max_offline_seconds
	if int(result["settled_offline_seconds"]) == 0:
		return result

	var runtime_error := _runtime_error()
	if not runtime_error.is_empty():
		return _fail(result, ERROR_INVALID_RUNTIME, runtime_error)
	var farming := _resolve_farming_stage()
	if not bool(farming.get("success", false)):
		return _fail(
			result,
			ERROR_INVALID_FARMING_STAGE,
			String(farming.get("message", "Offline farming stage is invalid")),
		)
	if not bool(farming.get("has_farming_stage", false)):
		return result
	if not _prepare_cultivation_snapshot():
		return _fail(
			result,
			ERROR_INVALID_RUNTIME,
			"Offline cultivation contribution snapshot is invalid",
		)
	var farming_stage: Dictionary = farming["stage"]
	var farming_stage_number := int(farming_stage["number"])
	result["farming_stage"] = farming_stage_number

	var combat_seed_stream = _create_rng(
		_derive_seed(saved_at_unix, farming_stage_number, COMBAT_SEED_DOMAIN),
		_combat_rng_factory,
	)
	if combat_seed_stream == null or not combat_seed_stream.has_method("next_seed"):
		return _fail(result, ERROR_INVALID_RUNTIME, "Offline combat seed stream is invalid")
	var loot_seed_stream = GameRNGScript.new(
		_derive_seed(saved_at_unix, farming_stage_number, LOOT_SEED_DOMAIN)
	)
	var loot_generator = _create_loot_generator(loot_seed_stream)
	var loot_collector = LootInventoryCollectorScript.new(
		{
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
			"equipment_repository": _equipment_repository,
			"collection_state": _collection_state,
		}
	)

	var chunk_seconds := int(_offline_config["settlement_chunk_seconds"])
	var remaining_seconds := int(result["settled_offline_seconds"])
	var chunk_index := 0
	while remaining_seconds > 0:
		var current_chunk_seconds := mini(chunk_seconds, remaining_seconds)
		remaining_seconds -= current_chunk_seconds
		chunk_index += 1
		result["chunks_processed"] = chunk_index

		var legendary_rule_resolution := _resolve_active_legendary_rules(
			int(_character_state.get("global_layer"))
		)
		if not bool(legendary_rule_resolution.get("success", false)):
			return _fail(
				result,
				ERROR_REPRESENTATIVE_COMBAT,
				"Offline active Legendary Rule set is invalid",
			)
		var representative := _run_representative_combat(
			farming_stage,
			int(combat_seed_stream.call("next_seed")),
			legendary_rule_resolution["active_rule_ids"],
			legendary_rule_resolution["active_rules"],
		)
		if not bool(representative.get("success", false)):
			return _fail(
				result,
				String(representative.get("error", ERROR_REPRESENTATIVE_COMBAT)),
				String(representative.get("message", "Representative combat failed")),
			)

		var estimated_victories := 0
		if String(representative.get("outcome", "")) == "victory":
			var cycle_seconds := float(representative.get("cycle_seconds", 0.0))
			if not is_finite(cycle_seconds) or cycle_seconds <= 0.0:
				return _fail(
					result, ERROR_INVALID_CYCLE, "Representative combat cycle is invalid"
				)
			var estimated_value := float(current_chunk_seconds) / cycle_seconds
			if not is_finite(estimated_value) or estimated_value > float(MAX_INTEGER):
				return _fail(
					result, ERROR_NUMERIC_OVERFLOW, "Estimated victory count overflowed"
				)
			estimated_victories = maxi(0, floori(estimated_value))
		if not _checked_add_result(
			result, "estimated_victories", estimated_victories
		):
			return _fail(result, ERROR_NUMERIC_OVERFLOW, "Total victory count overflowed")

		if estimated_victories > 0:
			var growth := _settle_growth(farming_stage, estimated_victories)
			if not bool(growth.get("success", false)):
				return _fail(
					result,
					String(growth.get("error", ERROR_GROWTH_SETTLEMENT)),
					String(growth.get("message", "Offline growth settlement failed")),
				)
			for summary_id in [
				"character_exp_gained",
				"cultivation_gained",
				"gold_gained",
				"profession_exp_gained",
			]:
				if not _checked_add_result(
					result, summary_id, int(growth.get(summary_id, 0))
				):
					return _fail(
						result, ERROR_NUMERIC_OVERFLOW, "Offline result summary overflowed"
					)

		if current_chunk_seconds == chunk_seconds and estimated_victories > 0:
			if not _checked_add_result(result, "loot_opportunities", 1):
				return _fail(result, ERROR_NUMERIC_OVERFLOW, "Loot opportunity count overflowed")
			var loot := _settle_loot_opportunity(
				loot_generator, loot_collector, farming_stage_number, chunk_index
			)
			if not bool(loot.get("success", false)):
				return _fail(
					result,
					String(loot.get("error", ERROR_LOOT_GENERATION)),
					String(loot.get("message", "Offline Loot settlement failed")),
				)
			for summary_id in [
				"equipment_generated",
				"equipment_retained",
				"equipment_auto_salvaged",
				"equipment_essence_gained",
			]:
				if not _checked_add_result(
					result, summary_id, int(loot.get(summary_id, 0))
				):
					return _fail(
						result, ERROR_NUMERIC_OVERFLOW, "Offline Loot summary overflowed"
					)
	return result


func _settle_growth(stage: Dictionary, victory_count: int) -> Dictionary:
	var profession_id := String(_character_state.get("profession_id"))
	var profession_level := int(_character_state.get("profession_level"))
	var context = VictoryRewardContextScript.new(
		1,
		int(stage["number"]),
		String(stage["enemy_type_id"]),
		false,
		profession_id,
		profession_level,
		stage,
		_settlement_profession_exp_multiplier,
	)
	var grant = _reward_resolver.call("resolve", context)
	if not _object_has_methods(grant, ["to_dictionary"]):
		return _failure_data(
			ERROR_REWARD_RESOLUTION,
			"BattleRewardResolver rejected repeat-clear Offline rewards: %s"
			% String(_reward_resolver.call("get_last_error")),
		)
	var grant_data: Dictionary = grant.call("to_dictionary")
	var scaled_profession_exp := _scaled_profession_exp(
		int(grant_data.get("profession_exp", -1)),
		_settlement_profession_exp_multiplier,
	)
	if scaled_profession_exp < 0:
		return _failure_data(
			ERROR_NUMERIC_OVERFLOW,
			"Offline Profession EXP multiplier overflowed",
		)
	grant_data["profession_exp"] = scaled_profession_exp
	if (
		int(grant_data.get("boss_first_clear_exp_bonus", 0)) != 0
		or not _dictionary_copy(grant_data.get("materials")).is_empty()
	):
		return _failure_data(
			ERROR_REWARD_RESOLUTION,
			"Offline repeat-clear rewards must not contain first-clear grants",
		)
	var aggregated: Dictionary = {}
	for reward_id in [
		"character_exp", "cultivation", "gold", "profession_exp"
	]:
		var multiplied := _checked_multiply(
			int(grant_data.get(reward_id, -1)), victory_count
		)
		if not bool(multiplied.get("success", false)):
			return _failure_data(
				ERROR_NUMERIC_OVERFLOW,
				"Offline %s aggregation overflowed" % reward_id,
			)
		aggregated[reward_id] = int(multiplied["value"])

	var character_preview = _character_progression_service.call(
		"preview_character_growth",
		_character_state,
		int(aggregated["character_exp"]),
		int(aggregated["cultivation"]),
	)
	var profession_preview = _character_progression_service.call(
		"preview_profession_growth",
		_character_state,
		profession_id,
		int(aggregated["profession_exp"]),
	)
	var wallet_delta := {"gold": int(aggregated["gold"])}
	if (
		not _progression_result_succeeded(character_preview)
		or not _progression_result_succeeded(profession_preview)
		or not bool(_wallet.call("can_apply_delta", wallet_delta))
	):
		return _failure_data(
			ERROR_GROWTH_SETTLEMENT,
			"Offline growth preflight was rejected",
		)

	var cultivation_before := int(_character_state.get("cultivation"))
	var character_result = _character_progression_service.call(
		"apply_character_growth",
		_character_state,
		int(aggregated["character_exp"]),
		int(aggregated["cultivation"]),
	)
	if not _progression_result_succeeded(character_result):
		return _failure_data(
			ERROR_GROWTH_SETTLEMENT, "Character growth commit failed"
		)
	var profession_result = _character_progression_service.call(
		"apply_profession_growth",
		_character_state,
		profession_id,
		int(aggregated["profession_exp"]),
	)
	if not _progression_result_succeeded(profession_result):
		return _failure_data(
			ERROR_GROWTH_SETTLEMENT, "Profession growth commit failed"
		)
	if not bool(_wallet.call("apply_delta", wallet_delta)):
		return _failure_data(ERROR_GROWTH_SETTLEMENT, "Gold commit failed")
	var cultivation_after := int(_character_state.get("cultivation"))
	if cultivation_after < cultivation_before:
		return _failure_data(
			ERROR_GROWTH_SETTLEMENT, "Cultivation regressed during Offline growth"
		)
	return {
		"success": true,
		"error": "",
		"message": "",
		"character_exp_gained": int(aggregated["character_exp"]),
		"cultivation_gained": cultivation_after - cultivation_before,
		"gold_gained": int(aggregated["gold"]),
		"profession_exp_gained": int(aggregated["profession_exp"]),
	}


func _settle_loot_opportunity(
	loot_generator,
	loot_collector,
	farming_stage_number: int,
	chunk_index: int
) -> Dictionary:
	var event := {
		"sequence": chunk_index,
		"type": "battle_finished",
		"payload": {
			"battle_serial": chunk_index,
			"stage_number": farming_stage_number,
			"outcome": "victory",
		},
	}
	var loot_result = loot_generator.call("generate_for_battle_finished", event)
	if not _object_has_methods(loot_result, ["is_success", "get_drops"]):
		return _failure_data(
			ERROR_LOOT_GENERATION,
			"LootGenerator returned no valid result: %s"
			% String(loot_generator.call("get_last_error")),
		)
	if not bool(loot_result.call("is_success")):
		return _failure_data(
			ERROR_LOOT_GENERATION,
			"LootGenerator failed after allocating an Offline seed",
		)
	var drops_value: Variant = loot_result.call("get_drops")
	if typeof(drops_value) != TYPE_ARRAY:
		return _failure_data(ERROR_LOOT_GENERATION, "Loot drops are invalid")
	var drops: Array = drops_value
	if not bool(loot_collector.call("apply_results", [loot_result])):
		return _failure_data(
			ERROR_LOOT_OWNERSHIP,
			"Inventory rejected Offline Loot: %s"
			% String(loot_collector.call("get_last_error")),
		)
	var generated_ids: Array[String] = []
	for drop in drops:
		var instance_id := String(drop.get("instance_id"))
		if instance_id.is_empty():
			return _failure_data(
				ERROR_LOOT_OWNERSHIP, "Generated Equipment has no instance_id"
			)
		generated_ids.append(instance_id)
	if generated_ids.is_empty():
		return _loot_success(0, 0, 0, 0)

	var essence_before := int(_wallet.call("get_material", "equipment_essence"))
	var auto_result = _auto_salvage_service.call(
		"process_newly_collected", generated_ids
	)
	var generated_id_set: Dictionary = {}
	for instance_id in generated_ids:
		generated_id_set[instance_id] = true
	var salvaged_ids: Dictionary = {}
	var reported_essence := 0
	if _object_has_methods(auto_result, ["to_dictionary"]):
		var auto_data: Dictionary = auto_result.call("to_dictionary")
		reported_essence = int(auto_data.get("total_essence", 0))
		var entries_value: Variant = auto_data.get("entries", [])
		if typeof(entries_value) == TYPE_ARRAY:
			for entry_value in entries_value as Array:
				if typeof(entry_value) != TYPE_DICTIONARY:
					continue
				var entry: Dictionary = entry_value
				if String(entry.get("decision", "")) == "salvaged":
					var salvaged_id := String(entry.get("instance_id", ""))
					if not generated_id_set.has(salvaged_id):
						return _failure_data(
							ERROR_LOOT_OWNERSHIP,
							"Auto Salvage reported an unrelated Equipment instance",
						)
					salvaged_ids[salvaged_id] = true

	var retained := 0
	for instance_id in generated_ids:
		if bool(_equipment_inventory.call("has_item", instance_id)):
			retained += 1
			continue
		if not salvaged_ids.has(instance_id):
			return _failure_data(
				ERROR_LOOT_OWNERSHIP,
				"Offline Equipment '%s' lost ownership without successful salvage"
				% instance_id,
			)
	var essence_after := int(_wallet.call("get_material", "equipment_essence"))
	if (
		essence_after < essence_before
		or essence_after - essence_before != reported_essence
	):
		return _failure_data(
			ERROR_LOOT_OWNERSHIP,
			"Auto Salvage Equipment Essence result does not match Wallet state",
		)
	return _loot_success(
		generated_ids.size(),
		retained,
		salvaged_ids.size(),
		essence_after - essence_before,
	)


func _run_representative_combat(
	stage: Dictionary,
	combat_seed: int,
	active_legendary_rule_ids: Array,
	active_legendary_rules: Array,
) -> Dictionary:
	var contribution_value: Variant = _equipment_stat_aggregator.call(
		"aggregate", _equipment_loadout
	)
	if typeof(contribution_value) != TYPE_DICTIONARY:
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Equipment stat aggregation failed"
		)
	var player_stats := StatCalculatorScript.calculate(
		_character_state,
		_core_stats_config,
		_professions_config,
		(contribution_value as Dictionary).duplicate(true),
		_settlement_cultivation_contribution,
	)
	if not _valid_player_stats(player_stats):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Offline player stats are invalid"
		)
	var enemy = _enemy_factory.call("create_from_stage", stage.duplicate(true))
	if not _object_has_methods(enemy, ["to_dictionary"]):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Offline EnemyFactory failed"
		)
	var profession_id := String(_character_state.get("profession_id"))
	var profession_level := int(_character_state.get("profession_level"))
	var skills := _resolve_active_skills(
		profession_id, int(_character_state.get("global_layer"))
	)
	if skills.is_empty():
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Offline active skills are invalid"
		)
	var combat_rng = _create_rng(combat_seed, _combat_rng_factory)
	if combat_rng == null or not combat_rng.has_method("next_float"):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Offline Combat RNG creation failed"
		)
	var combat_engine = _combat_engine_factory.call(
		_core_stats_config.duplicate(true),
		_combat_runtime_config.duplicate(true),
		combat_rng,
	)
	if not _object_has_methods(
		combat_engine, ["start_battle", "run_to_completion"]
	):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Offline CombatEngine creation failed"
		)
	if not bool(
		combat_engine.call(
			"start_battle",
			player_stats,
			profession_id,
			profession_level,
			enemy,
			skills,
			active_legendary_rule_ids.duplicate(),
			active_legendary_rules.duplicate(true),
		)
	):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Representative combat start was rejected"
		)
	var combat_result = combat_engine.call("run_to_completion")
	if not _object_has_methods(combat_result, ["to_dictionary"]):
		return _failure_data(
			ERROR_REPRESENTATIVE_COMBAT, "Representative combat returned no result"
		)
	var combat_data: Dictionary = combat_result.call("to_dictionary")
	var duration_seconds := float(combat_data.get("duration_seconds", -1.0))
	var transition_seconds := float(
		_session_runtime_config.get("encounter_transition_seconds", 0.0)
	)
	if (
		not is_finite(duration_seconds)
		or duration_seconds < 0.0
		or not is_finite(transition_seconds)
		or transition_seconds <= 0.0
	):
		return _failure_data(
			ERROR_INVALID_CYCLE, "Representative combat duration is invalid"
		)
	return {
		"success": true,
		"error": "",
		"message": "",
		"outcome": String(combat_data.get("outcome", "")),
		"cycle_seconds": duration_seconds + transition_seconds,
	}


func _resolve_farming_stage() -> Dictionary:
	var progression_value: Variant = _progression_source.call(
		"progression_snapshot"
	)
	if typeof(progression_value) != TYPE_DICTIONARY:
		return {"success": false, "message": "Progression snapshot is invalid"}
	var resolved: Dictionary = FarmingStageResolverScript.new().resolve(
		progression_value, _stage_repository
	)
	if not bool(resolved.get("success", false)):
		return {
			"success": false,
			"message": String(
				resolved.get("message", "Offline farming stage is invalid")
			),
		}
	if not bool(resolved.get("has_stage", false)):
		return {"success": true, "has_farming_stage": false}
	var farming_stage_number := int(resolved["stage_number"])
	var stage_value: Variant = _stage_repository.call(
		"get_stage", farming_stage_number
	)
	if (
		typeof(stage_value) != TYPE_DICTIONARY
		or int((stage_value as Dictionary).get("number", 0)) != farming_stage_number
	):
		return {"success": false, "message": "Farming stage is unavailable"}
	return {
		"success": true,
		"has_farming_stage": true,
		"stage": (stage_value as Dictionary).duplicate(true),
	}


func _configuration_error() -> String:
	for field_id in ["max_offline_seconds", "settlement_chunk_seconds"]:
		if not _is_integer_number(_offline_config.get(field_id)):
			return "offline.%s must be an integer" % field_id
		if int(_offline_config[field_id]) <= 0:
			return "offline.%s must be positive" % field_id
	if int(_offline_config["settlement_chunk_seconds"]) > int(
		_offline_config["max_offline_seconds"]
	):
		return "Offline chunk duration exceeds the maximum Offline duration"
	if (
		_core_stats_config.is_empty()
		or _professions_config.is_empty()
		or _combat_runtime_config.is_empty()
		or _session_runtime_config.is_empty()
	):
		return "Offline formal combat configurations are incomplete"
	return ""


func _runtime_error() -> String:
	var requirements := [
		[_progression_source, ["progression_snapshot"]],
		[_stage_repository, ["get_stage", "get_stage_numbers"]],
		[_enemy_factory, ["create_from_stage"]],
		[_skill_repository, ["get_primary_skill"]],
		[_equipment_loadout, ["get_items_by_slot"]],
		[_equipment_stat_aggregator, ["aggregate"]],
		[_reward_resolver, ["resolve", "get_last_error"]],
		[
			_character_progression_service,
			[
				"preview_character_growth",
				"apply_character_growth",
				"preview_profession_growth",
				"apply_profession_growth",
			],
		],
		[_wallet, ["can_apply_delta", "apply_delta", "get_material"]],
		[_loot_repository, ["is_valid"]],
		[_equipment_repository, ["is_valid"]],
		[_equipment_generator, ["is_valid", "generate"]],
		[_equipment_inventory, ["has_item"]],
		[
			_collection_state,
			[
				"to_dictionary",
				"restore_snapshot",
				"can_discover_legendary_rules",
				"discover_legendary_rules",
			],
		],
		[_equipment_instance_serial, ["next_id"]],
		[_auto_salvage_service, ["process_newly_collected"]],
	]
	if _active_skill_resolver != null:
		requirements.append(
			[_active_skill_resolver, ["is_valid", "resolve"]]
		)
	if _legendary_rule_active_set_resolver != null:
		requirements.append(
			[_legendary_rule_active_set_resolver, ["is_valid", "resolve"]]
		)
	if typeof(_character_state) != TYPE_OBJECT or _character_state == null:
		return "CharacterState is unavailable"
	for requirement in requirements:
		if not _object_has_methods(requirement[0], requirement[1]):
			return "Offline runtime dependency is unavailable"
	if not _combat_rng_factory.is_valid() or not _combat_engine_factory.is_valid():
		return "Offline combat factories are unavailable"
	if (
		_legendary_rule_active_set_resolver != null
		and not bool(_legendary_rule_active_set_resolver.call("is_valid"))
	):
		return "Offline Legendary Rule resolver is invalid"
	return ""


func _resolve_active_skills(
	profession_id: String, global_layer: int
) -> Array[Dictionary]:
	if _active_skill_resolver != null:
		if not bool(_active_skill_resolver.call("is_valid")):
			return []
		var resolved_value: Variant = _active_skill_resolver.call(
			"resolve", profession_id, global_layer
		)
		if typeof(resolved_value) != TYPE_ARRAY:
			return []
		var resolved: Array[Dictionary] = []
		for skill_value in resolved_value as Array:
			if typeof(skill_value) != TYPE_DICTIONARY:
				return []
			resolved.append((skill_value as Dictionary).duplicate(true))
		return resolved
	var primary_value: Variant = _skill_repository.call(
		"get_primary_skill", profession_id
	)
	if typeof(primary_value) != TYPE_DICTIONARY:
		return []
	var primary: Dictionary = (primary_value as Dictionary).duplicate(true)
	return [] if primary.is_empty() else [primary]


func _resolve_active_legendary_rules(global_layer: int) -> Dictionary:
	if _legendary_rule_active_set_resolver == null:
		return {"success": true, "active_rule_ids": [], "active_rules": []}
	var resolved_value: Variant = _legendary_rule_active_set_resolver.call(
		"resolve", global_layer
	)
	if typeof(resolved_value) != TYPE_DICTIONARY:
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	var resolved: Dictionary = resolved_value
	if (
		not bool(resolved.get("success", false))
		or typeof(resolved.get("active_rule_ids")) != TYPE_ARRAY
		or typeof(resolved.get("active_rules")) != TYPE_ARRAY
	):
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	var active_rule_ids: Array[String] = []
	var active_rules: Array[Dictionary] = []
	var seen: Dictionary = {}
	var resolved_ids: Array = resolved["active_rule_ids"]
	var resolved_rules: Array = resolved["active_rules"]
	if resolved_ids.size() != resolved_rules.size():
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	for index in range(resolved_ids.size()):
		var id_value: Variant = resolved_ids[index]
		if typeof(id_value) != TYPE_STRING:
			return {"success": false, "active_rule_ids": [], "active_rules": []}
		var rule_id := String(id_value)
		var rule_value: Variant = resolved_rules[index]
		if (
			rule_id.is_empty()
			or seen.has(rule_id)
			or typeof(rule_value) != TYPE_DICTIONARY
			or String((rule_value as Dictionary).get("id", "")) != rule_id
		):
			return {"success": false, "active_rule_ids": [], "active_rules": []}
		seen[rule_id] = true
		active_rule_ids.append(rule_id)
		active_rules.append((rule_value as Dictionary).duplicate(true))
	return {
		"success": true,
		"active_rule_ids": active_rule_ids,
		"active_rules": active_rules,
	}


func _prepare_cultivation_snapshot() -> bool:
	_settlement_cultivation_contribution = {}
	_settlement_profession_exp_multiplier = 1.0
	if _cultivation_state == null and _cultivation_contribution_calculator == null:
		return true
	if (
		not _object_has_methods(_cultivation_state, ["to_dictionary"])
		or not _object_has_methods(
			_cultivation_contribution_calculator,
			["calculate", "profession_exp_multiplier"]
		)
	):
		return false
	var cultivation_value: Variant = _cultivation_state.call("to_dictionary")
	if typeof(cultivation_value) != TYPE_DICTIONARY:
		return false
	var cultivation: Dictionary = (cultivation_value as Dictionary).duplicate(true)
	var contribution_value: Variant = _cultivation_contribution_calculator.call(
		"calculate", cultivation
	)
	var multiplier := float(
		_cultivation_contribution_calculator.call(
			"profession_exp_multiplier", cultivation
		)
	)
	if (
		typeof(contribution_value) != TYPE_DICTIONARY
		or (contribution_value as Dictionary).is_empty()
		or not is_finite(multiplier)
		or multiplier <= 0.0
	):
		return false
	_settlement_cultivation_contribution = (
		(contribution_value as Dictionary).duplicate(true)
	)
	_settlement_profession_exp_multiplier = multiplier
	return true


func _create_loot_generator(loot_seed_stream):
	var dependencies := {
		"loot_repository": _loot_repository,
		"equipment_repository": _equipment_repository,
		"equipment_generator": _equipment_generator,
		"stage_repository": _stage_repository,
		"root_loot_seed_stream": loot_seed_stream,
		"instance_id_factory": Callable(_equipment_instance_serial, "next_id"),
	}
	if _loot_rng_factory.is_valid():
		dependencies["loot_rng_factory"] = _loot_rng_factory
	return LootGeneratorScript.new(dependencies)


func _create_default_rng(seed_value: int):
	return GameRNGScript.new(seed_value)


func _create_default_combat_engine(
	core_stats: Dictionary, combat_runtime: Dictionary, combat_rng
):
	return CombatEngineScript.new(core_stats, combat_runtime, combat_rng)


func _create_rng(seed_value: int, factory: Callable):
	if not factory.is_valid():
		return null
	return factory.call(seed_value)


static func _derive_seed(
	saved_at_unix: int, farming_stage_number: int, domain: int
) -> int:
	var timestamp_component := saved_at_unix % SEED_MODULUS
	var mixed := (
		timestamp_component * 48271
		+ farming_stage_number * 69621
		+ domain
	) % SEED_MODULUS
	return maxi(1, mixed)


static func _checked_multiply(value: int, count: int) -> Dictionary:
	if value < 0 or count < 0:
		return {"success": false}
	if value > 0 and count > MAX_INTEGER / value:
		return {"success": false}
	return {"success": true, "value": value * count}


static func _scaled_profession_exp(base_amount: int, multiplier: float) -> int:
	if base_amount < 0 or not is_finite(multiplier) or multiplier <= 0.0:
		return -1
	var scaled := float(base_amount) * multiplier
	if not is_finite(scaled) or scaled > float(MAX_INTEGER):
		return -1
	return floori(scaled)


static func _checked_add_result(
	result: Dictionary, field_id: String, amount: int
) -> bool:
	var current := int(result.get(field_id, 0))
	if amount < 0 or current < 0 or amount > MAX_INTEGER - current:
		return false
	result[field_id] = current + amount
	return true


static func _progression_result_succeeded(value: Variant) -> bool:
	return _object_has_methods(value, ["is_success"]) and bool(
		value.call("is_success")
	)


static func _valid_player_stats(stats: Dictionary) -> bool:
	if stats.is_empty():
		return false
	for stat_id in ["hp", "atk", "def", "aps"]:
		var value: Variant = stats.get(stat_id)
		if (
			typeof(value) not in [TYPE_INT, TYPE_FLOAT]
			or not is_finite(float(value))
			or float(value) < 0.0
		):
			return false
	return float(stats.get("hp", 0.0)) > 0.0


static func _is_integer_number(value: Variant) -> bool:
	return (
		typeof(value) in [TYPE_INT, TYPE_FLOAT]
		and is_finite(float(value))
		and is_equal_approx(float(value), float(int(value)))
	)


static func _empty_result() -> Dictionary:
	return {
		"raw_offline_seconds": 0,
		"settled_offline_seconds": 0,
		"capped_to_7_days": false,
		"clock_rollback": false,
		"farming_stage": 0,
		"chunks_processed": 0,
		"estimated_victories": 0,
		"character_exp_gained": 0,
		"cultivation_gained": 0,
		"gold_gained": 0,
		"profession_exp_gained": 0,
		"loot_opportunities": 0,
		"equipment_generated": 0,
		"equipment_retained": 0,
		"equipment_auto_salvaged": 0,
		"equipment_essence_gained": 0,
		"success": true,
		"error": "",
		"message": "",
	}


static func _loot_success(
	generated: int, retained: int, salvaged: int, essence: int
) -> Dictionary:
	return {
		"success": true,
		"error": "",
		"message": "",
		"equipment_generated": generated,
		"equipment_retained": retained,
		"equipment_auto_salvaged": salvaged,
		"equipment_essence_gained": essence,
	}


static func _failure_data(error_id: String, message: String) -> Dictionary:
	return {"success": false, "error": error_id, "message": message}


static func _fail(
	result: Dictionary, error_id: String, message: String
) -> Dictionary:
	result["success"] = false
	result["error"] = error_id
	result["message"] = message
	return result


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
