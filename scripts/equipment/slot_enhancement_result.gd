class_name SlotEnhancementResult
extends RefCounted

const STATUS_SUCCESS := "success"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var status: String = STATUS_TECHNICAL_FAILURE
var error: String = ""
var error_source: String = ""
var diagnostic: String = ""
var slot: int = -1
var slot_id: String = ""
var level_before: int = -1
var level_after: int = -1
var gold_spent: int = 0
var equipment_essence_spent: int = 0

var _evaluation: Dictionary = {}
var _enhancement_state_before: Dictionary = {}
var _enhancement_state_after: Dictionary = {}
var _wallet_before: Dictionary = {}
var _wallet_after: Dictionary = {}

var evaluation: Dictionary:
	get:
		return _evaluation.duplicate(true)

var enhancement_state_before: Dictionary:
	get:
		return _enhancement_state_before.duplicate(true)

var enhancement_state_after: Dictionary:
	get:
		return _enhancement_state_after.duplicate(true)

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
	p_slot: int = -1,
	p_slot_id: String = "",
	p_level_before: int = -1,
	p_level_after: int = -1,
	p_gold_spent: int = 0,
	p_equipment_essence_spent: int = 0,
	p_evaluation: Dictionary = {},
	p_enhancement_state_before: Dictionary = {},
	p_enhancement_state_after: Dictionary = {},
	p_wallet_before: Dictionary = {},
	p_wallet_after: Dictionary = {}
) -> void:
	status = p_status
	error = p_error
	error_source = p_error_source
	diagnostic = p_diagnostic
	slot = p_slot
	slot_id = p_slot_id
	level_before = p_level_before
	level_after = p_level_after
	gold_spent = p_gold_spent
	equipment_essence_spent = p_equipment_essence_spent
	_evaluation = p_evaluation.duplicate(true)
	_enhancement_state_before = p_enhancement_state_before.duplicate(true)
	_enhancement_state_after = p_enhancement_state_after.duplicate(true)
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
		"success": is_success(),
		"gameplay_rejection": is_gameplay_rejection(),
		"technical_failure": is_technical_failure(),
		"slot": slot,
		"slot_id": slot_id,
		"level_before": level_before,
		"level_after": level_after,
		"gold_spent": gold_spent,
		"equipment_essence_spent": equipment_essence_spent,
		"evaluation": _evaluation.duplicate(true),
		"enhancement_state_before": _enhancement_state_before.duplicate(true),
		"enhancement_state_after": _enhancement_state_after.duplicate(true),
		"wallet_before": _wallet_before.duplicate(true),
		"wallet_after": _wallet_after.duplicate(true),
	}
