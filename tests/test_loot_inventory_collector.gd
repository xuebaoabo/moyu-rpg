extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const LootInventoryCollectorScript = preload("res://scripts/loot/loot_inventory_collector.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")
const PendingLootResultSourceScript = preload(
	"res://tests/support/pending_loot_result_source.gd"
)

var _equipment_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_equipment_repository = EquipmentRepositoryScript.new(
		balance.get_config("equipment"), balance.get_config("equipment_slots")
	)
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	if not _equipment_repository.is_valid():
		return

	_test_empty_and_formal_drop_counts_in_order()
	_test_failed_result_is_rejected()
	_test_batch_duplicate_is_atomic()
	_test_inventory_duplicate_is_atomic()
	_test_loadout_duplicate_is_atomic()
	_test_invalid_drop_and_template_are_atomic()
	_test_multiple_results_are_independent_and_stable()
	_test_newly_collected_handoff_is_success_only_and_one_shot()
	_test_dependency_failure_does_not_drain_source()
	_test_collector_consumes_no_rng()


func _test_empty_and_formal_drop_counts_in_order() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	var one := [_item("normal-one", "weapon")]
	var two := [_item("elite-a", "helmet"), _item("elite-b", "chest")]
	var four := [
		_item("boss-a", "gloves"),
		_item("boss-b", "boots"),
		_item("boss-c", "necklace"),
		_item("boss-d", "ring"),
	]
	assert_true(
		collector.apply_results(
			[_result([], "", 1), _result(one, "", 2), _result(two, "", 3), _result(four, "", 4)]
		),
		"0/1/2/4-drop successful LootResults apply in one stable process"
	)
	assert_equal(
		_inventory_ids(inventory),
		["normal-one", "elite-a", "elite-b", "boss-a", "boss-b", "boss-c", "boss-d"],
		"LootResult order and each batch drop order are preserved"
	)
	assert_equal(inventory.get_count(), 7, "empty successful LootResult adds nothing")
	assert_true(collector.drain_pending_errors().is_empty(), "valid LootResults produce no collector errors")


func _test_failed_result_is_rejected() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	var failed = _result([_item("failed-drop", "weapon")], "generation failed", 10)
	assert_false(collector.apply_results([failed]), "failed LootResult is rejected")
	assert_true(inventory.is_empty(), "failed LootResult cannot add its drops")
	assert_contains(collector.get_last_error(), "generation failed", "failed result reason is preserved")
	var errors: Array[Dictionary] = collector.drain_pending_errors()
	assert_equal(errors.size(), 1, "failed LootResult creates one collector error")
	if not errors.is_empty():
		assert_equal(errors[0]["source_session_event_sequence"], 10, "collector error keeps source sequence")
	assert_false(collector.apply_results([{}]), "non-LootResult is rejected explicitly")
	assert_true(inventory.is_empty(), "invalid result object cannot mutate Inventory")


func _test_batch_duplicate_is_atomic() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	var duplicate_batch := [
		_item("batch-a", "weapon"),
		_item("batch-b", "helmet"),
		_item("batch-b", "ring"),
		_item("batch-c", "boots"),
	]
	assert_false(collector.apply_results([_result(duplicate_batch, "", 20)]), "batch duplicate is rejected")
	assert_contains(collector.get_last_error(), "duplicate instance_id", "batch duplicate error is explicit")
	assert_equal(inventory.get_count(), 0, "duplicate four-drop batch inserts zero items")
	assert_true(loadout.is_empty(), "duplicate batch cannot mutate Loadout")


func _test_inventory_duplicate_is_atomic() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	var existing = _item("existing-inventory", "talisman")
	assert_true(inventory.add_item(existing), "Inventory collision fixture adds existing item")
	var before: Array = inventory.get_items()
	var drops := [
		_item("would-be-new", "weapon"),
		_item("existing-inventory", "helmet"),
	]
	assert_false(collector.apply_results([_result(drops, "", 30)]), "Inventory ID collision rejects batch")
	assert_contains(collector.get_last_error(), "Inventory already contains", "Inventory collision is explicit")
	assert_equal(inventory.get_items(), before, "Inventory collision restores exact pre-batch state")
	assert_false(inventory.has_item("would-be-new"), "valid prefix drop is not partially inserted")


func _test_loadout_duplicate_is_atomic() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var equipped = _item("existing-loadout", "ring")
	assert_true(inventory.add_item(equipped), "Loadout collision fixture adds candidate")
	assert_true(manager.equip("existing-loadout"), "Loadout collision fixture equips candidate")
	var collector = _new_collector(inventory, loadout)
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var drops := [
		_item("loadout-prefix", "weapon"),
		_item("existing-loadout", "ring"),
	]
	assert_false(collector.apply_results([_result(drops, "", 40)]), "Loadout ID collision rejects batch")
	assert_contains(collector.get_last_error(), "Loadout already contains", "Loadout collision is explicit")
	assert_equal(inventory.get_items(), inventory_before, "Loadout collision leaves Inventory unchanged")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "Loadout collision leaves Loadout unchanged")
	assert_false(inventory.has_item("loadout-prefix"), "Loadout collision prevents prefix insertion")


