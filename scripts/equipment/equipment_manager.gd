class_name EquipmentManager
extends RefCounted

const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

var last_error: String = ""

var _inventory
var _loadout
var _equipment_repository


func _init(dependencies: Dictionary = {}) -> void:
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_equipment_repository = dependencies.get("equipment_repository")


func equip(instance_id: String) -> bool:
	last_error = ""
	if not _validate_dependencies() or not _validate_current_ownership():
		return false
	if instance_id.is_empty():
		return _fail("Cannot equip an empty instance_id")
	var item = _inventory.call("get_item", instance_id)
	if item == null:
		return _fail("Inventory does not contain instance_id '%s'" % instance_id)
	var template = _resolve_valid_template(item)
	if template == null:
		return false
	var target_slot := int(template.slot)
	var old_item = _loadout.call("get_item", target_slot)
	var inventory_before: Array = _inventory.call("get_items")
	var loadout_before: Dictionary = _loadout.call("get_items_by_slot")

	var moved_item = _inventory.call("_take_item_for_transfer", instance_id)
	if moved_item == null:
		return _rollback(
			inventory_before,
			loadout_before,
			_error_or_default(_inventory, "Inventory failed to transfer the new equipment")
		)
	if old_item != null:
		var removed_old = _loadout.call("_take_item_for_transfer", target_slot)
		if removed_old == null:
			return _rollback(
				inventory_before,
				loadout_before,
				_error_or_default(_loadout, "Loadout failed to transfer the old equipment")
			)
		if not bool(_inventory.call("add_item", removed_old)):
			return _rollback(
				inventory_before,
				loadout_before,
				_error_or_default(_inventory, "Inventory rejected the replaced equipment")
			)
	if not bool(_loadout.call("_set_item_for_transfer", target_slot, moved_item)):
		return _rollback(
			inventory_before,
			loadout_before,
			_error_or_default(_loadout, "Loadout rejected the new equipment")
		)
	return true


func unequip(slot: int) -> bool:
	last_error = ""
	if not _validate_dependencies():
		return false
	if not EquipmentSlotScript.is_valid(slot):
		return _fail("Cannot unequip invalid slot %d" % slot)
	if not _validate_current_ownership():
		return false
	var item = _loadout.call("get_item", slot)
	if item == null:
		return _fail("Loadout slot '%s' is empty" % EquipmentSlotScript.to_id(slot))
	var inventory_before: Array = _inventory.call("get_items")
	var loadout_before: Dictionary = _loadout.call("get_items_by_slot")

	var moved_item = _loadout.call("_take_item_for_transfer", slot)
	if moved_item == null:
		return _rollback(
			inventory_before,
			loadout_before,
			_error_or_default(_loadout, "Loadout failed to transfer the equipment")
		)
	if not bool(_inventory.call("add_item", moved_item)):
		return _rollback(
			inventory_before,
			loadout_before,
			_error_or_default(_inventory, "Inventory rejected the unequipped item")
		)
	return true


func get_last_error() -> String:
	return last_error


func _validate_dependencies() -> bool:
	if not _object_has_methods(
		_inventory,
		[
			"get_items",
			"get_item",
			"add_item",
			"_take_item_for_transfer",
			"_restore_items",
			"get_last_error",
		]
	):
		return _fail("EquipmentInventory is unavailable")
	if not _object_has_methods(
		_loadout,
		[
			"get_items_by_slot",
			"get_item",
			"_set_item_for_transfer",
			"_take_item_for_transfer",
			"_restore_items_by_slot",
			"get_last_error",
		]
	):
		return _fail("EquipmentLoadout is unavailable")
	if not _object_has_methods(
		_equipment_repository,
		["is_valid", "get_template", "get_minimum_item_level"]
	):
		return _fail("EquipmentRepository is unavailable")
	if not bool(_equipment_repository.call("is_valid")):
		return _fail("EquipmentRepository is invalid")
	return true


