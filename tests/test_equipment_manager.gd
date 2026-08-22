extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FailingEquipmentInventoryScript = preload(
	"res://tests/support/failing_equipment_inventory.gd"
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

	_test_equip_to_empty_slot_and_failures()
	_test_swap_order_and_repeated_ownership()
	_test_swap_rollback_after_mutation_failure()
	_test_unequip_order_and_empty_failure()
	_test_duplicate_ownership_rejected()
	_test_existing_slot_mismatch_rejected()


func _test_equip_to_empty_slot_and_failures() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var weapon = _item("equip-weapon", "weapon")
	assert_true(inventory.add_item(weapon), "equip fixture adds weapon to Inventory")
	assert_true(manager.equip("equip-weapon"), "Manager equips an Inventory item")
	assert_false(inventory.has_item("equip-weapon"), "equipped item leaves Inventory")
	assert_equal(inventory.get_count(), 0, "empty-slot equip removes exactly one Inventory item")
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == weapon,
		"Template slot determines the formal Loadout target"
	)
	assert_equal(loadout.get_count(), 1, "Loadout owns exactly the equipped item")

	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	assert_false(manager.equip("missing"), "unknown Inventory instance_id is rejected")
	assert_contains(manager.get_last_error(), "does not contain", "missing ID has an explicit error")
	assert_equal(inventory.get_items(), inventory_before, "missing equip leaves Inventory unchanged")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "missing equip leaves Loadout unchanged")

	var invalid_template = _item("invalid-template", "unknown-template")
	assert_true(inventory.add_item(invalid_template), "Inventory can hold an unresolved pending item")
	var invalid_before: Array[String] = _inventory_ids(inventory)
	assert_false(manager.equip("invalid-template"), "unknown template_id is rejected")
	assert_contains(manager.get_last_error(), "Unknown equipment template_id", "template failure is explicit")
	assert_equal(_inventory_ids(inventory), invalid_before, "invalid template equip is atomic")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "invalid template cannot change Loadout")


func _test_swap_order_and_repeated_ownership() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var old_weapon = _item("swap-old", "weapon")
	var marker = _item("swap-marker", "helmet")
	var new_weapon = _item("swap-new", "weapon")
	var third_weapon = _item("swap-third", "weapon")
	assert_true(inventory.add_item(old_weapon), "swap fixture adds old weapon")
	assert_true(manager.equip("swap-old"), "swap fixture equips old weapon")
	assert_true(inventory.add_items([marker, new_weapon]), "swap fixture adds stable Inventory order")

	assert_true(manager.equip("swap-new"), "same-slot equip swaps equipment")
	assert_equal(_inventory_ids(inventory), ["swap-marker", "swap-old"], "old equipment appends to Inventory tail")
	assert_false(inventory.has_item("swap-new"), "new swap item leaves Inventory")
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == new_weapon,
		"Loadout contains only the new same-slot equipment"
	)
	assert_equal(loadout.get_count(), 1, "swap keeps one item in the target slot")

	assert_true(inventory.add_item(third_weapon), "third swap candidate appends after returned old item")
	assert_true(manager.equip("swap-third"), "consecutive same-slot swap succeeds")
	assert_equal(
		_inventory_ids(inventory),
		["swap-marker", "swap-old", "swap-new"],
		"consecutive swap preserves order and appends the replaced item"
	)
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == third_weapon,
		"third weapon is the sole equipped owner"
	)
	var all_ids := _all_owned_ids(inventory, loadout)
	assert_equal(all_ids.size(), 4, "consecutive swaps preserve total equipment count")
	assert_equal(_unique_count(all_ids), 4, "consecutive swaps never duplicate an instance_id")


