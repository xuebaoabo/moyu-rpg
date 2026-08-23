class_name EquipmentSalvageResult
extends RefCounted

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var status: String = STATUS_TECHNICAL_FAILURE
var error: String = ""
var error_source: String = ""
var diagnostic: String = ""
var failed_instance_id: String = ""
var total_essence: int = 0

var _requested_instance_ids: Array[String] = []
var _salvaged_items: Array[Dictionary] = []
var _inventory_before: Array[String] = []
var _inventory_after: Array[String] = []
var _wallet_before: Dictionary = {}
var _wallet_after: Dictionary = {}

var requested_instance_ids: Array[String]:
	get:
		return _requested_instance_ids.duplicate()

var salvaged_items: Array[Dictionary]:
	get:
		return _duplicate_dictionary_array(_salvaged_items)

var inventory_before: Array[String]:
	get:
		return _inventory_before.duplicate()

var inventory_after: Array[String]:
	get:
		return _inventory_after.duplicate()

var wallet_before: Dictionary:
	get:
		return _wallet_before.duplicate(true)

var wallet_after: Dictionary:
	get:
		return _wallet_after.duplicate(true)


func _init(
	p_status: String = STATUS_TECHNICAL_FAILURE,
	p_error: String = "",
	p_error_source: String = "",
	p_diagnostic: String = "",
	p_failed_instance_id: String = "",
	p_requested_instance_ids: Array[String] = [],
	p_salvaged_items: Array[Dictionary] = [],
	p_total_essence: int = 0,
	p_inventory_before: Array[String] = [],
	p_inventory_after: Array[String] = [],
	p_wallet_before: Dictionary = {},
	p_wallet_after: Dictionary = {}
) -> void:
	status = p_status
	error = p_error
	error_source = p_error_source
	diagnostic = p_diagnostic
	failed_instance_id = p_failed_instance_id
	_requested_instance_ids = p_requested_instance_ids.duplicate()
	_salvaged_items = _duplicate_dictionary_array(p_salvaged_items)
	total_essence = p_total_essence
	_inventory_before = p_inventory_before.duplicate()
	_inventory_after = p_inventory_after.duplicate()
	_wallet_before = p_wallet_before.duplicate(true)
	_wallet_after = p_wallet_after.duplicate(true)


func is_success() -> bool:
	return status == STATUS_SUCCESS


func is_gameplay_rejection() -> bool:
	return status == STATUS_GAMEPLAY_REJECTION


func is_technical_failure() -> bool:
	return status == STATUS_TECHNICAL_FAILURE


func to_dictionary() -> Dictionary:
	return {
		"status": status,
		"error": error,
		"error_source": error_source,
		"diagnostic": diagnostic,
		"failed_instance_id": failed_instance_id,
		"success": is_success(),
		"gameplay_rejection": is_gameplay_rejection(),
		"technical_failure": is_technical_failure(),
		"requested_instance_ids": _requested_instance_ids.duplicate(),
		"salvaged_items": _duplicate_dictionary_array(_salvaged_items),
		"total_essence": total_essence,
		"inventory_before": _inventory_before.duplicate(),
		"inventory_after": _inventory_after.duplicate(),
		"wallet_before": _wallet_before.duplicate(true),
		"wallet_after": _wallet_after.duplicate(true),
	}


static func _duplicate_dictionary_array(values: Array[Dictionary]) -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	for value in values:
		copies.append(value.duplicate(true))
	return copies
