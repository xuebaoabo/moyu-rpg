class_name LootInventoryCollector
extends RefCounted

const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")

var last_error: String = ""

var _session_loot_bridge
var _inventory
var _loadout
var _equipment_repository
var _collection_state
var _pending_errors: Array[Dictionary] = []
var _pending_newly_collected: Array[Dictionary] = []


func _init(dependencies: Dictionary = {}) -> void:
	_session_loot_bridge = dependencies.get("session_loot_bridge")
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_equipment_repository = dependencies.get("equipment_repository")
	_collection_state = dependencies.get("collection_state")


func process() -> bool:
	last_error = ""
	if not _object_has_methods(_session_loot_bridge, ["drain_pending_results"]):
		return _append_error(null, -1, "SessionLootBridge is unavailable")
	if not _validate_dependencies():
		return false
	var results_value: Variant = _session_loot_bridge.call("drain_pending_results")
	if typeof(results_value) != TYPE_ARRAY:
		return _append_error(null, -1, "SessionLootBridge returned an invalid result stream")
	return _apply_results(results_value)


func apply_results(results: Array) -> bool:
	last_error = ""
	return _apply_results(results)


func drain_pending_errors() -> Array[Dictionary]:
	var drained: Array[Dictionary] = []
	for error_entry in _pending_errors:
		drained.append(error_entry.duplicate(true))
	_pending_errors.clear()
	return drained


func drain_pending_newly_collected() -> Array[Dictionary]:
	var drained: Array[Dictionary] = []
	for collection in _pending_newly_collected:
		drained.append(collection.duplicate(true))
	_pending_newly_collected.clear()
	return drained


func get_last_error() -> String:
	return last_error


func _apply_results(results: Array) -> bool:
	if not _validate_dependencies():
		return false
	var succeeded := true
	for result_index in range(results.size()):
		if not _apply_result(results[result_index], result_index):
			succeeded = false
	return succeeded


func _apply_result(result, result_index: int) -> bool:
	if not _is_loot_result(result):
		return _append_error(result, result_index, "Result is not a LootResult")
	if not bool(result.call("is_success")):
		var result_error := String(result.error)
		if result_error.is_empty():
			result_error = "LootResult is marked as failed"
		return _append_error(result, result_index, result_error)
	if not _validate_current_ownership(result, result_index):
		return false
	var drops_value: Variant = result.call("get_drops")
	if typeof(drops_value) != TYPE_ARRAY:
		return _append_error(result, result_index, "LootResult drops are not an Array")
	var drops: Array = drops_value
	var batch_ids: Dictionary = {}
	var legendary_rule_ids: Array = []
	for drop_index in range(drops.size()):
		var drop: Variant = drops[drop_index]
		if not EquipmentInventoryScript.is_equipment_instance(drop):
			return _append_error(
				result,
				result_index,
				"Drop %d is not an EquipmentInstance" % drop_index
			)
		var instance_id := String(drop.instance_id)
		if instance_id.is_empty():
			return _append_error(
				result, result_index, "Drop %d has an empty instance_id" % drop_index
			)
		if batch_ids.has(instance_id):
			return _append_error(
				result,
				result_index,
				"LootResult contains duplicate instance_id '%s'" % instance_id
			)
		if bool(_inventory.call("has_item", instance_id)):
			return _append_error(
				result,
				result_index,
				"Inventory already contains instance_id '%s'" % instance_id
			)
		if bool(_loadout.call("has_instance_id", instance_id)):
			return _append_error(
				result,
				result_index,
				"Loadout already contains instance_id '%s'" % instance_id
			)
		if not _validate_drop_template(drop, result, result_index):
			return false
		if int(drop.rarity) == EquipmentRarityScript.LEGENDARY:
			legendary_rule_ids.append(String(drop.legendary_rule_id))
		batch_ids[instance_id] = true

	if drops.is_empty():
		return true
	if not legendary_rule_ids.is_empty():
		if not _object_has_methods(
			_collection_state,
			[
				"to_dictionary",
				"restore_snapshot",
				"can_discover_legendary_rules",
				"discover_legendary_rules",
			],
		):
			return _append_error(
				result, result_index, "CollectionState is unavailable for Legendary ownership"
			)
		if not bool(
			_collection_state.call("can_discover_legendary_rules", legendary_rule_ids)
		):
			return _append_error(
				result, result_index, "LootResult contains an invalid Legendary Rule"
			)
	var inventory_snapshot_value: Variant = _inventory.call("get_items")
	if typeof(inventory_snapshot_value) != TYPE_ARRAY:
		return _append_error(result, result_index, "Inventory snapshot is unavailable")
	var inventory_snapshot: Array = inventory_snapshot_value
	var collection_snapshot: Dictionary = {}
	if not legendary_rule_ids.is_empty():
		var collection_snapshot_value: Variant = _collection_state.call("to_dictionary")
		if typeof(collection_snapshot_value) != TYPE_DICTIONARY:
			return _append_error(result, result_index, "Collection snapshot is unavailable")
		collection_snapshot = (collection_snapshot_value as Dictionary).duplicate(true)
	if not bool(_inventory.call("add_items", drops)):
		var inventory_error := String(_inventory.call("get_last_error"))
		if inventory_error.is_empty():
			inventory_error = "Inventory rejected the LootResult batch"
		return _append_error(result, result_index, inventory_error)
	if (
		not legendary_rule_ids.is_empty()
		and not bool(
			_collection_state.call("discover_legendary_rules", legendary_rule_ids)
		)
	):
		var collection_rollback_succeeded := bool(
			_collection_state.call("restore_snapshot", collection_snapshot)
		)
		var inventory_rollback_succeeded := bool(
			_inventory.call("restore_snapshot", inventory_snapshot)
		)
		var error_message := "CollectionState rejected Legendary Rule discovery"
		if not collection_rollback_succeeded or not inventory_rollback_succeeded:
			error_message += "; acquisition rollback failed"
		return _append_error(result, result_index, error_message)
	var instance_ids: Array[String] = []
	for drop in drops:
		instance_ids.append(String(drop.instance_id))
	_pending_newly_collected.append(
		{
			"source_session_event_sequence": int(result.source_session_event_sequence),
			"battle_serial": int(result.battle_serial),
			"stage_number": int(result.stage_number),
			"instance_ids": instance_ids,
		}
	)
	return true


