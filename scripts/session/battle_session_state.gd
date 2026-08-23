class_name BattleSessionState
extends RefCounted

const PHASE_IDLE := "idle"
const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"

var phase: String = PHASE_IDLE
var is_paused: bool = true
var current_stage_number: int = 1
var highest_cleared_stage: int = 0
var highest_stable_normal_stage: int = 0
var boss_failure_stage: int = 0
var consecutive_boss_failures: int = 0
var progression_blocked_by_boss: bool = false
var progression_complete: bool = false
var session_time: float = 0.0
var phase_time_remaining: float = 0.0
var battle_serial: int = 0
var last_battle_seed: int = 0
var start_attempt_serial: int = 0
var last_start_attempt_seed: int = 0
var pending_challenge_stage: int = 0
var pending_breakthrough: Dictionary = {}
var last_combat_result: Dictionary = {}
var last_reward_settlement: Dictionary = {}
var last_breakthrough_result: Dictionary = {}
var technical_stop_reason: String = ""
var boss_bottleneck_hint_active: bool = false
var session_event_sequence: int = 0

var _session_events: Array[Dictionary] = []


func append_event(event_type: String, payload: Dictionary = {}) -> void:
	session_event_sequence += 1
	_session_events.append(
		{
			"sequence": session_event_sequence,
			"session_time": session_time,
			"type": event_type,
			"payload": payload.duplicate(true),
		}
	)


func get_events() -> Array[Dictionary]:
	return get_events_since(0)


func get_events_since(sequence_exclusive: int) -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	var start_index := clampi(sequence_exclusive, 0, _session_events.size())
	for event_index in range(start_index, _session_events.size()):
		copies.append(_session_events[event_index].duplicate(true))
	return copies


func progression_snapshot() -> Dictionary:
	return {
		"current_stage_number": current_stage_number,
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"progression_complete": progression_complete,
	}


func restore_progression_snapshot(snapshot: Dictionary) -> bool:
	for field_id in [
		"current_stage_number",
		"highest_cleared_stage",
		"highest_stable_normal_stage",
	]:
		if typeof(snapshot.get(field_id)) != TYPE_INT:
			return false
	if typeof(snapshot.get("progression_complete")) != TYPE_BOOL:
		return false
	current_stage_number = int(snapshot["current_stage_number"])
	highest_cleared_stage = int(snapshot["highest_cleared_stage"])
	highest_stable_normal_stage = int(snapshot["highest_stable_normal_stage"])
	progression_complete = bool(snapshot["progression_complete"])
	return true


func to_dictionary() -> Dictionary:
	return {
		"phase": phase,
		"is_paused": is_paused,
		"current_stage_number": current_stage_number,
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"boss_failure_stage": boss_failure_stage,
		"consecutive_boss_failures": consecutive_boss_failures,
		"progression_blocked_by_boss": progression_blocked_by_boss,
		"progression_complete": progression_complete,
		"session_time": session_time,
		"phase_time_remaining": phase_time_remaining,
		"battle_serial": battle_serial,
		"last_battle_seed": last_battle_seed,
		"start_attempt_serial": start_attempt_serial,
		"last_start_attempt_seed": last_start_attempt_seed,
		"pending_challenge_stage": pending_challenge_stage,
		"pending_breakthrough": pending_breakthrough.duplicate(true),
		"last_combat_result": last_combat_result.duplicate(true),
		"last_reward_settlement": last_reward_settlement.duplicate(true),
		"last_breakthrough_result": last_breakthrough_result.duplicate(true),
		"technical_stop_reason": technical_stop_reason,
		"boss_bottleneck_hint_active": boss_bottleneck_hint_active,
		"session_event_sequence": session_event_sequence,
	}
