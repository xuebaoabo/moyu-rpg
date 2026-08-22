extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const SessionEventSourceScript = preload(
	"res://tests/support/session_event_source.gd"
)
const SessionLootBridgeScript = preload(
	"res://scripts/loot/session_loot_bridge.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const EVENT_COUNT := 1000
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
	for config_id in ["equipment", "equipment_slots", "affixes", "loot", "stages"]:
		_configs[config_id] = balance.get_config(config_id)
	_test_thousand_victory_application_soak()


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
