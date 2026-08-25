extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CollectionStateScript = preload("res://scripts/collection/collection_state.gd")
const DebugEquipmentServiceScript = preload(
	"res://scripts/debug/debug_equipment_service.gd"
)
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentManagerScript = preload(
	"res://scripts/equipment/equipment_manager.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const FailingEquipmentInventoryScript = preload(
	"res://tests/support/failing_equipment_inventory.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload("res://scripts/loot/loot_inventory_collector.gd")
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository
var _equipment_generator
var _loot_repository
var _stage_repository


class FailingGenerator:
	extends RefCounted

	func is_valid() -> bool:
		return true

	func validate_generation(_template, _item_level: int, _rarity: int) -> String:
		return ""

	func generate(_instance_id: String, _template, _item_level: int, _rarity: int, _rng):
		return null

	func get_last_error() -> String:
		return "Injected Debug generation failure"


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in ["equipment", "equipment_slots", "affixes", "loot", "stages"]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_equipment_generator = EquipmentGeneratorScript.new(
		_equipment_repository, _affix_repository
	)
	_loot_repository = LootRepositoryScript.new(_configs["loot"])
	_stage_repository = StageRepositoryScript.new(_configs["stages"])
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_affix_repository.is_valid(), _affix_repository.get_error_report())
	assert_true(_equipment_generator.is_valid(), "formal EquipmentGenerator initializes")
	assert_true(_loot_repository.is_valid(), _loot_repository.get_error_report())
	_test_success_is_deterministic_and_formally_equippable()
	_test_instance_ids_avoid_inventory_and_loadout_collisions()
	_test_invalid_requests_and_failures_leave_ownership_unchanged()
	_test_debug_rng_isolated_from_formal_random_streams()


func _test_success_is_deterministic_and_formally_equippable() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var service = _new_service(inventory, loadout)
	assert_true(service.is_valid(), "Debug Equipment service accepts formal dependencies")
	var first = service.generate_to_inventory(
		"weapon", 25, EquipmentRarityScript.EPIC, 24680
	)
	var second = service.generate_to_inventory(
		"weapon", 25, EquipmentRarityScript.EPIC, 24680
	)
	assert_true(first != null and second != null, "same valid Debug request generates twice")
	if first == null or second == null:
		return
	assert_false(String(first.instance_id).is_empty(), "Debug instance_id is non-empty")
	assert_true(first.instance_id != second.instance_id, "repeated Debug request uses unique instance_id")
	assert_equal(first.main_stats, second.main_stats, "same Debug seed reproduces main_stats")
	assert_equal(first.affixes, second.affixes, "same Debug seed reproduces ordered Affix rolls")
	assert_equal(first.template_id, "weapon", "Debug result keeps requested Template")
	assert_equal(first.item_level, 25, "Debug result keeps requested ItemLevel")
	assert_equal(first.rarity, EquipmentRarityScript.EPIC, "Debug result keeps requested rarity")
	assert_equal(inventory.get_count(), 2, "both generated instances enter live Inventory")
	assert_true(loadout.is_empty(), "Debug generation never auto-equips")

	var manager = _new_manager(inventory, loadout)
	assert_true(manager.equip(String(first.instance_id)), "generated equipment uses formal EquipmentManager equip")
	assert_false(inventory.has_item(String(first.instance_id)), "equipped Debug item leaves Inventory ownership")
	assert_true(loadout.has_instance_id(String(first.instance_id)), "equipped Debug item enters Loadout ownership")


