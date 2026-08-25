class_name BossMechanicRuntime
extends RefCounted

var _config: Dictionary = {}
var _boss_mechanic_id: String = ""
var _mechanic_type: String = ""
var _base_enemy_atk: float = 0.0
var _base_enemy_def: float = 0.0
var _base_enemy_max_hp: float = 0.0


func _init(config: Dictionary = {}, enemy_snapshot: Dictionary = {}) -> void:
	_config = config.duplicate(true)
	_boss_mechanic_id = String(_config.get("id", ""))
	_mechanic_type = String(_config.get("type", ""))
	_base_enemy_atk = maxf(0.0, float(enemy_snapshot.get("atk", 0.0)))
	_base_enemy_def = maxf(0.0, float(enemy_snapshot.get("def", 0.0)))
	_base_enemy_max_hp = maxf(0.0, float(enemy_snapshot.get("max_hp", 0.0)))


func get_next_scheduled_time() -> float:
	return INF


func process_due(_simulation_time: float, _time_epsilon: float) -> Dictionary:
	return {}


func on_player_critical_damage_packet_resolved(
	_simulation_time: float
) -> Dictionary:
	return {}


func get_effective_enemy_atk() -> float:
	return _base_enemy_atk


func get_effective_enemy_def() -> float:
	return _base_enemy_def


func get_incoming_player_damage_multiplier() -> float:
	return 1.0


func get_snapshot() -> Dictionary:
	return {
		"active": true,
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"phase": "deferred",
		"effective_atk_multiplier": 1.0,
		"effective_def_multiplier": 1.0,
		"incoming_damage_multiplier": 1.0,
	}


func _event_payload(action: String) -> Dictionary:
	return {
		"boss_mechanic_id": _boss_mechanic_id,
		"mechanic_type": _mechanic_type,
		"action": action,
	}