func _test_swap_rollback_after_mutation_failure() -> void:
	var inventory = FailingEquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var old_weapon = _item("rollback-old", "weapon")
	var marker = _item("rollback-marker", "boots")
	var new_weapon = _item("rollback-new", "weapon")
	assert_true(inventory.add_item(old_weapon), "rollback fixture adds old weapon")
	assert_true(manager.equip("rollback-old"), "rollback fixture equips old weapon")
	assert_true(inventory.add_items([marker, new_weapon]), "rollback fixture adds replacement order")
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	inventory.fail_next_add = true

	assert_false(manager.equip("rollback-new"), "injected post-removal failure rejects swap")
	assert_contains(manager.get_last_error(), "Injected", "mutation failure remains observable")
	assert_equal(inventory.get_items(), inventory_before, "rollback restores exact Inventory objects and order")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "rollback restores exact Loadout slots")
	assert_true(inventory.has_item("rollback-new"), "rollback restores the new candidate to Inventory")
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == old_weapon,
		"rollback restores the replaced old equipment"
	)


func _test_unequip_order_and_empty_failure() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var weapon = _item("unequip-weapon", "weapon")
	var first = _item("unequip-a", "ring")
	var second = _item("unequip-b", "talisman")
	assert_true(inventory.add_item(weapon), "unequip fixture adds weapon")
	assert_true(manager.equip("unequip-weapon"), "unequip fixture equips weapon")
	assert_true(inventory.add_items([first, second]), "unequip fixture adds stable tail items")
	assert_true(manager.unequip(EquipmentSlotScript.WEAPON), "Manager unequips an occupied formal slot")
	assert_equal(
		_inventory_ids(inventory),
		["unequip-a", "unequip-b", "unequip-weapon"],
		"unequipped item appends to Inventory tail"
	)
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == null, "unequip clears its Loadout slot")
	assert_equal(loadout.get_count(), 0, "unequip removes the sole Loadout owner")

	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	assert_false(manager.unequip(EquipmentSlotScript.WEAPON), "empty slot unequip fails")
	assert_contains(manager.get_last_error(), "empty", "empty slot failure is explicit")
	assert_equal(inventory.get_items(), inventory_before, "empty unequip leaves Inventory unchanged")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "empty unequip leaves Loadout unchanged")
	assert_false(manager.unequip(EquipmentSlotScript.INVALID), "invalid slot unequip fails")
	assert_equal(inventory.get_items(), inventory_before, "invalid unequip leaves Inventory unchanged")


func _test_duplicate_ownership_rejected() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var duplicated = _item("duplicate-owner", "ring")
	assert_true(inventory.add_item(duplicated), "duplicate fixture adds Inventory owner")
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.RING, duplicated),
		"test fixture injects a cross-container duplicate"
	)
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	assert_false(manager.equip("duplicate-owner"), "Manager rejects duplicate cross-container ownership")
	assert_contains(manager.get_last_error(), "Duplicate equipment ownership", "duplicate owner is explicit")
	assert_equal(inventory.get_items(), inventory_before, "duplicate owner rejection preserves Inventory")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "duplicate owner rejection preserves Loadout")


func _test_existing_slot_mismatch_rejected() -> void:
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = _new_manager(inventory, loadout)
	var weapon = _item("mismatch-weapon", "weapon")
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.HELMET, weapon),
		"test fixture injects an item into the wrong slot"
	)
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	assert_false(manager.unequip(EquipmentSlotScript.HELMET), "Manager rejects Template slot mismatch")
	assert_contains(manager.get_last_error(), "Template requires", "slot mismatch reports both ownership slots")
	assert_true(inventory.is_empty(), "slot mismatch cannot move equipment into Inventory")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "slot mismatch leaves Loadout unchanged")


func _new_manager(inventory, loadout):
	return EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
		}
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


func _all_owned_ids(inventory, loadout) -> Array[String]:
	var ids := _inventory_ids(inventory)
	for item in loadout.get_equipped_items():
		ids.append(String(item.instance_id))
	return ids


func _unique_count(ids: Array[String]) -> int:
	var unique: Dictionary = {}
	for instance_id in ids:
		unique[instance_id] = true
	return unique.size()
