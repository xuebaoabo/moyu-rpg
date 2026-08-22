class_name AutoSalvageSettings
extends RefCounted

var safe_common_enabled: bool = false


func _init(initial_safe_common_enabled: bool = false) -> void:
	safe_common_enabled = initial_safe_common_enabled


func to_dictionary() -> Dictionary:
	return {"safe_common_enabled": safe_common_enabled}
