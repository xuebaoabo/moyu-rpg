extends "res://scripts/combat/boss_mechanic_runtime.gd"

const PHASE_FORTIFIED := "fortified"
const PHASE_OVERLOAD := "overload"

var _fortified_duration_seconds: float = 0.0
var _fortified_defense_multiplier: float = 1.0
var _overload_incoming_damage_multiplier: float = 1.0
var _phase: String = PHASE_FORTIFIED
var _next_trigger_at: float = INF


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	super(config, enemy_snapshot)
	_fortified_duration_seconds = float(
		_config.get("fortified_duration_seconds", 0.0)
	)
	_fortified_defense_multiplier = float(
		_config.get("fortified_defense_multiplier", 1.0)
	)
	_overload_incoming_damage_multiplier = float(
		_config.get("overload_incoming_damage_multiplier", 1.0)
	)
	_next_trigger_at = _fortified_duration_seconds


func get_next_scheduled_time() -> float:
	return _next_trigger_at


func process_due(simulation_time: float, time_epsilon: float) -> Dictionary:
	if _next_trigger_at > simulation_time + time_epsilon:
		return {}
	_phase = PHASE_OVERLOAD
	_next_trigger_at = INF
	var payload := _event_payload("phase_changed")
	payload["phase"] = _phase
	payload["effective_modifier"] = _overload_incoming_damage_multiplier
	payload["effective_defense_multiplier"] = 1.0
	payload["incoming_damage_multiplier"] = (
		_overload_incoming_damage_multiplier
	)
	return {"event_payload": payload}


func get_effective_enemy_def() -> float:
	if _phase == PHASE_FORTIFIED:
		return _base_enemy_def * _fortified_defense_multiplier
	return _base_enemy_def


func get_incoming_player_damage_multiplier() -> float:
	if _phase == PHASE_OVERLOAD:
		return _overload_incoming_damage_multiplier
	return 1.0


func get_snapshot() -> Dictionary:
	var snapshot := {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": _phase,
		"effective_atk_multiplier": 1.0,
		"effective_def_multiplier": (
			_fortified_defense_multiplier
			if _phase == PHASE_FORTIFIED
			else 1.0
		),
		"incoming_damage_multiplier": get_incoming_player_damage_multiplier(),
	}
	if _phase == PHASE_FORTIFIED:
		snapshot["next_trigger_at"] = _next_trigger_at
	return snapshot