func _test_invalid_drop_and_template_are_atomic() -> void:
	var invalid_inventory = EquipmentInventoryScript.new()
	var invalid_loadout = EquipmentLoadoutScript.new()
	var invalid_collector = _new_collector(invalid_inventory, invalid_loadout)
	assert_false(
		invalid_collector.apply_results(
			[_result([_item("valid-prefix", "weapon"), {}], "", 50)]
		),
		"non-EquipmentInstance drop rejects its whole batch"
	)
	assert_contains(invalid_collector.get_last_error(), "not an EquipmentInstance", "invalid drop type is explicit")
	assert_true(invalid_inventory.is_empty(), "invalid drop batch inserts no valid prefix")

	var template_inventory = EquipmentInventoryScript.new()
	var template_loadout = EquipmentLoadoutScript.new()
	var template_collector = _new_collector(template_inventory, template_loadout)
	assert_false(
		template_collector.apply_results(
			[
				_result(
					[_item("template-prefix", "helmet"), _item("unknown-template", "missing")],
					"",
					51
				)
			]
		),
		"unresolvable template rejects its whole batch"
	)
	assert_contains(template_collector.get_last_error(), "Unknown equipment template_id", "template error is explicit")
	assert_true(template_inventory.is_empty(), "invalid template batch inserts no valid prefix")

	var level_inventory = EquipmentInventoryScript.new()
	var level_loadout = EquipmentLoadoutScript.new()
	var level_collector = _new_collector(level_inventory, level_loadout)
	var invalid_level = _item("invalid-level", "weapon")
	invalid_level.item_level = 0
	assert_false(
		level_collector.apply_results([_result([invalid_level], "", 52)]),
		"invalid EquipmentInstance ItemLevel is rejected"
	)
	assert_true(level_inventory.is_empty(), "invalid EquipmentInstance adds nothing")


func _test_multiple_results_are_independent_and_stable() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var results := [
		_result([_item("multi-a", "weapon")], "", 60),
		_result([_item("multi-b", "helmet"), _item("multi-b", "chest")], "", 61),
		_result([_item("multi-c", "boots"), _item("multi-d", "talisman")], "", 62),
	]
	var source = PendingLootResultSourceScript.new(results)
	var collector = _new_collector(inventory, loadout, source)
	assert_false(collector.process(), "one invalid result makes process report failure")
	assert_equal(
		_inventory_ids(inventory),
		["multi-a", "multi-c", "multi-d"],
		"independent valid results before and after failure apply in source order"
	)
	var errors: Array[Dictionary] = collector.drain_pending_errors()
	assert_equal(errors.size(), 1, "only the invalid independent result records an error")
	if not errors.is_empty():
		assert_equal(errors[0]["result_index"], 1, "collector error identifies the failed result index")
	assert_true(collector.process(), "drained source is a successful empty no-op")
	assert_equal(_inventory_ids(inventory), ["multi-a", "multi-c", "multi-d"], "second process cannot duplicate Loot")


func _test_dependency_failure_does_not_drain_source() -> void:
	var source = PendingLootResultSourceScript.new(
		[_result([_item("preserved-pending", "weapon")], "", 65)]
	)
	var collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": source,
			"inventory": null,
			"loadout": EquipmentLoadoutScript.new(),
			"equipment_repository": _equipment_repository,
		}
	)
	assert_false(collector.process(), "missing Inventory fails before source drain")
	assert_equal(
		source.get_pending_result_count(),
		1,
		"dependency failure preserves pending LootResult for a later valid collector"
	)


func _test_newly_collected_handoff_is_success_only_and_one_shot() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	assert_false(
		collector.apply_results(
			[
				_result([_item("handoff-a", "weapon")], "", 80),
				_result(
					[_item("handoff-invalid", "helmet"), _item("handoff-invalid", "chest")],
					"",
					81,
				),
				_result(
					[_item("handoff-b", "boots"), _item("handoff-c", "ring")],
					"",
					82,
				),
			]
		),
		"invalid middle LootResult does not block later independent collection",
	)
	var handoffs: Array[Dictionary] = collector.drain_pending_newly_collected()
	assert_equal(handoffs.size(), 2, "only successful Inventory writes produce handoffs")
	if handoffs.size() == 2:
		assert_equal(handoffs[0]["instance_ids"], ["handoff-a"], "first handoff has only first result ids")
		assert_equal(handoffs[1]["instance_ids"], ["handoff-b", "handoff-c"], "second handoff preserves drop order")
		assert_equal(handoffs[0]["source_session_event_sequence"], 80, "handoff keeps Loot source sequence")
		assert_equal(handoffs[1]["battle_serial"], 82, "handoff keeps Loot battle serial")
	for instance_id in ["handoff-a", "handoff-b", "handoff-c"]:
		assert_true(inventory.has_item(instance_id), "handoff id '%s' is already Inventory-owned" % instance_id)
	assert_false(inventory.has_item("handoff-invalid"), "failed collection creates no handoff ownership")
	assert_true(collector.drain_pending_newly_collected().is_empty(), "newly-collected handoff drains once")


func _test_collector_consumes_no_rng() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collector = _new_collector(inventory, loadout)
	var unrelated_rng = CountingSeedRNGScript.new(987654)
	assert_equal(unrelated_rng.call_count, 0, "collector RNG isolation fixture starts unused")
	assert_true(
		collector.apply_results([_result([_item("rng-free", "necklace")], "", 70)]),
		"collector applies already-generated fixed equipment"
	)
	assert_equal(unrelated_rng.call_count, 0, "collector consumes no RNG stream")
	assert_true(inventory.has_item("rng-free"), "RNG-free collector stores the fixed instance")


func _new_collector(inventory, loadout, source = null):
	return LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": source,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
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


func _result(drops: Array, error: String = "", source_sequence: int = 1):
	return LootResultScript.new(
		source_sequence,
		source_sequence,
		1,
		"normal",
		1000 + source_sequence,
		drops,
		error
	)


func _item(instance_id: String, template_id: String):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 1.0, "def": 1.0},
		[]
	)


func _inventory_ids(inventory) -> Array[String]:
	var ids: Array[String] = []
	for item in inventory.get_items():
		ids.append(String(item.instance_id))
	return ids
