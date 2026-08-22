extends "res://tests/support/test_suite.gd"

const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")


func run() -> void:
	_test_empty_inventory_and_single_add()
	_test_stable_order_and_duplicate_rejection()
	_test_queries_and_container_isolation()
	_test_unlimited_capacity()
	_test_loadout_formal_slots_and_guards()


func _test_empty_inventory_and_single_add() -> void:
	var inventory = EquipmentInventoryScript.new()
	assert_true(inventory.is_empty(), "new Inventory is empty")
	assert_equal(inventory.get_count(), 0, "new Inventory has zero items")
	assert_true(inventory.get_items().is_empty(), "new Inventory returns an empty item list")
	assert_true(inventory.get_item("missing") == null, "missing Inventory ID returns null")
	assert_false(inventory.has_item("missing"), "missing Inventory ID is not present")
	assert_true(inventory.add_items([]), "empty Inventory batch is a successful no-op")

	var weapon = _item("inventory-one", "weapon")
	assert_true(inventory.add_item(weapon), "one EquipmentInstance can be added")
	assert_equal(inventory.get_count(), 1, "single add increments Inventory count")
	assert_true(inventory.get_item("inventory-one") == weapon, "Inventory query returns the stored instance")
	assert_true(inventory.has_item("inventory-one"), "Inventory reports the stored ID")


func _test_stable_order_and_duplicate_rejection() -> void:
	var inventory = EquipmentInventoryScript.new()
	var first = _item("order-a", "helmet")
	var second = _item("order-b", "weapon")
	var third = _item("order-c", "ring")
	assert_true(inventory.add_items([first, second, third]), "multi-item batch succeeds")
	assert_equal(_inventory_ids(inventory), ["order-a", "order-b", "order-c"], "acquisition order is stable")

	var transferred = inventory._take_item_for_transfer("order-b")
	assert_true(transferred == second, "transfer removes and returns the selected instance")
	assert_equal(_inventory_ids(inventory), ["order-a", "order-c"], "transfer preserves remaining order")
	assert_true(inventory.add_item(transferred), "transferred item can return to Inventory")
	assert_equal(_inventory_ids(inventory), ["order-a", "order-c", "order-b"], "returned item appends to the tail")

	var before: Array[String] = _inventory_ids(inventory)
	assert_false(inventory.add_item(second), "same object cannot be added twice")
	assert_contains(inventory.get_last_error(), "already contains", "duplicate reports an explicit error")
	assert_equal(_inventory_ids(inventory), before, "duplicate add leaves order unchanged")
	assert_false(
		inventory.add_items([_item("batch-new", "boots"), _item("batch-new", "chest")]),
		"duplicate ID inside one batch is rejected"
	)
	assert_equal(_inventory_ids(inventory), before, "duplicate batch is fully atomic")
	assert_false(inventory.add_item({}), "non-EquipmentInstance is rejected")
	assert_false(inventory.add_item(_item("", "weapon")), "empty instance_id is rejected")
	assert_equal(_inventory_ids(inventory), before, "invalid adds do not mutate Inventory")


func _test_queries_and_container_isolation() -> void:
	var inventory = EquipmentInventoryScript.new()
	var first = _item("copy-a", "weapon")
	var second = _item("copy-b", "boots")
	assert_true(inventory.add_items([first, second]), "copy fixture adds two items")
	var returned_items: Array = inventory.get_items()
	returned_items.clear()
	assert_equal(inventory.get_count(), 2, "clearing get_items result cannot clear Inventory")
	assert_equal(_inventory_ids(inventory), ["copy-a", "copy-b"], "Inventory order survives external Array mutation")
	assert_true(inventory.get_item("copy-a") == first, "ID lookup remains stable after copy mutation")
	assert_true(inventory.get_item("unknown") == null, "unknown ID remains a null query")


func _test_unlimited_capacity() -> void:
	var inventory = EquipmentInventoryScript.new()
	var batch: Array = []
	for index in range(512):
		batch.append(_item("unlimited-%03d" % index, "talisman"))
	assert_true(inventory.add_items(batch), "Inventory accepts a large batch without capacity rules")
	assert_equal(inventory.get_count(), 512, "Inventory has no artificial max capacity")
	assert_false(inventory.has_method("set_max_capacity"), "Inventory exposes no capacity setter")
	assert_false(_has_property(inventory, "max_capacity"), "Inventory stores no max_capacity field")


func _test_loadout_formal_slots_and_guards() -> void:
	var loadout = EquipmentLoadoutScript.new()
	var formal_slots: Array[int] = EquipmentSlotScript.all_values()
	assert_equal(loadout.get_slots(), formal_slots, "Loadout exposes the formal eight slots in stable order")
	assert_equal(loadout.get_items_by_slot().size(), 8, "Loadout stores exactly eight slot entries")
	assert_true(loadout.is_empty(), "new Loadout is empty")
	assert_equal(loadout.get_count(), 0, "new Loadout has zero equipped items")
	for slot in formal_slots:
		assert_true(loadout.get_item(slot) == null, "%s starts empty" % EquipmentSlotScript.to_id(slot))
	assert_true(loadout.get_item(EquipmentSlotScript.INVALID) == null, "invalid slot query returns null")

	var weapon = _item("loadout-weapon", "weapon")
	assert_false(
		loadout._set_item_for_transfer(EquipmentSlotScript.INVALID, weapon),
		"invalid slots reject equipment"
	)
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, weapon),
		"formal slot accepts one EquipmentInstance"
	)
	assert_equal(loadout.get_count(), 1, "one equipped item increments Loadout count")
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == weapon, "slot query returns its item")
	assert_true(loadout.has_instance_id("loadout-weapon"), "Loadout finds equipped instance ID")
	assert_equal(
		loadout.get_slot_for_instance_id("loadout-weapon"),
		EquipmentSlotScript.WEAPON,
		"instance ID resolves to its stable slot"
	)
	assert_false(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, _item("other", "weapon")),
		"one slot cannot hold two items"
	)
	assert_false(
		loadout._set_item_for_transfer(EquipmentSlotScript.RING, _item("loadout-weapon", "ring")),
		"one instance_id cannot occupy two Loadout slots"
	)

	var slot_copy: Dictionary = loadout.get_items_by_slot()
	slot_copy.clear()
	var equipped_copy: Array = loadout.get_equipped_items()
	equipped_copy.clear()
	assert_equal(loadout.get_items_by_slot().size(), 8, "slot Dictionary is an independent container")
	assert_equal(loadout.get_count(), 1, "equipped Array is an independent container")
	var removed = loadout._take_item_for_transfer(EquipmentSlotScript.WEAPON)
	assert_true(removed == weapon, "Loadout transfer returns the equipped instance")
	assert_true(loadout.is_empty(), "taking the only item empties Loadout")
	assert_true(
		loadout._take_item_for_transfer(EquipmentSlotScript.WEAPON) == null,
		"taking an empty slot fails explicitly"
	)


func _item(instance_id: String, template_id: String):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
		[]
	)


func _inventory_ids(inventory) -> Array[String]:
	var ids: Array[String] = []
	for item in inventory.get_items():
		ids.append(String(item.instance_id))
	return ids


func _has_property(value: Object, property_name: String) -> bool:
	for property in value.get_property_list():
		if String((property as Dictionary).get("name", "")) == property_name:
			return true
	return false
