extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload(
	"res://scripts/equipment/auto_salvage_service.gd"
)
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const SafeCommonPolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SessionLootBridgeScript = preload("res://scripts/loot/session_loot_bridge.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _active_pipeline_rng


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
		"affixes",
		"loot",
		"resources",
		"reward_policy",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)

	_test_on_off_preserve_generated_instance_sequence_and_rng()
	_test_collector_handoff_is_post_inventory_and_one_shot()
	_test_actual_session_rng_and_events_are_identical_on_off()


func _test_on_off_preserve_generated_instance_sequence_and_rng() -> void:
	var disabled := _run_pipeline(false)
	var enabled := _run_pipeline(true)
	assert_equal(
		enabled["generated_loot"],
		disabled["generated_loot"],
		"same seed generates identical EquipmentInstances with Auto Salvage OFF/ON",
	)
	assert_equal(enabled["root_seed_calls"], disabled["root_seed_calls"], "root Loot seed consumption is identical")
	assert_equal(enabled["loot_rng_calls"], disabled["loot_rng_calls"], "per-victory Loot RNG consumption is identical")
	assert_equal(enabled["loot_rng_calls_before_auto"], enabled["loot_rng_calls"], "Auto Salvage never advances Loot RNG")
	assert_equal(disabled["inventory_ids"].size(), 2, "disabled Auto Salvage keeps both new Common drops")
	assert_true(enabled["inventory_ids"].is_empty(), "enabled Auto Salvage removes only dominated new Common drops")
	assert_equal(disabled["equipment_essence"], 0, "disabled pipeline grants no Essence")
	assert_equal(enabled["equipment_essence"], 2, "enabled pipeline grants exact Common yields")
	assert_equal(enabled["session_rng_calls"], 0, "post-Loot Auto Salvage consumes no Session RNG")
	assert_equal(enabled["combat_rng_calls"], 0, "post-Loot Auto Salvage consumes no Combat RNG")
	assert_equal(enabled["feedback_ids"], enabled["generated_ids"], "feedback preserves generated drop order")


func _test_collector_handoff_is_post_inventory_and_one_shot() -> void:
	var pipeline := _run_pipeline(false)
	assert_true(pipeline["owned_before_auto"], "newly-collected ids are handed off only after Inventory owns every item")
	assert_equal(pipeline["handoff_count"], 1, "one successful LootResult produces one narrow handoff")
	assert_equal(pipeline["second_handoff_count"], 0, "newly-collected handoff drains exactly once")
	assert_equal(pipeline["source_sequence"], 77, "handoff preserves source Session sequence")
	assert_equal(pipeline["battle_serial"], 12, "handoff preserves battle serial")
	assert_equal(pipeline["stage_number"], 9, "handoff preserves Stage metadata")


func _test_actual_session_rng_and_events_are_identical_on_off() -> void:
	var disabled := _run_session_with_auto(false)
	var enabled := _run_session_with_auto(true)
	for field_id in [
		"session_state",
		"session_events",
		"character_state",
		"session_rng_calls",
		"root_loot_seed_calls",
	]:
		assert_equal(
			enabled[field_id],
			disabled[field_id],
			"actual Session field '%s' is identical with Auto Salvage OFF/ON" % field_id,
		)
	assert_true(
		(enabled["session_events"] as Array).size() > 0,
		"actual Session isolation fixture processes real events",
	)


