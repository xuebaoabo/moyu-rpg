extends "res://scripts/combat/boss_mechanic_runtime.gd"

const PHASE_INACTIVE := "inactive"
const PHASE_GUARDED := "guarded"

var _defense_per_stack_ratio: float = 0.0
var _max_stacks: int = 0
var _duration_seconds: float = 0.0
var _stacks: int = 0
var _expires_at: float = INF


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	super(config, enemy_snapshot)
	_defense_per_stack_ratio = float(
		_config.get("defense_per_stack_ratio", 0.0)
	)
	_max_stacks = int(_config.get("max_stacks", 0))
	_duration_seconds = float(_config.get("duration_seconds", 0.0))


func get_next_scheduled_time() -> float:
	return _expires_at


func process_due(simulation_time: float, time_epsilon: float) -> Dictionary:
	if _stacks <= 0 or _expires_at > simulation_time + time_epsilon:
		return {}
	_stacks = 0
	_expires_at = INF
	var payload := _event_payload("stacks_cleared")
	payload["stacks"] = 0
	payload["effective_modifier"] = 1.0
	payload["effective_def_multiplier"] = 1.0
	return {"event_payload": payload}


func on_player_critical_damage_packet_resolved(
	simulation_time: float
) -> Dictionary:
	var action := "stacks_refreshed"
	if _stacks < _max_stacks:
		_stacks += 1
		action = "stack_added"
	_expires_at = simulation_time + _duration_seconds
	var effective_multiplier := _effective_def_multiplier()
	var payload := _event_payload(action)
	payload["stacks"] = _stacks
	payload["effective_modifier"] = effective_multiplier
	payload["effective_def_multiplier"] = effective_multiplier
	payload["expires_at"] = _expires_at
	return {"event_payload": payload}


func get_effective_enemy_def() -> float:
	return _base_enemy_def * _effective_def_multiplier()


func get_snapshot() -> Dictionary:
	var effective_multiplier := _effective_def_multiplier()
	var snapshot := {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": PHASE_INACTIVE if _stacks == 0 else PHASE_GUARDED,
		"stacks": _stacks,
		"effective_atk_multiplier": 1.0,
		"effective_def_multiplier": effective_multiplier,
		"incoming_damage_multiplier": 1.0,
	}
	if _stacks > 0:
		snapshot["expires_at"] = _expires_at
		snapshot["next_trigger_at"] = _expires_at
	return snapshot


func _effective_def_multiplier() -> float:
	return 1.0 + _defense_per_stack_ratio * _stacks
