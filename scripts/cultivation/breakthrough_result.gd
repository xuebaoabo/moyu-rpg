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
var _wallet_before: Dictionary = {}
var _wallet_after: Dictionary = {}
var _materials_spent: Dictionary = {}

var evaluation: Dictionary:
	get:
		return _evaluation.duplicate(true)

var state_before: Dictionary:
	get:
		return _state_before.duplicate(true)

var state_after: Dictionary:
	get:
		return _state_after.duplicate(true)

var wallet_before: Dictionary:
	get:
		return _wallet_before.duplicate(true)

var wallet_after: Dictionary:
	get:
		return _wallet_after.duplicate(true)

var materials_spent: Dictionary:
	get:
		return _materials_spent.duplicate(true)


func _init(
	p_status: String = STATUS_TECHNICAL_FAILURE,
	p_error: String = "",
	p_evaluation: Dictionary = {},
	p_state_before: Dictionary = {},
	p_state_after: Dictionary = {},
	p_cultivation_spent: int = 0,
	p_cultivation_after: int = 0,
	p_wallet_before: Dictionary = {},
	p_wallet_after: Dictionary = {},
	p_materials_spent: Dictionary = {}
) -> void:
	status = p_status
	error = p_error
	_evaluation = p_evaluation.duplicate(true)
	_state_before = p_state_before.duplicate(true)
	_state_after = p_state_after.duplicate(true)
	cultivation_spent = p_cultivation_spent
	cultivation_after = p_cultivation_after
	_wallet_before = p_wallet_before.duplicate(true)
	_wallet_after = p_wallet_after.duplicate(true)
	_materials_spent = p_materials_spent.duplicate(true)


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
		"wallet_before": _wallet_before.duplicate(true),
		"wallet_after": _wallet_after.duplicate(true),
		"materials_spent": _materials_spent.duplicate(true),
	}
