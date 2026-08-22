extends RefCounted

var _contribution: Dictionary = {}
var _is_valid: bool = true
var _last_error: String = ""


func _init(
	contribution: Dictionary = {}, is_valid_value: bool = true, error: String = ""
) -> void:
	_contribution = contribution.duplicate(true)
	_is_valid = is_valid_value
	_last_error = error


func is_valid() -> bool:
	return _is_valid


func aggregate(_loadout) -> Dictionary:
	return _contribution.duplicate(true)


func get_last_error() -> String:
	return _last_error
