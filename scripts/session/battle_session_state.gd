class_name BattleSessionState
extends RefCounted

const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)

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
var selected_farming_stage_number: int = 0
var online_activity_mode: String = FarmingStageResolverScript.MODE_PROGRESSION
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
var pending_route: Dictionary = {}
var active_progression_challenge_return: Dictionary = {}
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
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"progression_complete": progression_complete,
		"selected_farming_stage_number": selected_farming_stage_number,
		"online_activity_mode": online_activity_mode,
	}


func restore_progression_snapshot(
	snapshot: Dictionary,
	stage_repository = null,
	expected_runtime_stage_number: int = 0
) -> bool:
	if snapshot.size() != 5:
		return false
	for field_id in [
		"highest_cleared_stage",
		"highest_stable_normal_stage",
		"selected_farming_stage_number",
	]:
		if typeof(snapshot.get(field_id)) != TYPE_INT:
			return false
	if typeof(snapshot.get("progression_complete")) != TYPE_BOOL:
		return false
	if typeof(snapshot.get("online_activity_mode")) != TYPE_STRING:
		return false
	var resolver = FarmingStageResolverScript.new()
	var runtime_result: Dictionary = resolver.resolve_runtime_stage(
		snapshot, stage_repository
	)
	if not bool(runtime_result.get("success", false)):
		return false
	var runtime_stage_number := int(runtime_result["stage_number"])
	if (
		expected_runtime_stage_number > 0
		and runtime_stage_number != expected_runtime_stage_number
	):
		return false

	_reset_runtime_for_save_restore()
	current_stage_number = runtime_stage_number
	highest_cleared_stage = int(snapshot["highest_cleared_stage"])
	highest_stable_normal_stage = int(snapshot["highest_stable_normal_stage"])
	progression_complete = bool(snapshot["progression_complete"])
	selected_farming_stage_number = int(snapshot["selected_farming_stage_number"])
	online_activity_mode = String(snapshot["online_activity_mode"])
	progression_blocked_by_boss = _is_restored_boss_fallback(
		stage_repository
	)
	return true


func save_restore_snapshot() -> Dictionary:
	return {
		"state": to_dictionary(),
		"session_events": _session_events.duplicate(true),
	}


func restore_save_rollback_snapshot(snapshot: Dictionary) -> bool:
	if (
		typeof(snapshot.get("state")) != TYPE_DICTIONARY
		or typeof(snapshot.get("session_events")) != TYPE_ARRAY
	):
		return false
	var state: Dictionary = snapshot["state"]
	for field_id in [
		"phase",
		"is_paused",
		"current_stage_number",
		"highest_cleared_stage",
		"highest_stable_normal_stage",
		"selected_farming_stage_number",
		"online_activity_mode",
		"boss_failure_stage",
		"consecutive_boss_failures",
		"progression_blocked_by_boss",
		"progression_complete",
		"session_time",
		"phase_time_remaining",
		"battle_serial",
		"last_battle_seed",
		"start_attempt_serial",
		"last_start_attempt_seed",
		"pending_challenge_stage",
		"pending_route",
		"active_progression_challenge_return",
		"pending_breakthrough",
		"last_combat_result",
		"last_reward_settlement",
		"last_breakthrough_result",
		"technical_stop_reason",
		"boss_bottleneck_hint_active",
		"session_event_sequence",
	]:
		if not state.has(field_id):
			return false
	phase = String(state["phase"])
	is_paused = bool(state["is_paused"])
	current_stage_number = int(state["current_stage_number"])
	highest_cleared_stage = int(state["highest_cleared_stage"])
	highest_stable_normal_stage = int(state["highest_stable_normal_stage"])
	selected_farming_stage_number = int(state["selected_farming_stage_number"])
	online_activity_mode = String(state["online_activity_mode"])
	boss_failure_stage = int(state["boss_failure_stage"])
	consecutive_boss_failures = int(state["consecutive_boss_failures"])
	progression_blocked_by_boss = bool(state["progression_blocked_by_boss"])
	progression_complete = bool(state["progression_complete"])
	session_time = float(state["session_time"])
	phase_time_remaining = float(state["phase_time_remaining"])
	battle_serial = int(state["battle_serial"])
	last_battle_seed = int(state["last_battle_seed"])
	start_attempt_serial = int(state["start_attempt_serial"])
	last_start_attempt_seed = int(state["last_start_attempt_seed"])
	pending_challenge_stage = int(state["pending_challenge_stage"])
	pending_route = (state["pending_route"] as Dictionary).duplicate(true)
	active_progression_challenge_return = (
		state["active_progression_challenge_return"] as Dictionary
	).duplicate(true)
	pending_breakthrough = (state["pending_breakthrough"] as Dictionary).duplicate(true)
	last_combat_result = (state["last_combat_result"] as Dictionary).duplicate(true)
	last_reward_settlement = (
		state["last_reward_settlement"] as Dictionary
	).duplicate(true)
	last_breakthrough_result = (
		state["last_breakthrough_result"] as Dictionary
	).duplicate(true)
	technical_stop_reason = String(state["technical_stop_reason"])
	boss_bottleneck_hint_active = bool(state["boss_bottleneck_hint_active"])
	session_event_sequence = int(state["session_event_sequence"])
	_session_events.clear()
	for event_value in snapshot["session_events"] as Array:
		if typeof(event_value) != TYPE_DICTIONARY:
			return false
		_session_events.append((event_value as Dictionary).duplicate(true))
	return true


