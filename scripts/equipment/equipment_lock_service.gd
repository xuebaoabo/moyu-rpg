class_name EquipmentLockService
extends RefCounted

const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"
const ERROR_INVALID_REQUEST := "invalid_request"
const ERROR_ITEM_NOT_OWNED := "item_not_owned"
const ERROR_OWNERSHIP_INCONSISTENT := "ownership_inconsistent"
const ERROR_COMMIT_FAILED := "commit_failed"
const ERROR_ROLLBACK_FAILED := "rollback_failed"

var _inventory
var _loadout


func _init(dependencies: Dictionary = {}) -> void:
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")


func uses_runtime_dependencies(inventory, loadout) -> bool:
	return _inventory == inventory and _loadout == loadout


func set_locked(instance_id_value: Variant, locked_value: Variant) -> Dictionary:
	if (
		typeof(instance_id_value) not in [TYPE_STRING, TYPE_STRING_NAME]
		or String(instance_id_value).is_empty()
		or typeof(locked_value) != TYPE_BOOL
	):
		return _result(STATUS_GAMEPLAY_REJECTION, ERROR_INVALID_REQUEST)
	if not _dependencies_valid():
		return _result(STATUS_TECHNICAL_FAILURE, ERROR_OWNERSHIP_INCONSISTENT)

	var instance_id := String(instance_id_value)
	var ownership := _resolve_ownership(instance_id)
	if not String(ownership.get("error", "")).is_empty():
		return _result(
			String(ownership.get("status", STATUS_TECHNICAL_FAILURE)),
			String(ownership["error"]),
			instance_id,
		)
	var item = ownership["item"]
	var owner := String(ownership["owner"])
	var locked_before := bool(item.locked)
	var requested_locked := bool(locked_value)
	if locked_before == requested_locked:
		return _result(
			STATUS_SUCCESS, "", instance_id, owner, false, locked_before, locked_before
		)

	item.locked = requested_locked
	var final_ownership := _resolve_ownership(instance_id)
	if (
		String(final_ownership.get("error", "")).is_empty()
		and final_ownership.get("item") == item
		and String(final_ownership.get("owner", "")) == owner
		and bool(item.locked) == requested_locked
	):
		return _result(
			STATUS_SUCCESS, "", instance_id, owner, true, locked_before, requested_locked
		)

	item.locked = locked_before
	var rollback := _resolve_ownership(instance_id)
	var restored: bool = (
		String(rollback.get("error", "")).is_empty()
		and rollback.get("item") == item
		and String(rollback.get("owner", "")) == owner
		and bool(item.locked) == locked_before
	)
	return _result(
		STATUS_TECHNICAL_FAILURE,
		ERROR_COMMIT_FAILED if restored else ERROR_ROLLBACK_FAILED,
		instance_id,
		owner,
		false,
		locked_before,
		bool(item.locked),
	)


func _resolve_ownership(target_id: String) -> Dictionary:
	var inventory_value: Variant = _inventory.call("get_items")
	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(inventory_value) != TYPE_ARRAY or typeof(loadout_value) != TYPE_DICTIONARY:
		return _ownership_failure()
	var matched_item = null
	var owner := ""
	var owned_ids: Dictionary = {}
	for item in inventory_value as Array:
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _ownership_failure()
		var instance_id := String(item.instance_id)
		if (
			instance_id.is_empty()
			or owned_ids.has(instance_id)
			or _inventory.call("get_item", instance_id) != item
		):
			return _ownership_failure()
		owned_ids[instance_id] = true
		if instance_id == target_id:
			matched_item = item
			owner = "inventory"
	var loadout_items: Dictionary = loadout_value
	for slot_value in loadout_items:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _ownership_failure()
	for slot in EquipmentSlotScript.all_values():
		if not loadout_items.has(slot):
			return _ownership_failure()
		var item: Variant = loadout_items[slot]
		if _loadout.call("get_item", slot) != item:
			return _ownership_failure()
		if item == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _ownership_failure()
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or owned_ids.has(instance_id):
			return _ownership_failure()
		owned_ids[instance_id] = true
		if instance_id == target_id:
			matched_item = item
			owner = EquipmentSlotScript.to_id(slot)
	if matched_item == null:
		return {"status": STATUS_GAMEPLAY_REJECTION, "error": ERROR_ITEM_NOT_OWNED}
	if typeof(matched_item.get("locked")) != TYPE_BOOL:
		return _ownership_failure()
	return {"error": "", "item": matched_item, "owner": owner}


func _dependencies_valid() -> bool:
	return (
		_object_has_methods(_inventory, ["get_items", "get_item"])
		and _object_has_methods(_loadout, ["get_items_by_slot", "get_item"])
	)


static func _ownership_failure() -> Dictionary:
	return {"status": STATUS_TECHNICAL_FAILURE, "error": ERROR_OWNERSHIP_INCONSISTENT}


static func _result(
	status: String,
	error: String,
	instance_id: String = "",
	owner: String = "",
	changed: bool = false,
	locked_before: bool = false,
	locked_after: bool = false
) -> Dictionary:
	return {
		"status": status,
		"success": status == STATUS_SUCCESS,
		"gameplay_rejection": status == STATUS_GAMEPLAY_REJECTION,
		"technical_failure": status == STATUS_TECHNICAL_FAILURE,
		"error": error,
		"instance_id": instance_id,
		"owner": owner,
		"changed": changed,
		"locked_before": locked_before,
		"locked_after": locked_after,
	}


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(String(method_name)):
			return false
	return true
