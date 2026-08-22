class_name ResourceWallet
extends RefCounted

const ERROR_INVALID_GOLD_AMOUNT := "invalid_gold_amount"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const MAX_GOLD := 9223372036854775807

var _gold: int = 0
var _last_error: String = ""


func get_gold() -> int:
	return _gold


func can_add_gold(amount: int) -> bool:
	return _get_add_gold_error(amount).is_empty()


func add_gold(amount: int) -> bool:
	var error := _get_add_gold_error(amount)
	if not error.is_empty():
		_last_error = error
		return false
	_gold += amount
	_last_error = ""
	return true


func get_last_error() -> String:
	return _last_error


func to_dictionary() -> Dictionary:
	return {
		"gold": _gold,
	}


func _get_add_gold_error(amount: int) -> String:
	if amount < 0:
		return ERROR_INVALID_GOLD_AMOUNT
	if amount > MAX_GOLD - _gold:
		return ERROR_NUMERIC_OVERFLOW
	return ""
