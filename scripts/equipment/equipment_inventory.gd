class_name EquipmentInventory
extends RefCounted

const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")

var last_error: String = ""

var _items: Array = []
var _items_by_id: Dictionary = {}


func get_count() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


func get_items() -> Array:
	return _items.duplicate()


func get_item(instance_id: String):
	return _items_by_id.get(instance_id)


func has_item(instance_id: String) -> bool:
	return not instance_id.is_empty() and _items_by_id.has(instance_id)


func add_item(item) -> bool:
	return add_items([item])


func add_items(items: Array) -> bool:
	last_error = ""
	var batch_ids: Dictionary = {}
	for index in range(items.size()):
		var item: Variant = items[index]
		if not is_equipment_instance(item):
			return _fail("Inventory item %d is not an EquipmentInstance" % index)
		var instance_id := String(item.instance_id)
		if instance_id.is_empty():
			return _fail("Inventory item %d has an empty instance_id" % index)
		if batch_ids.has(instance_id):
			return _fail("Inventory batch contains duplicate instance_id '%s'" % instance_id)
		if _items_by_id.has(instance_id):
			return _fail("Inventory already contains instance_id '%s'" % instance_id)
		batch_ids[instance_id] = true

	for item in items:
		_items.append(item)
		_items_by_id[String(item.instance_id)] = item
	return true


func get_last_error() -> String:
	return last_error


func restore_snapshot(items: Array) -> bool:
	return _restore_items(items)


func _take_item_for_transfer(instance_id: String):
	last_error = ""
	if instance_id.is_empty():
		return _fail_with_null("Cannot transfer an empty instance_id")
	if not _items_by_id.has(instance_id):
		return _fail_with_null("Inventory does not contain instance_id '%s'" % instance_id)
	var item: Variant = _items_by_id[instance_id]
	var item_index := -1
	for index in range(_items.size()):
		if _items[index] == item:
			item_index = index
			break
	if item_index < 0:
		return _fail_with_null(
			"Inventory index is inconsistent for instance_id '%s'" % instance_id
		)
	_items.remove_at(item_index)
	_items_by_id.erase(instance_id)
	return item


func _restore_items(items: Array) -> bool:
	last_error = ""
	var restored_items: Array = []
	var restored_by_id: Dictionary = {}
	for index in range(items.size()):
		var item: Variant = items[index]
		if not is_equipment_instance(item):
			return _fail("Cannot restore non-EquipmentInstance item %d" % index)
		var instance_id := String(item.instance_id)
		if instance_id.is_empty():
			return _fail("Cannot restore item %d with an empty instance_id" % index)
		if restored_by_id.has(instance_id):
			return _fail("Cannot restore duplicate instance_id '%s'" % instance_id)
		restored_items.append(item)
		restored_by_id[instance_id] = item
	_items = restored_items
	_items_by_id = restored_by_id
	return true


static func is_equipment_instance(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_OBJECT
		and value != null
		and value.get_script() == EquipmentInstanceScript
	)


func _fail(message: String) -> bool:
	last_error = message
	return false


func _fail_with_null(message: String):
	last_error = message
	return null
