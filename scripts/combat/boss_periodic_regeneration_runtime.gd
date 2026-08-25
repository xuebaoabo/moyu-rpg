extends "res://scripts/combat/boss_mechanic_runtime.gd"

var _interval_seconds: float = 0.0
var _max_hp_heal_ratio: float = 0.0
var _next_trigger_at: float = INF


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	super(config, enemy_snapshot)
	_interval_seconds = float(_config.get("interval_seconds", 0.0))
	_max_hp_heal_ratio = float(_config.get("max_hp_heal_ratio", 0.0))
	_next_trigger_at = _interval_seconds


func get_next_scheduled_time() -> float:
	return _next_trigger_at


func process_due(simulation_time: float, time_epsilon: float) -> Dictionary:
	if _next_trigger_at > simulation_time + time_epsilon:
		return {}
	_next_trigger_at += _interval_seconds
	var requested_healing := _base_enemy_max_hp * _max_hp_heal_ratio
	var payload := _event_payload("heal_tick")
	payload["requested_healing"] = requested_healing
	return {
		"enemy_healing_requested": requested_healing,
		"event_payload": payload,
	}


func get_snapshot() -> Dictionary:
	return {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": "regenerating",
		"next_trigger_at": _next_trigger_at,
		"effective_atk_multiplier": 1.0,
		"effective_def_multiplier": 1.0,
		"incoming_damage_multiplier": 1.0,
	}
