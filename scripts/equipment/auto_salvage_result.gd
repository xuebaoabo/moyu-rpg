class_name AutoSalvageResult
extends RefCounted

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var status: String = STATUS_TECHNICAL_FAILURE
var error: String = ""
var error_source: String = ""
var diagnostic: String = ""
var active: bool = false
var skip_reason: String = ""
var total_essence: int = 0

var _requested_instance_ids: Array[String] = []
var _entries: Array[Dictionary] = []

var requested_instance_ids: Array[String]:
	get:
		return _requested_instance_ids.duplicate()

var entries: Array[Dictionary]:
	get:
		return _duplicate_dictionary_array(_entries)


func _init(data: Dictionary = {}) -> void:
	status = String(data.get("status", STATUS_TECHNICAL_FAILURE))
	error = String(data.get("error", ""))
	error_source = String(data.get("error_source", ""))
	diagnostic = String(data.get("diagnostic", ""))
	active = bool(data.get("active", false))
	skip_reason = String(data.get("skip_reason", ""))
	total_essence = int(data.get("total_essence", 0))
	var requested_value: Variant = data.get("requested_instance_ids", [])
	if typeof(requested_value) == TYPE_ARRAY:
		for instance_id in requested_value as Array:
			_requested_instance_ids.append(String(instance_id))
	var entries_value: Variant = data.get("entries", [])
	if typeof(entries_value) == TYPE_ARRAY:
		for entry_value in entries_value as Array:
			if typeof(entry_value) == TYPE_DICTIONARY:
				_entries.append((entry_value as Dictionary).duplicate(true))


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
		"success": is_success(),
		"gameplay_rejection": is_gameplay_rejection(),
		"technical_failure": is_technical_failure(),
		"active": active,
		"skip_reason": skip_reason,
		"requested_instance_ids": _requested_instance_ids.duplicate(),
		"entries": _duplicate_dictionary_array(_entries),
		"total_essence": total_essence,
	}


static func _duplicate_dictionary_array(values: Array[Dictionary]) -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	for value in values:
		copies.append(value.duplicate(true))
	return copies
