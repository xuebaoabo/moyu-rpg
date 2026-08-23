extends RefCounted

var _contribution: Dictionary = {}
var _is_valid: bool = true
var _last_error: String = ""
var _slot_enhancement_state


func _init(
	contribution: Dictionary = {},
	is_valid_value: bool = true,
	error: String = "",
	slot_enhancement_state = null
) -> void:
	_contribution = contribution.duplicate(true)
	_is_valid = is_valid_value
	_last_error = error
	_slot_enhancement_state = slot_enhancement_state


func is_valid() -> bool:
	return _is_valid


func aggregate(_loadout) -> Dictionary:
	return _contribution.duplicate(true)


func get_last_error() -> String:
	return _last_error


func uses_slot_enhancement_state(slot_enhancement_state) -> bool:
	return (
		_slot_enhancement_state != null
		and _slot_enhancement_state == slot_enhancement_state
	)
