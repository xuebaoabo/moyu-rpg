extends "res://scripts/equipment/slot_enhancement_state.gd"

var fail_advance_on_call: int = 0
var mutate_then_fail_advance_on_call: int = 0
var corrupt_advance_on_call: int = 0
var fail_restore: bool = false
var advance_call_count: int = 0
var restore_call_count: int = 0


func inject_raw_level(slot: int, level: int) -> void:
	_levels_by_slot[slot] = level


func erase_raw_slot(slot: int) -> void:
	_levels_by_slot.erase(slot)


func advance_level(slot: int) -> bool:
	advance_call_count += 1
	if advance_call_count == fail_advance_on_call:
		_last_error = "injected_state_commit_failure"
		return false
	if advance_call_count == mutate_then_fail_advance_on_call:
		if super.advance_level(slot):
			_last_error = "injected_state_mutation_then_failure"
			return false
	if advance_call_count == corrupt_advance_on_call:
		if not super.advance_level(slot):
			return false
		_levels_by_slot[slot] = int(_levels_by_slot[slot]) + 1
		return true
	return super.advance_level(slot)


func _restore_levels(snapshot: Dictionary) -> bool:
	restore_call_count += 1
	if fail_restore:
		_last_error = "injected_state_rollback_failure"
		return false
	return super._restore_levels(snapshot)