func _test_instance_ids_avoid_inventory_and_loadout_collisions() -> void:
	var request_id := "debug-weapon-10-rare-123-1"
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	assert_true(inventory.add_item(_fixed_item(request_id)), "Inventory collision fixture enters ownership")
	var service = _new_service(inventory, loadout)
	var generated = service.generate_to_inventory(
		"weapon", 10, EquipmentRarityScript.RARE, 123
	)
	assert_true(generated != null, "Inventory collision is skipped without RNG")
	if generated != null:
		assert_true(generated.instance_id != request_id, "Debug ID avoids existing Inventory ID")

	var loadout_inventory = EquipmentInventoryScript.new()
	var occupied_loadout = EquipmentLoadoutScript.new()
	assert_true(loadout_inventory.add_item(_fixed_item(request_id)), "Loadout collision fixture starts in Inventory")
	assert_true(
		_new_manager(loadout_inventory, occupied_loadout).equip(request_id),
		"Loadout collision fixture equips through formal manager"
	)
	var loadout_service = _new_service(loadout_inventory, occupied_loadout)
	var after_loadout_collision = loadout_service.generate_to_inventory(
		"weapon", 10, EquipmentRarityScript.RARE, 123
	)
	assert_true(after_loadout_collision != null, "Loadout collision is skipped without RNG")
	if after_loadout_collision == null:
		return
	assert_true(
		after_loadout_collision.instance_id != request_id,
		"Debug ID checks equipped ownership as well as Inventory"
	)
	var rebuilt_service = _new_service(loadout_inventory, occupied_loadout)
	var after_rebuild = rebuilt_service.generate_to_inventory(
		"weapon", 10, EquipmentRarityScript.RARE, 123
	)
	assert_true(after_rebuild != null, "rebuilt service finds another collision-safe suffix")
	if after_rebuild != null:
		assert_true(
			after_rebuild.instance_id != request_id
			and after_rebuild.instance_id != after_loadout_collision.instance_id,
			"serial restart still avoids Inventory and Loadout IDs"
		)


func _test_invalid_requests_and_failures_leave_ownership_unchanged() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var service = _new_service(inventory, loadout)
	var session_rng = GameRNGScript.new(101)
	var expected_session_rng = GameRNGScript.new(101)
	var combat_rng = GameRNGScript.new(202)
	var expected_combat_rng = GameRNGScript.new(202)
	var root_loot_rng = GameRNGScript.new(303)
	var expected_root_loot_rng = GameRNGScript.new(303)
	var per_victory_rng = GameRNGScript.new(404)
	var expected_per_victory_rng = GameRNGScript.new(404)
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	for request in [
		{"template_id": "missing", "item_level": 1, "rarity": EquipmentRarityScript.COMMON},
		{"template_id": "weapon", "item_level": 55, "rarity": EquipmentRarityScript.COMMON},
		{"template_id": "weapon", "item_level": 1, "rarity": EquipmentRarityScript.INVALID},
	]:
		assert_true(
			service.generate_to_inventory(
				String(request["template_id"]),
				int(request["item_level"]),
				int(request["rarity"]),
				999,
			) == null,
			"invalid Debug request is rejected"
		)
		assert_equal(inventory.get_items(), inventory_before, "invalid request leaves Inventory exact")
		assert_equal(loadout.get_items_by_slot(), loadout_before, "invalid request leaves Loadout exact")

	var failing_service = _new_service(inventory, loadout, FailingGenerator.new())
	assert_true(
		failing_service.generate_to_inventory(
			"weapon", 1, EquipmentRarityScript.COMMON, 1
		) == null,
		"generation failure returns no partial equipment"
	)
	assert_equal(inventory.get_items(), inventory_before, "generation failure leaves Inventory exact")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "generation failure leaves Loadout exact")
	assert_contains(failing_service.get_last_error(), "Injected", "generation error remains diagnostic")

	var failing_inventory = FailingEquipmentInventoryScript.new()
	var insert_loadout = EquipmentLoadoutScript.new()
	var insert_service = _new_service(failing_inventory, insert_loadout)
	failing_inventory.fail_next_add = true
	assert_true(
		insert_service.generate_to_inventory(
			"weapon", 1, EquipmentRarityScript.COMMON, 2
		) == null,
		"Inventory insert failure returns no owned instance"
	)
	assert_true(failing_inventory.is_empty(), "failed insert leaves Inventory empty")
	assert_true(insert_loadout.is_empty(), "failed insert leaves Loadout empty")
	assert_contains(insert_service.get_last_error(), "Injected", "insert error remains diagnostic")
	assert_equal(session_rng.next_seed(), expected_session_rng.next_seed(), "all failed Debug requests leave Session RNG exact")
	assert_equal(combat_rng.next_float(), expected_combat_rng.next_float(), "all failed Debug requests leave Combat RNG exact")
	assert_equal(root_loot_rng.next_seed(), expected_root_loot_rng.next_seed(), "all failed Debug requests leave root Loot RNG exact")
	assert_equal(per_victory_rng.next_float(), expected_per_victory_rng.next_float(), "all failed Debug requests leave per-victory Loot RNG exact")


