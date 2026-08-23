extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload("res://scripts/equipment/auto_salvage_service.gd")
const AutoSalvageSettingsScript = preload("res://scripts/equipment/auto_salvage_settings.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const EquipmentSalvageServiceScript = preload("res://scripts/equipment/equipment_salvage_service.gd")
const FeatureUnlockResolverScript = preload("res://scripts/cultivation/feature_unlock_resolver.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SafeCommonPolicyScript = preload("res://scripts/equipment/safe_common_auto_salvage_policy.gd")
const SessionEventSourceScript = preload(
	"res://tests/support/session_event_source.gd"
)
const SessionLootBridgeScript = preload(
	"res://scripts/loot/session_loot_bridge.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const EVENT_COUNT := 1000
const M6_BATCH_COUNT := 200
const NORMAL_STAGE := 1
const ELITE_STAGE := 9
const BOSS_STAGE := 10

var _configs: Dictionary = {}
var _instance_id_call_count: int = 0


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
		"stages",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_test_thousand_victory_application_soak()
	_test_m6_multi_batch_salvage_ownership_soak()


func _test_thousand_victory_application_soak() -> void:
	var equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var equipment_generator = EquipmentGeneratorScript.new(
		equipment_repository, affix_repository
	)
	var loot_repository = LootRepositoryScript.new(_configs["loot"])
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var root_loot_rng = CountingSeedRNGScript.new(20260822)
	var event_source = SessionEventSourceScript.new()
	var guaranteed_drop_minimum := 0
	for event_index in range(EVENT_COUNT):
		var stage_number := _stage_for_event(event_index)
		if stage_number == ELITE_STAGE:
			guaranteed_drop_minimum += loot_repository.get_guaranteed_equipment_count("elite")
		elif stage_number == BOSS_STAGE:
			guaranteed_drop_minimum += loot_repository.get_guaranteed_equipment_count("boss")
		event_source.append_event(
			"battle_finished",
			{
				"battle_serial": event_index + 1,
				"stage_number": stage_number,
				"outcome": "victory",
				"termination_reason": "unit_died",
				"duration_seconds": 1.0,
			}
		)

	_instance_id_call_count = 0
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": loot_repository,
			"equipment_repository": equipment_repository,
			"equipment_generator": equipment_generator,
			"stage_repository": stage_repository,
			"root_loot_seed_stream": root_loot_rng,
			"instance_id_factory": Callable(self, "_create_instance_id"),
		}
	)
	var bridge = SessionLootBridgeScript.new(
		{
			"session_controller": event_source,
			"loot_generator": loot_generator,
		}
	)
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": bridge,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": equipment_repository,
		}
	)

	assert_true(bridge.process(), "1000-victory bridge batch processes without error")
	assert_equal(bridge.get_session_event_cursor(), EVENT_COUNT, "soak bridge cursor reaches final event")
	assert_equal(root_loot_rng.call_count, EVENT_COUNT, "each valid victory allocates exactly one Loot seed")
	assert_equal(bridge.get_pending_result_count(), EVENT_COUNT, "every victory produces one LootResult")
	assert_true(bridge.drain_pending_errors().is_empty(), "soak bridge reports no runtime error")
	var results: Array = bridge.drain_pending_results()
	var generated_ids: Dictionary = {}
	var generated_drop_count := 0
	var all_results_valid := true
	var all_instance_ids_valid := true
	for result in results:
		if result == null or not result.is_success():
			all_results_valid = false
			continue
		for item in result.get_drops():
			generated_drop_count += 1
			var instance_id := String(item.instance_id)
			if instance_id.is_empty() or generated_ids.has(instance_id):
				all_instance_ids_valid = false
			generated_ids[instance_id] = true
	assert_true(all_results_valid, "all soak LootResults are successful")
	assert_true(
		generated_drop_count >= guaranteed_drop_minimum,
		"elite and boss paths guarantee a large equipment batch"
	)
	assert_true(all_instance_ids_valid, "all generated soak instance IDs are non-empty and unique")
	assert_equal(_instance_id_call_count, generated_drop_count, "instance ID factory runs once per actual drop")

	assert_true(collector.apply_results(results), "collector atomically applies every soak LootResult")
	assert_true(collector.drain_pending_errors().is_empty(), "soak collector reports no partial mutation error")
	assert_equal(inventory.get_count(), generated_drop_count, "Inventory owns every actual generated drop")
	assert_equal(generated_ids.size(), inventory.get_count(), "Inventory has no duplicate instance ownership")
	assert_true(loadout.is_empty(), "soak never mutates EquipmentLoadout")
	var inventory_ids: Dictionary = {}
	var inventory_ownership_valid := true
	for item in inventory.get_items():
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or inventory_ids.has(instance_id):
			inventory_ownership_valid = false
		inventory_ids[instance_id] = true
	assert_true(inventory_ownership_valid, "Inventory storage remains unique after the full batch")
	assert_equal(inventory_ids, generated_ids, "collector ownership exactly matches generated drops")

	var inventory_count_before_noop := inventory.get_count()
	assert_true(bridge.process(), "repeat bridge process with no events is a no-op")
	assert_equal(root_loot_rng.call_count, EVENT_COUNT, "no-op bridge process consumes no extra Loot seed")
	assert_equal(bridge.get_pending_result_count(), 0, "no-op bridge process creates no duplicate Loot")
	assert_true(collector.process(), "collector accepts the empty repeat batch")
	assert_equal(inventory.get_count(), inventory_count_before_noop, "repeat process leaves Inventory unchanged")


