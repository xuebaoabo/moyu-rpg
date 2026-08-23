class_name AutoSalvageSettings
extends RefCounted

var safe_common_enabled: bool = false


func _init(initial_safe_common_enabled: bool = false) -> void:
	safe_common_enabled = initial_safe_common_enabled


func to_dictionary() -> Dictionary:
	return {"safe_common_enabled": safe_common_enabled}


func is_valid() -> bool:
	return typeof(safe_common_enabled) == TYPE_BOOL


func is_safe_common_enabled() -> bool:
	return safe_common_enabled


func restore_snapshot(snapshot: Dictionary) -> bool:
	if typeof(snapshot.get("safe_common_enabled")) != TYPE_BOOL:
		return false
	return _set_safe_common_enabled(bool(snapshot["safe_common_enabled"]))


func _set_safe_common_enabled(enabled: bool) -> bool:
	safe_common_enabled = enabled
	return safe_common_enabled == enabled