func _test_debug_rng_isolated_from_formal_random_streams() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var service = _new_service(inventory, loadout)
	var session_rng = GameRNGScript.new(111)
	var expected_session_rng = GameRNGScript.new(111)
	var combat_rng = GameRNGScript.new(222)
	var expected_combat_rng = GameRNGScript.new(222)
	var root_loot_rng = GameRNGScript.new(333)
	var expected_root_loot_rng = GameRNGScript.new(333)
	var per_victory_rng = GameRNGScript.new(444)
	var expected_per_victory_rng = GameRNGScript.new(444)
	assert_true(
		service.generate_to_inventory(
			"ring", 41, EquipmentRarityScript.LEGENDARY, 777
		) != null,
		"Debug RNG isolation fixture generates"
	)
	assert_equal(session_rng.next_seed(), expected_session_rng.next_seed(), "Debug generation leaves Session RNG exact")
	assert_equal(combat_rng.next_float(), expected_combat_rng.next_float(), "Debug generation leaves Combat RNG exact")
	assert_equal(root_loot_rng.next_seed(), expected_root_loot_rng.next_seed(), "Debug generation leaves root Loot RNG exact")
	assert_equal(per_victory_rng.next_float(), expected_per_victory_rng.next_float(), "Debug generation leaves per-victory Loot RNG exact")

	var control_loot = _new_loot_generator(GameRNGScript.new(987654))
	var debug_path_loot = _new_loot_generator(GameRNGScript.new(987654))
	var session_event := {
		"sequence": 1,
		"type": "battle_finished",
		"payload": {
			"battle_serial": 1,
			"stage_number": 9,
			"outcome": "victory",
		},
	}
	var control_result = control_loot.generate_for_battle_finished(session_event)
	assert_true(
		service.generate_to_inventory(
			"helmet", 12, EquipmentRarityScript.RARE, 778
		) != null,
		"interleaved Debug request succeeds"
	)
	var debug_path_result = debug_path_loot.generate_for_battle_finished(session_event)
	assert_true(control_result != null and debug_path_result != null, "formal Loot fixtures generate")
	if control_result != null and debug_path_result != null:
		assert_equal(
			debug_path_result.to_dictionary(),
			control_result.to_dictionary(),
			"Debug generation leaves the existing deterministic Loot sequence unchanged"
		)


func _new_service(inventory, loadout, generator = null):
	var collection_state = CollectionStateScript.new(
		_affix_repository.get_legendary_rule_ids()
	)
	var collector = LootInventoryCollectorScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
			"collection_state": collection_state,
		}
	)
	return DebugEquipmentServiceScript.new(
		{
			"equipment_repository": _equipment_repository,
			"affix_repository": _affix_repository,
			"equipment_generator": _equipment_generator if generator == null else generator,
			"loot_inventory_collector": collector,
			"equipment_inventory": inventory,
			"equipment_loadout": loadout,
		}
	)


func _new_manager(inventory, loadout):
	return EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
		}
	)


func _new_loot_generator(root_rng):
	return LootGeneratorScript.new(
		{
			"loot_repository": _loot_repository,
			"equipment_repository": _equipment_repository,
			"equipment_generator": _equipment_generator,
			"stage_repository": _stage_repository,
			"root_loot_seed_stream": root_rng,
			"instance_id_factory": Callable(self, "_loot_instance_id"),
		}
	)


func _loot_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	return "debug-isolation-%d-%d-%d-%d" % [
		source_sequence, battle_serial, stage_number, drop_index
	]


func _fixed_item(instance_id: String):
	return EquipmentInstanceScript.new(
		instance_id,
		"weapon",
		10,
		EquipmentRarityScript.RARE,
		{"atk": 1.0},
		[]
	)
