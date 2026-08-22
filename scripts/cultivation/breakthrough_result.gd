class_name BreakthroughResult
extends RefCounted

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var status: String = STATUS_TECHNICAL_FAILURE
var error: String = ""
var cultivation_spent: int = 0
var cultivation_after: int = 0

var _evaluation: Dictionary = {}
var _state_before: Dictionary = {}
var _state_after: Dictionary = {}

var evaluation: Dictionary:
	get:
		return _evaluation.duplicate(true)

var state_before: Dictionary:
	get:
		return _state_before.duplicate(true)

var state_after: Dictionary:
	get:
		return _state_after.duplicate(true)


func _init(
	p_status: String = STATUS_TECHNICAL_FAILURE,
	p_error: String = "",
	p_evaluation: Dictionary = {},
	p_state_before: Dictionary = {},
	p_state_after: Dictionary = {},
	p_cultivation_spent: int = 0,
	p_cultivation_after: int = 0
) -> void:
	status = p_status
	error = p_error
	_evaluation = p_evaluation.duplicate(true)
	_state_before = p_state_before.duplicate(true)
	_state_after = p_state_after.duplicate(true)
	cultivation_spent = p_cultivation_spent
	cultivation_after = p_cultivation_after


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
		"success": is_success(),
		"gameplay_rejection": is_gameplay_rejection(),
		"technical_failure": is_technical_failure(),
		"evaluation": _evaluation.duplicate(true),
		"state_before": _state_before.duplicate(true),
		"state_after": _state_after.duplicate(true),
		"cultivation_spent": cultivation_spent,
		"cultivation_after": cultivation_after,
	}
