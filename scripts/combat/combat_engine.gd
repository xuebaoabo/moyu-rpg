class_name CombatEngine
extends RefCounted

const CombatEventScript = preload("res://scripts/combat/combat_event.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CombatResultScript = preload("res://scripts/combat/combat_result.gd")
const CombatStateScript = preload("res://scripts/combat/combat_state.gd")

var _combat_math
var _runtime_rules: Dictionary = {}
var _rng: RefCounted
var _state
var _result
var _priority_ids: Array[String] = []
var _time_epsilon: float = 0.0
var _max_duration: float = 0.0
var _max_processed_events: int = 0


func _init(
	core_stats_config: Dictionary = {},
	combat_runtime_config: Dictionary = {},
	combat_rng: RefCounted = null
) -> void:
	_combat_math = CombatMathScript.new(core_stats_config)
	_runtime_rules = combat_runtime_config.duplicate(true)
	_rng = combat_rng
	_time_epsilon = float(_runtime_rules.get("time_epsilon", 0.0))
	_max_duration = float(_runtime_rules.get("max_battle_duration_seconds", 0.0))
	_max_processed_events = int(_runtime_rules.get("max_processed_events", 0))
	_priority_ids = _load_priority_ids(
		_runtime_rules.get("same_timestamp_priorities", [])
	)


func start_battle(
	player_stats: Dictionary,
	profession_id: String,
	profession_level: int,
	enemy_state: Variant,
	skill_config: Dictionary = {}
) -> bool:
	if (
		_rng == null
		or not _rng.has_method("next_float")
		or _max_duration <= 0.0
		or _time_epsilon <= 0.0
		or _max_processed_events <= 0
		or _priority_ids.is_empty()
	):
		return false
	var enemy_snapshot := _enemy_to_dictionary(enemy_state)
	if enemy_snapshot.is_empty():
		return false
	var player_max_hp := float(player_stats.get("hp", 0.0))
	var enemy_max_hp := float(enemy_snapshot.get("max_hp", 0.0))
	var enemy_current_hp := float(enemy_snapshot.get("current_hp", enemy_max_hp))
	if player_max_hp <= 0.0 or enemy_max_hp <= 0.0 or enemy_current_hp <= 0.0:
		return false
	var battle_seed := 0
	if _rng.has_method("get_seed"):
		battle_seed = int(_rng.call("get_seed"))
	_state = CombatStateScript.new()
	_state.initialize(
		player_stats.duplicate(true),
		profession_id,
		profession_level,
		enemy_snapshot,
		skill_config.duplicate(true),
		battle_seed
	)
	_result = null
	var player_aps: float = _combat_math.capped_attacks_per_second(
		float(_state.player.get("aps", 0.0))
	)
	if player_aps > 0.0:
		_state.next_player_basic_attack_time = 1.0 / player_aps
	var enemy_aps: float = _combat_math.capped_attacks_per_second(
		float(_state.enemy.get("aps", 0.0))
	)
	if enemy_aps > 0.0:
		_state.next_enemy_basic_attack_time = 1.0 / enemy_aps
	_emit_event(
		"battle_started",
		"",
		"",
		{
			"seed": battle_seed,
			"profession_id": profession_id,
			"stage_number": int(_state.enemy.get("stage_number", 0)),
		}
	)
	return true


func advance(delta_seconds: float) -> void:
	if not _is_running() or delta_seconds < 0.0:
		return
	var target_time := minf(_max_duration, _state.simulation_time + delta_seconds)
	_process_until(target_time)


func run_to_completion():
	if _is_running():
		_process_until(_max_duration)
	return _result


func is_finished() -> bool:
	return _result != null


func get_result():
	return _result


func get_events() -> Array[Dictionary]:
	if _state == null:
		return []
	return _state.get_events_as_dictionaries()


func get_events_since(sequence_exclusive: int) -> Array[Dictionary]:
	if _state == null:
		return []
	return _state.get_events_since(sequence_exclusive)


func get_state() -> Dictionary:
	if _state == null:
		return {}
	return {
		"simulation_time": _state.simulation_time,
		"player": _state.player.duplicate(true),
		"enemy": _state.enemy.duplicate(true),
		"skill": _state.skill.duplicate(true),
		"next_player_basic_attack_time": _state.next_player_basic_attack_time,
		"next_enemy_basic_attack_time": _state.next_enemy_basic_attack_time,
		"next_skill_ready_time": _state.next_skill_ready_time,
		"active_statuses": _state.active_statuses.duplicate(true),
		"metrics": _state.metrics.duplicate(true),
		"battle_status": _state.battle_status,
		"processed_internal_events": _state.processed_internal_events,
		"seed": _state.seed,
	}


func _process_until(target_time: float) -> void:
	var clamped_target := clampf(target_time, _state.simulation_time, _max_duration)
	while _is_running():
		var next_time := _next_scheduled_time()
		if next_time > clamped_target + _time_epsilon:
			break
		_state.simulation_time = maxf(_state.simulation_time, next_time)
		_process_current_timestamp()
	if _is_running():
		_state.simulation_time = maxf(_state.simulation_time, clamped_target)


func _next_scheduled_time() -> float:
	var next_time := _max_duration
	next_time = minf(next_time, _state.next_player_basic_attack_time)
	next_time = minf(next_time, _state.next_enemy_basic_attack_time)
	next_time = minf(next_time, _state.next_skill_ready_time)
	for status_value in _state.active_statuses.values():
		if typeof(status_value) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = status_value
		next_time = minf(next_time, float(status.get("next_tick_at", INF)))
		next_time = minf(next_time, float(status.get("expires_at", INF)))
	return next_time


func _process_current_timestamp() -> void:
	for priority_id in _priority_ids:
		if not _is_running():
			break
		match priority_id:
			"status_tick":
				_process_due_status_ticks()
			"player_skill":
				_process_due_player_skill()
			"player_basic_attack":
				_process_due_player_basic_attack()
			"enemy_basic_attack":
				_process_due_enemy_basic_attack()
			"status_expire":
				_process_due_status_expirations()
	if _is_running() and _state.simulation_time >= _max_duration - _time_epsilon:
		_end_battle("timeout", "max_battle_duration")


func _process_due_player_skill() -> void:
	if not _is_due(_state.next_skill_ready_time) or _state.skill.is_empty():
		return
	if not _consume_internal_event():
		return
	var skill: Dictionary = _state.skill
	var cooldown: float = _combat_math.real_cooldown(
		float(skill.get("cooldown_seconds", 0.0)),
		float(_state.player.get("haste", 0.0))
	)
	_state.next_skill_ready_time = _state.simulation_time + cooldown
	_state.metrics["skill_cast_count"] = int(_state.metrics["skill_cast_count"]) + 1
	_emit_event(
		"skill_cast",
		"player",
		String(_state.enemy.get("unit_id", "enemy")),
		{
			"skill_id": String(skill.get("id", "")),
			"cooldown_seconds": cooldown,
		}
	)
	var hit_count := int(skill.get("hit_count", 1))
	var executed_hit := false
	var hit_index := 0
	while hit_index < hit_count:
		if not _is_running() or float(_state.enemy.get("current_hp", 0.0)) <= 0.0:
			break
		if not _consume_internal_event():
			return
		executed_hit = true
		_execute_player_damage_packet(
			"skill",
			float(skill.get("damage_coefficient", 0.0))
			* float(_state.player.get("skill_damage_multiplier", 0.0)),
			bool(skill.get("can_crit", false)),
			{
				"skill_id": String(skill.get("id", "")),
				"hit_number": hit_index + 1,
				"hit_count": hit_count,
			}
		)
		hit_index += 1
	if (
		executed_hit
		and _is_running()
		and float(_state.enemy.get("current_hp", 0.0)) > 0.0
		and typeof(skill.get("status_on_hit")) == TYPE_DICTIONARY
	):
		var status_config: Dictionary = skill["status_on_hit"]
		if not status_config.is_empty():
			_apply_or_refresh_status(status_config)


func _process_due_player_basic_attack() -> void:
	if not _is_due(_state.next_player_basic_attack_time):
		return
	if not _consume_internal_event():
		return
	var attacks_per_second: float = _combat_math.capped_attacks_per_second(
		float(_state.player.get("aps", 0.0))
	)
	if attacks_per_second <= 0.0:
		_state.next_player_basic_attack_time = INF
		return
	_state.next_player_basic_attack_time += 1.0 / attacks_per_second
	_state.metrics["player_basic_attack_count"] = (
		int(_state.metrics["player_basic_attack_count"]) + 1
	)
	_execute_player_damage_packet("basic_attack", 1.0, true, {})


func _process_due_enemy_basic_attack() -> void:
	if not _is_due(_state.next_enemy_basic_attack_time):
		return
	if not _consume_internal_event():
		return
	var attacks_per_second: float = _combat_math.capped_attacks_per_second(
		float(_state.enemy.get("aps", 0.0))
	)
	if attacks_per_second <= 0.0:
		_state.next_enemy_basic_attack_time = INF
		return
	_state.next_enemy_basic_attack_time += 1.0 / attacks_per_second
	_state.metrics["enemy_basic_attack_count"] = (
		int(_state.metrics["enemy_basic_attack_count"]) + 1
	)
	_emit_event(
		"attack",
		String(_state.enemy.get("unit_id", "enemy")),
		"player",
		{"attack_kind": "basic_attack"}
	)
	var attempted_damage: float = _combat_math.basic_attack_damage(
		float(_state.enemy.get("atk", 0.0)), float(_state.player.get("def", 0.0)), 0.0
	)
	_deal_damage(
		String(_state.enemy.get("unit_id", "enemy")),
		"player",
		attempted_damage,
		{"attack_kind": "basic_attack"}
	)


func _execute_player_damage_packet(
	attack_kind: String,
	damage_coefficient: float,
	can_crit: bool,
	extra_payload: Dictionary
) -> void:
	var target_id := String(_state.enemy.get("unit_id", "enemy"))
	var attack_payload := {"attack_kind": attack_kind}
	for key in extra_payload:
		attack_payload[key] = extra_payload[key]
	_emit_event("attack", "player", target_id, attack_payload)
	var attempted_damage := 0.0
	if attack_kind == "basic_attack":
		attempted_damage = _combat_math.basic_attack_damage(
			float(_state.player.get("atk", 0.0)),
			float(_state.enemy.get("def", 0.0)),
			float(_state.player.get("penetration", 0.0))
		)
	else:
		attempted_damage = _combat_math.skill_damage(
			float(_state.player.get("atk", 0.0)),
			damage_coefficient,
			float(_state.enemy.get("def", 0.0)),
			float(_state.player.get("penetration", 0.0))
		)
	if can_crit:
		var roll := float(_rng.call("next_float"))
		if _combat_math.is_critical(float(_state.player.get("crit_rate", 0.0)), roll):
			attempted_damage = _combat_math.critical_damage(
				attempted_damage,
				float(_state.player.get("crit_damage_multiplier", 0.0))
			)
			_state.metrics["critical_hit_count"] = (
				int(_state.metrics["critical_hit_count"]) + 1
			)
			var critical_payload := attack_payload.duplicate(true)
			critical_payload["random_roll"] = roll
			_emit_event("critical_hit", "player", target_id, critical_payload)
	_deal_damage("player", target_id, attempted_damage, attack_payload)


func _apply_or_refresh_status(status_config: Dictionary) -> void:
	var status_id := String(status_config.get("id", ""))
	var target_id := String(_state.enemy.get("unit_id", "enemy"))
	var status_key := "player:%s:%s" % [target_id, status_id]
	var duration := float(status_config.get("duration_seconds", 0.0))
	var interval := float(status_config.get("tick_interval_seconds", 0.0))
	var refreshed: bool = _state.active_statuses.has(status_key)
	var status: Dictionary
	if refreshed:
		status = (_state.active_statuses[status_key] as Dictionary).duplicate(true)
		status["expires_at"] = _state.simulation_time + duration
		status["source_snapshot"] = _create_status_source_snapshot(status_config)
		status["config"] = status_config.duplicate(true)
		if bool(status_config.get("refresh_resets_next_tick", false)):
			status["next_tick_at"] = _state.simulation_time + interval
	else:
		status = {
			"status_id": status_id,
			"source_id": "player",
			"target_id": target_id,
			"next_tick_at": _state.simulation_time + interval,
			"expires_at": _state.simulation_time + duration,
			"tick_count": 0,
			"source_snapshot": _create_status_source_snapshot(status_config),
			"config": status_config.duplicate(true),
		}
	_state.active_statuses[status_key] = status
	_emit_event(
		"status_applied",
		"player",
		target_id,
		{
			"status_id": status_id,
			"refreshed": refreshed,
			"next_tick_at": float(status["next_tick_at"]),
			"expires_at": float(status["expires_at"]),
		}
	)


func _create_status_source_snapshot(status_config: Dictionary) -> Dictionary:
	var snapshot: Dictionary = {}
	var source_stat_id := String(status_config.get("source_stat_id", ""))
	var penetration_stat_id := String(status_config.get("penetration_stat_id", ""))
	snapshot[source_stat_id] = float(_state.player.get(source_stat_id, 0.0))
	snapshot[penetration_stat_id] = float(_state.player.get(penetration_stat_id, 0.0))
	var multipliers_value: Variant = status_config.get("multiplier_stat_ids", [])
	if typeof(multipliers_value) == TYPE_ARRAY:
		for multiplier_id_value in multipliers_value:
			var multiplier_id := String(multiplier_id_value)
			snapshot[multiplier_id] = float(_state.player.get(multiplier_id, 0.0))
	return snapshot


func _process_due_status_ticks() -> void:
	var due_keys := _due_status_keys("next_tick_at")
	for status_key in due_keys:
		if not _is_running() or not _state.active_statuses.has(status_key):
			break
		var status: Dictionary = _state.active_statuses[status_key]
		if float(status.get("next_tick_at", INF)) > float(status.get("expires_at", -INF)) + _time_epsilon:
			continue
		if not _consume_internal_event():
			return
		_process_status_tick(status_key, status)


func _process_status_tick(status_key: String, status: Dictionary) -> void:
	var config: Dictionary = status.get("config", {})
	var snapshot: Dictionary = status.get("source_snapshot", {})
	var tick_number := int(status.get("tick_count", 0)) + 1
	_emit_event(
		"status_tick",
		String(status.get("source_id", "player")),
		String(status.get("target_id", "enemy")),
		{"status_id": String(status.get("status_id", "")), "tick_number": tick_number}
	)
	var source_stat_id := String(config.get("source_stat_id", ""))
	var penetration_stat_id := String(config.get("penetration_stat_id", ""))
	var combined_coefficient := float(config.get("damage_coefficient", 0.0))
	var multipliers_value: Variant = config.get("multiplier_stat_ids", [])
	if typeof(multipliers_value) == TYPE_ARRAY:
		for multiplier_id_value in multipliers_value:
			combined_coefficient *= float(snapshot.get(String(multiplier_id_value), 0.0))
	var attempted_damage: float = _combat_math.skill_damage(
		float(snapshot.get(source_stat_id, 0.0)),
		combined_coefficient,
		float(_state.enemy.get("def", 0.0)),
		float(snapshot.get(penetration_stat_id, 0.0))
	)
	if bool(config.get("can_crit", false)):
		var roll := float(_rng.call("next_float"))
		if _combat_math.is_critical(float(_state.player.get("crit_rate", 0.0)), roll):
			attempted_damage = _combat_math.critical_damage(
				attempted_damage,
				float(_state.player.get("crit_damage_multiplier", 0.0))
			)
			_state.metrics["critical_hit_count"] = (
				int(_state.metrics["critical_hit_count"]) + 1
			)
			_emit_event(
				"critical_hit",
				String(status.get("source_id", "player")),
				String(status.get("target_id", "enemy")),
				{
					"status_id": String(status.get("status_id", "")),
					"tick_number": tick_number,
					"random_roll": roll,
				}
			)
	_deal_damage(
		String(status.get("source_id", "player")),
		String(status.get("target_id", "enemy")),
		attempted_damage,
		{
			"attack_kind": "status_tick",
			"status_id": String(status.get("status_id", "")),
			"tick_number": tick_number,
		}
	)
	if not _is_running():
		return
	status["tick_count"] = tick_number
	status["next_tick_at"] = (
		float(status["next_tick_at"])
		+ float(config.get("tick_interval_seconds", 0.0))
	)
	_state.active_statuses[status_key] = status


func _process_due_status_expirations() -> void:
	var due_keys := _due_status_keys("expires_at")
	for status_key in due_keys:
		if not _state.active_statuses.has(status_key):
			continue
		if not _consume_internal_event():
			return
		_state.active_statuses.erase(status_key)


func _due_status_keys(time_key: String) -> Array[String]:
	var keys: Array[String] = []
	for status_key_value in _state.active_statuses:
		var status_key := String(status_key_value)
		var status_value: Variant = _state.active_statuses[status_key_value]
		if typeof(status_value) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = status_value
		if _is_due(float(status.get(time_key, INF))):
			keys.append(status_key)
	keys.sort()
	return keys


func _deal_damage(
	source_id: String,
	target_id: String,
	attempted_damage: float,
	extra_payload: Dictionary
) -> void:
	var target_is_player := target_id == "player"
	var target: Dictionary = _state.player if target_is_player else _state.enemy
	var hp_before := maxf(0.0, float(target.get("current_hp", 0.0)))
	var non_negative_attempted := maxf(0.0, attempted_damage)
	var effective_damage := minf(non_negative_attempted, hp_before)
	var hp_after := maxf(0.0, hp_before - effective_damage)
	target["current_hp"] = hp_after
	if target_is_player:
		_state.player = target
		_state.metrics["enemy_effective_damage"] = (
			float(_state.metrics["enemy_effective_damage"]) + effective_damage
		)
	else:
		_state.enemy = target
		_state.metrics["player_effective_damage"] = (
			float(_state.metrics["player_effective_damage"]) + effective_damage
		)
	_state.metrics["damage_packet_count"] = int(_state.metrics["damage_packet_count"]) + 1
	var payload := {
		"attempted_damage": non_negative_attempted,
		"effective_damage": effective_damage,
		"overkill": maxf(0.0, non_negative_attempted - effective_damage),
		"target_hp_before": hp_before,
		"target_hp_after": hp_after,
	}
	for key in extra_payload:
		payload[key] = extra_payload[key]
	_emit_event("damage_dealt", source_id, target_id, payload)
	if hp_after <= 0.0:
		_emit_event("unit_died", source_id, target_id, {})
		_end_battle("defeat" if target_is_player else "victory", "unit_died")


func _end_battle(outcome: String, reason: String) -> void:
	if not _is_running():
		return
	_state.battle_status = outcome
	_emit_event(
		"battle_ended",
		"",
		"",
		{"outcome": outcome, "reason": reason, "duration_seconds": _state.simulation_time}
	)
	_result = CombatResultScript.new()
	_result.outcome = outcome
	_result.termination_reason = reason
	_result.duration_seconds = _state.simulation_time
	_result.player_hp_remaining = float(_state.player.get("current_hp", 0.0))
	_result.enemy_hp_remaining = float(_state.enemy.get("current_hp", 0.0))
	_result.player_effective_damage = float(_state.metrics["player_effective_damage"])
	_result.enemy_effective_damage = float(_state.metrics["enemy_effective_damage"])
	if _result.duration_seconds <= _time_epsilon:
		_result.average_dps = 0.0
	else:
		_result.average_dps = _result.player_effective_damage / _result.duration_seconds
	_result.player_basic_attack_count = int(_state.metrics["player_basic_attack_count"])
	_result.enemy_basic_attack_count = int(_state.metrics["enemy_basic_attack_count"])
	_result.skill_cast_count = int(_state.metrics["skill_cast_count"])
	_result.critical_hit_count = int(_state.metrics["critical_hit_count"])
	_result.damage_packet_count = int(_state.metrics["damage_packet_count"])
	_result.event_count = _state.events.size()
	_result.seed = _state.seed


func _emit_event(
	event_type: String,
	source_id: String,
	target_id: String,
	payload: Dictionary
) -> void:
	var event = CombatEventScript.new(
		_state.next_event_sequence(),
		_state.simulation_time,
		event_type,
		source_id,
		target_id,
		payload
	)
	_state.events.append(event)


func _consume_internal_event() -> bool:
	_state.processed_internal_events += 1
	if _state.processed_internal_events > _max_processed_events:
		_end_battle("timeout", "max_processed_events")
		return false
	return true


func _is_due(scheduled_time: float) -> bool:
	return scheduled_time <= _state.simulation_time + _time_epsilon


func _is_running() -> bool:
	return _state != null and _state.battle_status == "running"


func _enemy_to_dictionary(enemy_state: Variant) -> Dictionary:
	if typeof(enemy_state) == TYPE_DICTIONARY:
		return (enemy_state as Dictionary).duplicate(true)
	if typeof(enemy_state) == TYPE_OBJECT and enemy_state != null and enemy_state.has_method("to_dictionary"):
		var value: Variant = enemy_state.call("to_dictionary")
		if typeof(value) == TYPE_DICTIONARY:
			return (value as Dictionary).duplicate(true)
	return {}


func _load_priority_ids(value: Variant) -> Array[String]:
	var priorities: Array[Dictionary] = []
	if typeof(value) != TYPE_ARRAY:
		return []
	for priority_value in value:
		if typeof(priority_value) == TYPE_DICTIONARY:
			priorities.append((priority_value as Dictionary).duplicate(true))
	priorities.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			return int(left.get("order", 0)) < int(right.get("order", 0))
	)
	var ids: Array[String] = []
	for priority in priorities:
		ids.append(String(priority.get("id", "")))
	return ids
