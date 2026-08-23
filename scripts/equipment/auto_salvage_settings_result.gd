class_name AutoSalvageSettingsResult
extends RefCounted

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var status: String = STATUS_TECHNICAL_FAILURE
var error: String = ""
var error_source: String = ""
var diagnostic: String = ""
var requested_enabled: bool = false
var enabled_before: bool = false
var enabled_after: bool = false
var feature_unlocked: bool = false


func _init(data: Dictionary = {}) -> void:
	status = String(data.get("status", STATUS_TECHNICAL_FAILURE))
	error = String(data.get("error", ""))
	error_source = String(data.get("error_source", ""))
	diagnostic = String(data.get("diagnostic", ""))
	requested_enabled = bool(data.get("requested_enabled", false))
	enabled_before = bool(data.get("enabled_before", false))
	enabled_after = bool(data.get("enabled_after", false))
	feature_unlocked = bool(data.get("feature_unlocked", false))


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
		"requested_enabled": requested_enabled,
		"enabled_before": enabled_before,
		"enabled_after": enabled_after,
		"feature_unlocked": feature_unlocked,
	}
