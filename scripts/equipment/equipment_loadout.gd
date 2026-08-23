class_name EquipmentLoadout
extends RefCounted

const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

var last_error: String = ""

var _items_by_slot: Dictionary = {}


func _init() -> void:
	for slot in EquipmentSlotScript.all_values():
		_items_by_slot[slot] = null


func get_slots() -> Array[int]:
	return EquipmentSlotScript.all_values()


func get_count() -> int:
	var count := 0
	for slot in EquipmentSlotScript.all_values():
		if _items_by_slot[slot] != null:
			count += 1
	return count


func is_empty() -> bool:
	return get_count() == 0


func get_item(slot: int):
	if not EquipmentSlotScript.is_valid(slot):
		return null
	return _items_by_slot[slot]


func get_items_by_slot() -> Dictionary:
	return _items_by_slot.duplicate()


func get_equipped_items() -> Array:
	var equipped: Array = []
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = _items_by_slot[slot]
		if item != null:
			equipped.append(item)
	return equipped


func has_instance_id(instance_id: String) -> bool:
	return get_slot_for_instance_id(instance_id) != EquipmentSlotScript.INVALID


func get_slot_for_instance_id(instance_id: String) -> int:
	if instance_id.is_empty():
		return EquipmentSlotScript.INVALID
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = _items_by_slot[slot]
		if item != null and String(item.instance_id) == instance_id:
			return slot
	return EquipmentSlotScript.INVALID


func get_last_error() -> String:
	return last_error


func restore_snapshot(items_by_slot: Dictionary) -> bool:
	return _restore_items_by_slot(items_by_slot)


func _set_item_for_transfer(slot: int, item) -> bool:
	last_error = ""
	if not EquipmentSlotScript.is_valid(slot):
		return _fail("Cannot equip to invalid slot %d" % slot)
	if not EquipmentInventoryScript.is_equipment_instance(item):
		return _fail("Loadout item is not an EquipmentInstance")
	var instance_id := String(item.instance_id)
	if instance_id.is_empty():
		return _fail("Loadout item has an empty instance_id")
	if _items_by_slot[slot] != null:
		return _fail("Loadout slot '%s' is already occupied" % EquipmentSlotScript.to_id(slot))
	if has_instance_id(instance_id):
		return _fail("Loadout already contains instance_id '%s'" % instance_id)
	_items_by_slot[slot] = item
	return true


func _take_item_for_transfer(slot: int):
	last_error = ""
	if not EquipmentSlotScript.is_valid(slot):
		return _fail_with_null("Cannot unequip invalid slot %d" % slot)
	var item: Variant = _items_by_slot[slot]
	if item == null:
		return _fail_with_null(
			"Loadout slot '%s' is empty" % EquipmentSlotScript.to_id(slot)
		)
	_items_by_slot[slot] = null
	return item


func _restore_items_by_slot(items_by_slot: Dictionary) -> bool:
	last_error = ""
	for slot_value in items_by_slot:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _fail("Cannot restore an unknown Loadout slot")

	var restored: Dictionary = {}
	var instance_ids: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			return _fail(
				"Cannot restore missing Loadout slot '%s'" % EquipmentSlotScript.to_id(slot)
			)
		var item: Variant = items_by_slot[slot]
		if item != null:
			if not EquipmentInventoryScript.is_equipment_instance(item):
				return _fail(
					"Cannot restore non-EquipmentInstance in slot '%s'"
					% EquipmentSlotScript.to_id(slot)
				)
			var instance_id := String(item.instance_id)
			if instance_id.is_empty():
				return _fail("Cannot restore an empty Loadout instance_id")
			if instance_ids.has(instance_id):
				return _fail("Cannot restore duplicate instance_id '%s'" % instance_id)
			instance_ids[instance_id] = true
		restored[slot] = item
	_items_by_slot = restored
	return true


func _fail(message: String) -> bool:
	last_error = message
	return false


func _fail_with_null(message: String):
	last_error = message
	return null