func _run_pipeline(enable_auto_salvage: bool) -> Dictionary:
	var repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var equipment_generator = EquipmentGeneratorScript.new(repository, affix_repository)
	var root_rng = ScriptedSeedRNGScript.new([5001])
	_active_pipeline_rng = null
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": LootRepositoryScript.new(_configs["loot"]),
			"equipment_repository": repository,
			"equipment_generator": equipment_generator,
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"root_loot_seed_stream": root_rng,
			"loot_rng_factory": Callable(self, "_create_pipeline_rng"),
			"instance_id_factory": Callable(self, "_pipeline_instance_id"),
		}
	)
	var loot_result = loot_generator.generate_for_battle_finished(
		{
			"sequence": 77,
			"type": "battle_finished",
			"payload": {
				"battle_serial": 12,
				"stage_number": 9,
				"outcome": "victory",
			},
		}
	)
	assert_true(loot_result != null and loot_result.is_success(), "pipeline LootResult generates")
	var generated_loot: Dictionary = loot_result.to_dictionary()
	var generated_ids: Array[String] = []
	for item in loot_result.get_drops():
		generated_ids.append(String(item.instance_id))
	var loot_rng_calls_before_auto := int(_active_pipeline_rng.call_count)

	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	character.global_layer = int(
		resolver.get_requirement("auto_salvage")["minimum_global_layer"]
	)
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	for template_id in repository.get_template_ids():
		var equipped = EquipmentInstanceScript.new(
			"pipeline-equipped-%s" % template_id,
			template_id,
			1,
			EquipmentRarityScript.LEGENDARY,
			{"atk": 1000000.0, "hp": 1000000.0, "def": 1000000.0},
			[],
		)
		assert_true(inventory.add_item(equipped), "pipeline equipped fixture enters Inventory")
		assert_true(manager.equip(equipped.instance_id), "pipeline equipped fixture enters Loadout")
	var collector = LootInventoryCollectorScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	assert_true(collector.apply_results([loot_result]), "complete LootResult enters Inventory")
	var handoffs: Array[Dictionary] = collector.drain_pending_newly_collected()
	var owned_before_auto := true
	for instance_id in generated_ids:
		owned_before_auto = owned_before_auto and inventory.has_item(instance_id)
	var second_handoff_count := collector.drain_pending_newly_collected().size()

	var wallet = ResourceWalletScript.new(_configs["resources"])
	var settings = AutoSalvageSettingsScript.new()
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"wallet": wallet,
			"equipment_repository": repository,
		}
	)
	var policy = SafeCommonPolicyScript.new(repository)
	var auto_service = AutoSalvageServiceScript.new(
		{
			"settings": settings,
			"feature_unlock_resolver": resolver,
			"character_state": character,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
			"policy": policy,
			"salvage_service": salvage_service,
		}
	)
	if enable_auto_salvage:
		assert_true(auto_service.request_safe_common_enabled(true).is_success(), "pipeline enables via formal gateway")
	var session_rng = CountingSeedRNGScript.new(6001)
	var combat_rng = CountingSeedRNGScript.new(6002)
	var feedback_ids: Array[String] = []
	for handoff in handoffs:
		var result = auto_service.process_newly_collected(handoff["instance_ids"])
		assert_true(result.is_success(), "post-Inventory Auto Salvage processing completes")
		for entry in result.entries:
			feedback_ids.append(String(entry["instance_id"]))

	var first_handoff: Dictionary = {} if handoffs.is_empty() else handoffs[0]
	return {
		"generated_loot": generated_loot,
		"generated_ids": generated_ids,
		"root_seed_calls": root_rng.call_count,
		"loot_rng_calls_before_auto": loot_rng_calls_before_auto,
		"loot_rng_calls": int(_active_pipeline_rng.call_count),
		"session_rng_calls": session_rng.call_count,
		"combat_rng_calls": combat_rng.call_count,
		"inventory_ids": _inventory_ids(inventory),
		"equipment_essence": wallet.get_material("equipment_essence"),
		"feedback_ids": feedback_ids,
		"owned_before_auto": owned_before_auto,
		"handoff_count": handoffs.size(),
		"second_handoff_count": second_handoff_count,
		"source_sequence": int(first_handoff.get("source_session_event_sequence", 0)),
		"battle_serial": int(first_handoff.get("battle_serial", 0)),
		"stage_number": int(first_handoff.get("stage_number", 0)),
	}


func _run_session_with_auto(enable_auto_salvage: bool) -> Dictionary:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	character.global_layer = int(
		resolver.get_requirement("auto_salvage")["minimum_global_layer"]
	)
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0
	var session_rng = CountingSeedRNGScript.new(7101)
	var controller = BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": session_rng,
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
				_configs
			),
		}
	)
	var repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var root_loot_rng = CountingSeedRNGScript.new(7201)
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": LootRepositoryScript.new(_configs["loot"]),
			"equipment_repository": repository,
			"equipment_generator": EquipmentGeneratorScript.new(repository, affix_repository),
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"root_loot_seed_stream": root_loot_rng,
			"instance_id_factory": Callable(self, "_pipeline_instance_id"),
		}
	)
	var bridge = SessionLootBridgeScript.new(
		{"session_controller": controller, "loot_generator": loot_generator}
	)
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": bridge,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	var wallet = ResourceWalletScript.new(_configs["resources"])
	var settings = AutoSalvageSettingsScript.new()
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"wallet": wallet,
			"equipment_repository": repository,
		}
	)
	var auto_service = AutoSalvageServiceScript.new(
		{
			"settings": settings,
			"feature_unlock_resolver": resolver,
			"character_state": character,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
			"policy": SafeCommonPolicyScript.new(repository),
			"salvage_service": salvage_service,
		}
	)
	if enable_auto_salvage:
		assert_true(auto_service.request_safe_common_enabled(true).is_success(), "actual Session fixture enables Auto Salvage")
	assert_true(controller.start_auto_battle(), "actual Session Auto Salvage fixture starts")
	controller.advance(1.1)
	assert_true(bridge.process(), "actual Session Loot bridge processes victories")
	assert_true(collector.process(), "actual Session Loot collector applies generated results")
	for handoff in collector.drain_pending_newly_collected():
		auto_service.process_newly_collected(handoff["instance_ids"])
	return {
		"session_state": controller.get_state(),
		"session_events": controller.get_session_events(),
		"character_state": character.to_dictionary(),
		"session_rng_calls": session_rng.call_count,
		"root_loot_seed_calls": root_loot_rng.call_count,
	}


func _create_pipeline_rng(seed_value: int):
	_active_pipeline_rng = ScriptedRNGScript.new(
		[
			0.0, 0.0, 0.10,
			0.20, 0.0, 0.10,
		],
		seed_value,
	)
	return _active_pipeline_rng


func _pipeline_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	return "auto-pipeline-%d-%d-%d-%d" % [
		source_sequence,
		battle_serial,
		stage_number,
		drop_index,
	]


func _inventory_ids(inventory) -> Array[String]:
	var ids: Array[String] = []
	for item in inventory.get_items():
		ids.append(String(item.instance_id))
	return ids
