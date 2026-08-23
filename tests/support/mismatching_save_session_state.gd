class_name MismatchingSaveSessionState
extends "res://scripts/session/battle_session_state.gd"

var _mismatch_after_restore: bool = false


func progression_snapshot() -> Dictionary:
	var snapshot := super.progression_snapshot()
	if _mismatch_after_restore:
		snapshot["selected_farming_stage_number"] = 1
	return snapshot


func restore_progression_snapshot(
	snapshot: Dictionary,
	stage_repository = null,
	expected_runtime_stage_number: int = 0
) -> bool:
	var restored := super.restore_progression_snapshot(
		snapshot, stage_repository, expected_runtime_stage_number
	)
	if restored:
		_mismatch_after_restore = true
	return restored


func save_restore_snapshot() -> Dictionary:
	var snapshot := super.save_restore_snapshot()
	snapshot["test_mismatch_after_restore"] = _mismatch_after_restore
	return snapshot


func restore_save_rollback_snapshot(snapshot: Dictionary) -> bool:
	var restored := super.restore_save_rollback_snapshot(snapshot)
	if restored:
		_mismatch_after_restore = bool(
			snapshot.get("test_mismatch_after_restore", false)
		)
	return restored