func _validate_dependencies() -> bool:
	if not _object_has_methods(
		_inventory,
		["get_items", "has_item", "add_items", "restore_snapshot", "get_last_error"],
	):
		return _append_error(null, -1, "EquipmentInventory is unavailable")
	if not _object_has_methods(
		_loadout, ["get_items_by_slot", "has_instance_id"]
	):
		return _append_error(null, -1, "EquipmentLoadout is unavailable")
	if not _object_has_methods(
		_equipment_repository,
		["is_valid", "get_template", "get_minimum_item_level"]
	):
		return _append_error(null, -1, "EquipmentRepository is unavailable")
	if not bool(_equipment_repository.call("is_valid")):
		return _append_error(null, -1, "EquipmentRepository is invalid")
	return true


func _validate_current_ownership(result, result_index: int) -> bool:
	var owned_ids: Dictionary = {}
	var inventory_value: Variant = _inventory.call("get_items")
	if typeof(inventory_value) != TYPE_ARRAY:
		return _append_error(
			result, result_index, "EquipmentInventory returned an invalid item collection"
		)
	for item in inventory_value:
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _append_error(
				result, result_index, "EquipmentInventory contains a non-EquipmentInstance"
			)
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or owned_ids.has(instance_id):
			return _append_error(
				result, result_index, "EquipmentInventory ownership is invalid"
			)
		owned_ids[instance_id] = true

	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(loadout_value) != TYPE_DICTIONARY:
		return _append_error(
			result, result_index, "EquipmentLoadout returned an invalid slot collection"
		)
	var items_by_slot: Dictionary = loadout_value
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			return _append_error(
				result, result_index, "EquipmentLoadout is missing a formal slot"
			)
		var item: Variant = items_by_slot[slot]
		if item == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _append_error(
				result, result_index, "EquipmentLoadout contains a non-EquipmentInstance"
			)
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or owned_ids.has(instance_id):
			return _append_error(
				result,
				result_index,
				"Duplicate equipment ownership for instance_id '%s'" % instance_id
			)
		owned_ids[instance_id] = true
	return true


func _validate_drop_template(drop, result, result_index: int) -> bool:
	var instance_id := String(drop.instance_id)
	var template_id := String(drop.template_id)
	if template_id.is_empty():
		return _append_error(
			result,
			result_index,
			"Equipment instance '%s' has an empty template_id" % instance_id
		)
	if int(drop.item_level) < int(_equipment_repository.call("get_minimum_item_level")):
		return _append_error(
			result,
			result_index,
			"Equipment instance '%s' has an invalid ItemLevel" % instance_id
		)
	if not EquipmentRarityScript.is_valid(int(drop.rarity)):
		return _append_error(
			result,
			result_index,
			"Equipment instance '%s' has an invalid rarity" % instance_id
		)
	var template = _equipment_repository.call("get_template", template_id)
	if template == null:
		return _append_error(
			result, result_index, "Unknown equipment template_id '%s'" % template_id
		)
	if String(template.id) != template_id or not EquipmentSlotScript.is_valid(int(template.slot)):
		return _append_error(
			result, result_index, "Equipment Template '%s' is invalid" % template_id
		)
	return true


func _append_error(result, result_index: int, message: String) -> bool:
	last_error = message
	var source_sequence := 0
	var battle_serial := 0
	var stage_number := 0
	if _is_loot_result(result):
		source_sequence = int(result.source_session_event_sequence)
		battle_serial = int(result.battle_serial)
		stage_number = int(result.stage_number)
	_pending_errors.append(
		{
			"result_index": result_index,
			"source_session_event_sequence": source_sequence,
			"battle_serial": battle_serial,
			"stage_number": stage_number,
			"error": message,
		}
	)
	return false


static func _is_loot_result(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_OBJECT
		and value != null
		and value.get_script() == LootResultScript
	)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