func to_dictionary() -> Dictionary:
	return {
		"phase": phase,
		"is_paused": is_paused,
		"current_stage_number": current_stage_number,
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"selected_farming_stage_number": selected_farming_stage_number,
		"online_activity_mode": online_activity_mode,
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
		"pending_route": pending_route.duplicate(true),
		"active_progression_challenge_return": (
			active_progression_challenge_return.duplicate(true)
		),
		"pending_breakthrough": pending_breakthrough.duplicate(true),
		"last_combat_result": last_combat_result.duplicate(true),
		"last_reward_settlement": last_reward_settlement.duplicate(true),
		"last_breakthrough_result": last_breakthrough_result.duplicate(true),
		"technical_stop_reason": technical_stop_reason,
		"boss_bottleneck_hint_active": boss_bottleneck_hint_active,
		"session_event_sequence": session_event_sequence,
	}


func _reset_runtime_for_save_restore() -> void:
	phase = PHASE_IDLE
	is_paused = true
	boss_failure_stage = 0
	consecutive_boss_failures = 0
	progression_blocked_by_boss = false
	session_time = 0.0
	phase_time_remaining = 0.0
	battle_serial = 0
	last_battle_seed = 0
	start_attempt_serial = 0
	last_start_attempt_seed = 0
	pending_challenge_stage = 0
	pending_route.clear()
	active_progression_challenge_return.clear()
	pending_breakthrough.clear()
	last_combat_result.clear()
	last_reward_settlement.clear()
	last_breakthrough_result.clear()
	technical_stop_reason = ""
	boss_bottleneck_hint_active = false
	session_event_sequence = 0
	_session_events.clear()


func _is_restored_boss_fallback(stage_repository) -> bool:
	if (
		online_activity_mode != FarmingStageResolverScript.MODE_FARMING
		or progression_complete
		or current_stage_number <= 0
		or typeof(stage_repository) != TYPE_OBJECT
		or stage_repository == null
		or not stage_repository.has_method("get_stage")
	):
		return false
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(
		progression_snapshot(), stage_repository
	)
	if (
		not bool(resolved.get("success", false))
		or not bool(resolved.get("has_stage", false))
		or int(resolved.get("stage_number", 0)) != current_stage_number
	):
		return false
	var target_stage_number := highest_cleared_stage + 1
	var target_stage: Dictionary = stage_repository.call(
		"get_stage", target_stage_number
	)
	return (
		not target_stage.is_empty()
		and int(target_stage.get("number", 0)) == target_stage_number
		and String(target_stage.get("enemy_type_id", "")) == "boss"
	)