func _validate_current_ownership() -> bool:
	var inventory_value: Variant = _inventory.call("get_items")
	if typeof(inventory_value) != TYPE_ARRAY:
		return _fail("EquipmentInventory returned an invalid item collection")
	var owned_ids: Dictionary = {}
	for item in inventory_value:
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _fail("EquipmentInventory contains a non-EquipmentInstance")
		var instance_id := String(item.instance_id)
		if instance_id.is_empty():
			return _fail("EquipmentInventory contains an empty instance_id")
		if owned_ids.has(instance_id):
			return _fail("EquipmentInventory contains duplicate instance_id '%s'" % instance_id)
		owned_ids[instance_id] = "inventory"

	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(loadout_value) != TYPE_DICTIONARY:
		return _fail("EquipmentLoadout returned an invalid slot collection")
	var items_by_slot: Dictionary = loadout_value
	for slot_value in items_by_slot:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _fail("EquipmentLoadout contains an unknown slot")
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			return _fail(
				"EquipmentLoadout is missing slot '%s'" % EquipmentSlotScript.to_id(slot)
			)
		var item: Variant = items_by_slot[slot]
		if item == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _fail(
				"EquipmentLoadout slot '%s' contains a non-EquipmentInstance"
				% EquipmentSlotScript.to_id(slot)
			)
		var instance_id := String(item.instance_id)
		if instance_id.is_empty():
			return _fail("EquipmentLoadout contains an empty instance_id")
		if owned_ids.has(instance_id):
			return _fail("Duplicate equipment ownership for instance_id '%s'" % instance_id)
		var template = _resolve_valid_template(item)
		if template == null:
			return false
		if int(template.slot) != slot:
			return _fail(
				"Equipment instance '%s' is in slot '%s' but its Template requires '%s'"
				% [
					instance_id,
					EquipmentSlotScript.to_id(slot),
					EquipmentSlotScript.to_id(int(template.slot)),
				]
			)
		owned_ids[instance_id] = EquipmentSlotScript.to_id(slot)
	return true


func _resolve_valid_template(item):
	if not EquipmentInventoryScript.is_equipment_instance(item):
		_fail("Equipment value is not an EquipmentInstance")
		return null
	var instance_id := String(item.instance_id)
	var template_id := String(item.template_id)
	if instance_id.is_empty():
		_fail("EquipmentInstance has an empty instance_id")
		return null
	if template_id.is_empty():
		_fail("Equipment instance '%s' has an empty template_id" % instance_id)
		return null
	if int(item.item_level) < int(_equipment_repository.call("get_minimum_item_level")):
		_fail("Equipment instance '%s' has an invalid ItemLevel" % instance_id)
		return null
	if not EquipmentRarityScript.is_valid(int(item.rarity)):
		_fail("Equipment instance '%s' has an invalid rarity" % instance_id)
		return null
	var template = _equipment_repository.call("get_template", template_id)
	if template == null:
		_fail("Unknown equipment template_id '%s'" % template_id)
		return null
	if String(template.id) != template_id:
		_fail("Equipment Template '%s' has an inconsistent id" % template_id)
		return null
	if not EquipmentSlotScript.is_valid(int(template.slot)):
		_fail("Equipment Template '%s' has an invalid slot" % template_id)
		return null
	return template


func _rollback(
	inventory_before: Array, loadout_before: Dictionary, mutation_error: String
) -> bool:
	var inventory_restored := bool(_inventory.call("_restore_items", inventory_before))
	var loadout_restored := bool(_loadout.call("_restore_items_by_slot", loadout_before))
	last_error = mutation_error
	if not inventory_restored or not loadout_restored:
		last_error += " (rollback failed)"
	return false


func _error_or_default(source, fallback: String) -> String:
	var message := String(source.call("get_last_error"))
	return fallback if message.is_empty() else message


func _fail(message: String) -> bool:
	last_error = message
	return false


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