func _test_m6_multi_batch_salvage_ownership_soak() -> void:
	var replay_a := _run_m6_salvage_soak()
	var replay_b := _run_m6_salvage_soak()
	assert_equal(replay_b, replay_a, "M6 Loot / Inventory / Salvage soak replays deterministically")
	for health_id in replay_a["health"]:
		assert_true(bool(replay_a["health"][health_id]), "M6 soak ownership invariant: %s" % health_id)
	assert_equal(replay_a["generated_count"], 600, "M6 soak applies 200 guaranteed multi-drop batches")
	assert_true(int(replay_a["auto_salvaged_count"]) > 0, "M6 soak exercises formal Auto Salvage repeatedly")
	assert_true(int(replay_a["manual_salvaged_count"]) > 0, "M6 soak exercises formal batch Manual Salvage repeatedly")
	assert_true((replay_a["inventory"] as Array).size() > 1, "M6 soak retains historical and policy-kept survivors")
	assert_equal(replay_a["actual_essence"], replay_a["expected_essence"], "M6 soak Essence total equals formal rarity yields")
	assert_equal(replay_a["root_loot_seed_calls"], M6_BATCH_COUNT, "M6 soak allocates one Loot seed per batch")
	assert_equal(replay_a["instance_id_calls"], replay_a["generated_count"], "M6 soak creates one stable unique ID per generated item")


func _run_m6_salvage_soak() -> Dictionary:
	var repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var root_loot_rng = CountingSeedRNGScript.new(20260823)
	_instance_id_call_count = 0
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": LootRepositoryScript.new(_configs["loot"]),
			"equipment_repository": repository,
			"equipment_generator": EquipmentGeneratorScript.new(repository, affix_repository),
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"root_loot_seed_stream": root_loot_rng,
			"instance_id_factory": Callable(self, "_create_instance_id"),
		}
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
	var all_owned_ids: Dictionary = {}
	for template_id in repository.get_template_ids():
		var equipped = EquipmentInstanceScript.new(
			"m6-soak-equipped-%s" % template_id,
			template_id,
			1,
			EquipmentRarityScript.COMMON,
			{"hp": 1000000000.0, "atk": 1000000000.0, "def": 1000000000.0},
			[],
		)
		inventory.add_item(equipped)
		manager.equip(equipped.instance_id)
		all_owned_ids[equipped.instance_id] = true
	var historical = EquipmentInstanceScript.new(
		"m6-soak-historical-common",
		"weapon",
		1,
		EquipmentRarityScript.COMMON,
		{"hp": 0.0, "atk": 1.0, "def": 0.0},
		[],
	)
	inventory.add_item(historical)
	all_owned_ids[historical.instance_id] = true
	var collector = LootInventoryCollectorScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	character.global_layer = 10
	var resolver = FeatureUnlockResolverScript.new(_configs["progression"])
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
	var health := {
		"settings_gateway": auto_service.request_safe_common_enabled(true).is_success(),
		"loot_success": true,
		"instance_ids_unique": true,
		"collector_success": true,
		"handoff_one_batch": true,
		"handoff_one_shot": true,
		"handoff_owned": true,
		"historical_not_scanned": true,
		"auto_success": true,
		"manual_success": true,
		"survivor_order": true,
		"ordered_lookup_consistent": true,
		"ownership_exclusive": true,
		"salvaged_lookup_cleared": true,
	}
	var expected_essence := 0
	var auto_salvaged_count := 0
	var manual_salvaged_count := 0
	var generated_fingerprint: Array[Dictionary] = []
	var stale_ids: Dictionary = {}
	for batch_index in range(M6_BATCH_COUNT):
		var stage_number := ELITE_STAGE if batch_index % 2 == 0 else BOSS_STAGE
		var result = loot_generator.generate_for_battle_finished(
			{
				"sequence": batch_index + 1,
				"type": "battle_finished",
				"payload": {
					"battle_serial": batch_index + 1,
					"stage_number": stage_number,
					"outcome": "victory",
				},
			}
		)
		if result == null or not result.is_success():
			health["loot_success"] = false
			continue
		var item_by_id: Dictionary = {}
		for item in result.get_drops():
			var instance_id := String(item.instance_id)
			if instance_id.is_empty() or all_owned_ids.has(instance_id):
				health["instance_ids_unique"] = false
			all_owned_ids[instance_id] = true
			item_by_id[instance_id] = item
			generated_fingerprint.append(item.to_dictionary())
		health["collector_success"] = (
			bool(health["collector_success"])
			and collector.apply_results([result])
			and collector.drain_pending_errors().is_empty()
		)
		var handoffs: Array[Dictionary] = collector.drain_pending_newly_collected()
		health["handoff_one_batch"] = (
			bool(health["handoff_one_batch"]) and handoffs.size() == 1
		)
		health["handoff_one_shot"] = (
			bool(health["handoff_one_shot"])
			and collector.drain_pending_newly_collected().is_empty()
		)
		if handoffs.is_empty():
			continue
		var new_ids: Array = handoffs[0]["instance_ids"]
		for instance_id in new_ids:
			health["handoff_owned"] = (
				bool(health["handoff_owned"])
				and inventory.has_item(String(instance_id))
			)
		var auto_result = auto_service.process_newly_collected(new_ids)
		health["auto_success"] = (
			bool(health["auto_success"])
			and not auto_result.is_gameplay_rejection()
			and not auto_result.is_technical_failure()
		)
		for entry in auto_result.entries:
			if String(entry["decision"]) != "salvaged":
				continue
			var instance_id := String(entry["instance_id"])
			var item = item_by_id.get(instance_id)
			expected_essence += int(repository.get_quality(int(item.rarity))["salvage_essence"])
			auto_salvaged_count += 1
			stale_ids[instance_id] = true
		health["historical_not_scanned"] = (
			bool(health["historical_not_scanned"])
			and inventory.has_item(historical.instance_id)
		)

		var remaining_new_ids: Array[String] = []
		for instance_id in new_ids:
			if inventory.has_item(String(instance_id)):
				remaining_new_ids.append(String(instance_id))
		var manual_targets: Array[String] = []
		for index in range(remaining_new_ids.size()):
			if index % 2 == batch_index % 2:
				manual_targets.append(remaining_new_ids[index])
		if not manual_targets.is_empty():
			var inventory_before := _inventory_id_order(inventory)
			var expected_after: Array[String] = []
			for instance_id in inventory_before:
				if instance_id not in manual_targets:
					expected_after.append(instance_id)
			for instance_id in manual_targets:
				var item = inventory.get_item(instance_id)
				expected_essence += int(repository.get_quality(int(item.rarity))["salvage_essence"])
				manual_salvaged_count += 1
				stale_ids[instance_id] = true
			var manual_result = salvage_service.salvage_batch(manual_targets)
			health["manual_success"] = (
				bool(health["manual_success"]) and manual_result.is_success()
			)
			health["survivor_order"] = (
				bool(health["survivor_order"])
				and _inventory_id_order(inventory) == expected_after
			)
		_validate_m6_soak_ownership(inventory, loadout, stale_ids, health)

	return {
		"health": health,
		"generated_count": generated_fingerprint.size(),
		"generated_fingerprint": generated_fingerprint,
		"auto_salvaged_count": auto_salvaged_count,
		"manual_salvaged_count": manual_salvaged_count,
		"expected_essence": expected_essence,
		"actual_essence": wallet.get_material("equipment_essence"),
		"inventory": _inventory_snapshots(inventory),
		"loadout": _loadout_snapshots(loadout),
		"root_loot_seed_calls": root_loot_rng.call_count,
		"instance_id_calls": _instance_id_call_count,
	}


