extends "res://scripts/combat/boss_mechanic_runtime.gd"

var _interval_seconds: float = 0.0
var _attack_per_stack_ratio: float = 0.0
var _stacks: int = 0
var _next_trigger_at: float = INF


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	super(config, enemy_snapshot)
	_interval_seconds = float(_config.get("interval_seconds", 0.0))
	_attack_per_stack_ratio = float(
		_config.get("attack_per_stack_ratio", 0.0)
	)
	_next_trigger_at = _interval_seconds


func get_next_scheduled_time() -> float:
	return _next_trigger_at


func process_due(simulation_time: float, time_epsilon: float) -> Dictionary:
	if _next_trigger_at > simulation_time + time_epsilon:
		return {}
	_stacks += 1
	_next_trigger_at += _interval_seconds
	var effective_multiplier := 1.0 + _attack_per_stack_ratio * _stacks
	var payload := _event_payload("stack_added")
	payload["stacks"] = _stacks
	payload["effective_modifier"] = effective_multiplier
	payload["effective_atk_multiplier"] = effective_multiplier
	return {"event_payload": payload}


func get_effective_enemy_atk() -> float:
	return _base_enemy_atk * (1.0 + _attack_per_stack_ratio * _stacks)


func get_snapshot() -> Dictionary:
	var effective_multiplier := 1.0 + _attack_per_stack_ratio * _stacks
	return {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": "stacking",
		"stacks": _stacks,
		"next_trigger_at": _next_trigger_at,
		"effective_atk_multiplier": effective_multiplier,
		"effective_def_multiplier": 1.0,
		"incoming_damage_multiplier": 1.0,
	}
