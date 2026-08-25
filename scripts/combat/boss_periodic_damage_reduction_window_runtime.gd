extends "res://scripts/combat/boss_mechanic_runtime.gd"

const PHASE_UNSHIELDED := "unshielded"
const PHASE_SHIELDED := "shielded"

var _cycle_seconds: float = 0.0
var _active_duration_seconds: float = 0.0
var _shield_incoming_damage_multiplier: float = 1.0
var _shield_active: bool = false
var _next_activation_at: float = INF
var _next_trigger_at: float = INF


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	super(config, enemy_snapshot)
	_cycle_seconds = float(_config.get("cycle_seconds", 0.0))
	_active_duration_seconds = float(
		_config.get("active_duration_seconds", 0.0)
	)
	_shield_incoming_damage_multiplier = float(
		_config.get("incoming_damage_multiplier", 1.0)
	)
	_next_activation_at = _cycle_seconds
	_next_trigger_at = _next_activation_at


func get_next_scheduled_time() -> float:
	return _next_trigger_at


func process_due(simulation_time: float, time_epsilon: float) -> Dictionary:
	if _next_trigger_at > simulation_time + time_epsilon:
		return {}
	var payload: Dictionary
	if not _shield_active:
		_shield_active = true
		_next_trigger_at = _next_activation_at + _active_duration_seconds
		payload = _event_payload("shield_activated")
		payload["shield_active"] = true
		payload["effective_modifier"] = _shield_incoming_damage_multiplier
		payload["incoming_damage_multiplier"] = (
			_shield_incoming_damage_multiplier
		)
	else:
		_shield_active = false
		_next_activation_at += _cycle_seconds
		_next_trigger_at = _next_activation_at
		payload = _event_payload("shield_expired")
		payload["shield_active"] = false
		payload["effective_modifier"] = 1.0
		payload["incoming_damage_multiplier"] = 1.0
	return {"event_payload": payload}


func get_incoming_player_damage_multiplier() -> float:
	if _shield_active:
		return _shield_incoming_damage_multiplier
	return 1.0


func get_snapshot() -> Dictionary:
	return {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": PHASE_SHIELDED if _shield_active else PHASE_UNSHIELDED,
		"shield_active": _shield_active,
		"next_trigger_at": _next_trigger_at,
		"effective_atk_multiplier": 1.0,
		"effective_def_multiplier": 1.0,
		"incoming_damage_multiplier": (
			get_incoming_player_damage_multiplier()
		),
	}