func _validate_m6_soak_ownership(
	inventory, loadout, stale_ids: Dictionary, health: Dictionary
) -> void:
	var inventory_ids: Dictionary = {}
	for item in inventory.get_items():
		var instance_id := String(item.instance_id)
		if (
			instance_id.is_empty()
			or inventory_ids.has(instance_id)
			or not inventory.has_item(instance_id)
			or inventory.get_item(instance_id) != item
		):
			health["ordered_lookup_consistent"] = false
		inventory_ids[instance_id] = true
	for item in loadout.get_items_by_slot().values():
		if item == null:
			continue
		if inventory_ids.has(String(item.instance_id)):
			health["ownership_exclusive"] = false
	for instance_id in stale_ids:
		if inventory.has_item(String(instance_id)) or inventory.get_item(String(instance_id)) != null:
			health["salvaged_lookup_cleared"] = false


func _inventory_id_order(inventory) -> Array[String]:
	var ids: Array[String] = []
	for item in inventory.get_items():
		ids.append(String(item.instance_id))
	return ids


func _inventory_snapshots(inventory) -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = []
	for item in inventory.get_items():
		snapshots.append(item.to_dictionary())
	return snapshots


func _loadout_snapshots(loadout) -> Dictionary:
	var snapshots: Dictionary = {}
	for slot in loadout.get_items_by_slot():
		var item = loadout.get_item(int(slot))
		snapshots[int(slot)] = null if item == null else item.to_dictionary()
	return snapshots


func _stage_for_event(event_index: int) -> int:
	var cycle_index := event_index % 10
	if cycle_index < 5:
		return NORMAL_STAGE
	if cycle_index < 8:
		return ELITE_STAGE
	return BOSS_STAGE


func _create_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	_instance_id_call_count += 1
	return "soak-%d-%d-%d-%d" % [
		source_sequence, battle_serial, stage_number, drop_index
	]
