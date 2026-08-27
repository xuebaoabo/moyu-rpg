class_name AutoSalvageSettings
extends RefCounted

var safe_common_enabled: bool = false
var rare_clear_downgrade_enabled: bool = false


func _init(
	initial_safe_common_enabled: bool = false,
	initial_rare_clear_downgrade_enabled: bool = false
) -> void:
	safe_common_enabled = initial_safe_common_enabled
	rare_clear_downgrade_enabled = initial_rare_clear_downgrade_enabled


func to_dictionary() -> Dictionary:
	return {
		"safe_common_enabled": safe_common_enabled,
		"rare_clear_downgrade_enabled": rare_clear_downgrade_enabled,
	}


func is_valid() -> bool:
	return (
		typeof(safe_common_enabled) == TYPE_BOOL
		and typeof(rare_clear_downgrade_enabled) == TYPE_BOOL
	)


func is_safe_common_enabled() -> bool:
	return safe_common_enabled


func is_rare_clear_downgrade_enabled() -> bool:
	return rare_clear_downgrade_enabled


func restore_snapshot(snapshot: Dictionary) -> bool:
	if (
		not _has_exact_fields(
			snapshot,
			["safe_common_enabled", "rare_clear_downgrade_enabled"]
		)
		or typeof(snapshot.get("safe_common_enabled")) != TYPE_BOOL
		or typeof(snapshot.get("rare_clear_downgrade_enabled")) != TYPE_BOOL
	):
		return false
	safe_common_enabled = bool(snapshot["safe_common_enabled"])
	rare_clear_downgrade_enabled = bool(snapshot["rare_clear_downgrade_enabled"])
	return to_dictionary() == snapshot


func _set_safe_common_enabled(enabled: bool) -> bool:
	safe_common_enabled = enabled
	return safe_common_enabled == enabled


func _set_rare_clear_downgrade_enabled(enabled: bool) -> bool:
	rare_clear_downgrade_enabled = enabled
	return rare_clear_downgrade_enabled == enabled


static func _has_exact_fields(value: Dictionary, fields: Array[String]) -> bool:
	if value.size() != fields.size():
		return false
	for field in fields:
		if not value.has(field):
			return false
	return true
