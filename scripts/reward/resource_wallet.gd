class_name ResourceWallet
extends RefCounted

const ERROR_INVALID_GOLD_AMOUNT := "invalid_gold_amount"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const MAX_GOLD := 9223372036854775807

var _gold: int = 0
var _last_error: String = ""


func get_gold() -> int:
	return _gold


func add_gold(amount: int) -> bool:
	if amount < 0:
		_last_error = ERROR_INVALID_GOLD_AMOUNT
		return false
	if amount > MAX_GOLD - _gold:
		_last_error = ERROR_NUMERIC_OVERFLOW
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
