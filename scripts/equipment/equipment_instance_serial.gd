class_name EquipmentInstanceSerial
extends RefCounted

const FIRST_SERIAL := 1
const MAX_SERIAL := 9007199254740991
const ERROR_INVALID_SERIAL := "invalid_serial"
const ERROR_SERIAL_EXHAUSTED := "serial_exhausted"

var _next_serial: int = FIRST_SERIAL
var _last_error: String = ""


func _init(initial_next_serial: int = FIRST_SERIAL) -> void:
	if not restore_snapshot(initial_next_serial):
		_next_serial = FIRST_SERIAL


func next_id(
	_source_session_event_sequence: int = 0,
	_battle_serial: int = 0,
	_stage_number: int = 0,
	_drop_index: int = 0
) -> String:
	_last_error = ""
	if _next_serial < FIRST_SERIAL or _next_serial >= MAX_SERIAL:
		_last_error = ERROR_SERIAL_EXHAUSTED
		return ""
	var instance_id := "equipment-%d" % _next_serial
	_next_serial += 1
	return instance_id


func next_serial_snapshot() -> int:
	return _next_serial


func restore_snapshot(next_serial: int) -> bool:
	_last_error = ""
	if next_serial < FIRST_SERIAL or next_serial > MAX_SERIAL:
		_last_error = ERROR_INVALID_SERIAL
		return false
	_next_serial = next_serial
	return true


func get_last_error() -> String:
	return _last_error
