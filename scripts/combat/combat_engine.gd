class_name CombatEngine
extends RefCounted

const CombatEventScript = preload("res://scripts/combat/combat_event.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CombatResultScript = preload("res://scripts/combat/combat_result.gd")
const CombatStateScript = preload("res://scripts/combat/combat_state.gd")
const BossMechanicRegistryScript = preload(
	"res://scripts/combat/boss_mechanic_registry.gd"
)
const ProfessionPassiveRegistryScript = preload(
	"res://scripts/combat/profession_passive_registry.gd"
)
const LegendaryRuleRuntimeScript = preload(
	"res://scripts/combat/legendary_rule_runtime.gd"
)

var _combat_math
var _runtime_rules: Dictionary = {}
var _rng: RefCounted
var _state
var _result
var _boss_mechanic_runtime
var _profession_passive_runtime
var _legendary_rule_runtime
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
	skill_config: Variant = {},
	active_legendary_rule_ids: Variant = [],
	active_legendary_rules: Variant = []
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
	var skill_configs := _normalize_skill_configs(skill_config)
	if not _skill_input_is_empty(skill_config) and skill_configs.is_empty():
		return false
	var legendary_rule_ids := _normalize_active_legendary_rule_ids(
		active_legendary_rule_ids
	)
	if typeof(active_legendary_rule_ids) != TYPE_ARRAY or (
		(active_legendary_rule_ids as Array).size() != legendary_rule_ids.size()
	):
		return false
	var legendary_rules := _normalize_active_legendary_rules(
		active_legendary_rules, legendary_rule_ids
	)
	if typeof(active_legendary_rules) != TYPE_ARRAY or (
		(active_legendary_rules as Array).size() != legendary_rules.size()
	):
		return false
	var legendary_rule_runtime = LegendaryRuleRuntimeScript.new(
		legendary_rule_ids, legendary_rules, _time_epsilon
	)
	if not legendary_rule_runtime.is_valid():
		return false
	var boss_mechanic_config: Dictionary = {}
	var boss_mechanic_value: Variant = enemy_snapshot.get("boss_mechanic", {})
	if typeof(boss_mechanic_value) == TYPE_DICTIONARY:
		boss_mechanic_config = (boss_mechanic_value as Dictionary).duplicate(true)
	var boss_mechanic_runtime = BossMechanicRegistryScript.create_runtime(
		boss_mechanic_config, enemy_snapshot
	)
	if not boss_mechanic_config.is_empty() and boss_mechanic_runtime == null:
		return false
	var profession_parameters: Dictionary = {}
	var profession_parameters_value: Variant = player_stats.get(
		"profession_parameters", {}
	)
	if typeof(profession_parameters_value) == TYPE_DICTIONARY:
		profession_parameters = (
			profession_parameters_value as Dictionary
		).duplicate(true)
	var profession_passive_runtime = ProfessionPassiveRegistryScript.create_runtime(
		profession_id,
		profession_level,
		profession_parameters,
		_time_epsilon,
	)
	if (
		not profession_parameters.is_empty()
		and (
			profession_passive_runtime == null
			or not profession_passive_runtime.has_method("is_valid")
			or not bool(profession_passive_runtime.call("is_valid"))
		)
	):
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
		skill_configs,
		legendary_rule_ids,
		battle_seed
	)
	_result = null
	_boss_mechanic_runtime = boss_mechanic_runtime
	_profession_passive_runtime = profession_passive_runtime
	_legendary_rule_runtime = legendary_rule_runtime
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
		"skills": _state.skills.duplicate(true),
		"next_player_basic_attack_time": _state.next_player_basic_attack_time,
		"next_enemy_basic_attack_time": _state.next_enemy_basic_attack_time,
		"next_skill_ready_time": _state.next_skill_ready_time,
		"next_skill_ready_times": _state.next_skill_ready_times.duplicate(true),
		"next_crit_heal_ready_time": _state.next_crit_heal_ready_time,
		"active_statuses": _state.active_statuses.duplicate(true),
		"active_player_effects": _state.active_player_effects.duplicate(true),
		"active_legendary_rule_ids": _state.active_legendary_rule_ids.duplicate(),
		"legendary_rules": _legendary_rule_snapshot(),
		"profession_passive": _profession_passive_snapshot(),
		"boss_mechanic": _boss_mechanic_snapshot(),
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
	if _boss_mechanic_runtime != null:
		next_time = minf(
			next_time,
			float(_boss_mechanic_runtime.get_next_scheduled_time())
		)
	if (
		_profession_passive_runtime != null
		and _profession_passive_runtime.has_method("get_next_scheduled_time")
	):
		next_time = minf(
			next_time,
			float(_profession_passive_runtime.call("get_next_scheduled_time")),
		)
	next_time = minf(next_time, _state.next_player_basic_attack_time)
	next_time = minf(next_time, _state.next_enemy_basic_attack_time)
	for ready_at_value in _state.next_skill_ready_times.values():
		next_time = minf(next_time, float(ready_at_value))
	for effect_value in _state.active_player_effects.values():
		if typeof(effect_value) == TYPE_DICTIONARY:
			next_time = minf(
				next_time, float((effect_value as Dictionary).get("expires_at", INF))
			)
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
			"boss_mechanic":
				_process_due_boss_mechanic()
			"player_effect":
				_process_due_player_effects()
			"status_tick":
				_process_due_status_ticks()
			"player_skill":
				_process_due_player_skills()
			"player_basic_attack":
				_process_due_player_basic_attack()
			"enemy_basic_attack":
				_process_due_enemy_basic_attack()
			"status_expire":
				_process_due_status_expirations()
	if _is_running() and _state.simulation_time >= _max_duration - _time_epsilon:
		_end_battle("timeout", "max_battle_duration")


func _process_due_boss_mechanic() -> void:
	if _boss_mechanic_runtime == null:
		return
	if not _is_due(
		float(_boss_mechanic_runtime.get_next_scheduled_time())
	):
		return
	if not _consume_internal_event():
		return
	var transition_value: Variant = _boss_mechanic_runtime.process_due(
		_state.simulation_time, _time_epsilon
	)
	if typeof(transition_value) != TYPE_DICTIONARY:
		return
	var transition: Dictionary = transition_value
	_apply_boss_mechanic_transition(transition)


func _apply_boss_mechanic_transition(transition: Dictionary) -> void:
	var event_payload: Dictionary = {}
	var event_payload_value: Variant = transition.get("event_payload", {})
	if typeof(event_payload_value) == TYPE_DICTIONARY:
		event_payload = (event_payload_value as Dictionary).duplicate(true)
	if transition.has("enemy_healing_requested"):
		var healing := _apply_enemy_healing(
			float(transition.get("enemy_healing_requested", 0.0))
		)
		event_payload["requested_healing"] = healing["requested_healing"]
		event_payload["effective_healing"] = healing["effective_healing"]
	if event_payload.is_empty():
		return
	var enemy_id := String(_state.enemy.get("unit_id", "enemy"))
	_emit_event("boss_mechanic", enemy_id, enemy_id, event_payload)


func _process_due_player_effects() -> void:
	if (
		_profession_passive_runtime != null
		and _profession_passive_runtime.has_method("get_next_scheduled_time")
		and _profession_passive_runtime.has_method("process_due")
		and _is_due(
			float(_profession_passive_runtime.call("get_next_scheduled_time"))
		)
	):
		if not _consume_internal_event():
			return
		var passive_event_value: Variant = _profession_passive_runtime.call(
			"process_due", _state.simulation_time
		)
		if typeof(passive_event_value) == TYPE_DICTIONARY:
			var passive_event: Dictionary = passive_event_value
			if not passive_event.is_empty():
				_emit_event(
					"player_effect", "player", "player", passive_event
				)
	var due_effect_ids: Array[String] = []
	for effect_id_value in _state.active_player_effects:
		var effect_id := String(effect_id_value)
		var effect_value: Variant = _state.active_player_effects[effect_id_value]
		if (
			typeof(effect_value) == TYPE_DICTIONARY
			and _is_due(float((effect_value as Dictionary).get("expires_at", INF)))
		):
			due_effect_ids.append(effect_id)
	due_effect_ids.sort()
	for effect_id in due_effect_ids:
		if not _consume_internal_event():
			return
		var effect: Dictionary = _state.active_player_effects.get(effect_id, {})
		_state.active_player_effects.erase(effect_id)
		_emit_event(
			"player_effect",
			"player",
			String(effect.get("target_id", "player")),
			{
				"action": "temporary_effect_expired",
				"effect_id": effect_id,
				"skill_id": String(effect.get("skill_id", "")),
			},
		)


func _apply_or_refresh_player_effect(skill: Dictionary) -> void:
	var skill_id := String(skill.get("id", ""))
	var behavior_type := String(skill.get("behavior_type", ""))
	var effect_id := "skill:%s" % skill_id
	var refreshed: bool = _state.active_player_effects.has(effect_id)
	var target_id := (
		String(_state.enemy.get("unit_id", "enemy"))
		if behavior_type == "target_player_damage_taken_debuff"
		else "player"
	)
	var effect := {
		"effect_id": effect_id,
		"skill_id": skill_id,
		"behavior_type": behavior_type,
		"target_id": target_id,
		"stat_id": String(skill.get("effect_stat_id", "")),
		"operation": String(skill.get("effect_operation", "")),
		"value": float(skill.get("effect_value", 0.0)),
		"expires_at": (
			_state.simulation_time
			+ float(skill.get("duration_seconds", 0.0))
		),
	}
	_state.active_player_effects[effect_id] = effect
	_emit_event(
		"player_effect",
		"player",
		target_id,
		{
			"action": "temporary_effect_applied",
			"effect_id": effect_id,
			"skill_id": skill_id,
			"refreshed": refreshed,
			"expires_at": float(effect["expires_at"]),
		},
	)


func _process_due_player_skills() -> void:
	var due_skills := _due_skills()
	for skill in due_skills:
		if not _is_running():
			return
		if not _consume_internal_event():
			return
		_process_player_skill(skill)


func _process_player_skill(skill: Dictionary) -> void:
	var skill_id := String(skill.get("id", ""))
	var behavior_type := String(skill.get("behavior_type", "damage"))
	var cooldown: float = _combat_math.real_cooldown(
		float(skill.get("cooldown_seconds", 0.0)),
		_effective_player_haste(),
	)
	_state.next_skill_ready_times[skill_id] = _state.simulation_time + cooldown
	_sync_legacy_skill_ready_time()
	_state.metrics["skill_cast_count"] = int(_state.metrics["skill_cast_count"]) + 1
	var cast_counts: Dictionary = _state.metrics.get("skill_cast_counts_by_id", {})
	cast_counts[skill_id] = int(cast_counts.get(skill_id, 0)) + 1
	_state.metrics["skill_cast_counts_by_id"] = cast_counts
	_emit_event(
		"skill_cast",
		"player",
		String(_state.enemy.get("unit_id", "enemy")),
		{
			"skill_id": skill_id,
			"behavior_type": behavior_type,
			"cooldown_seconds": cooldown,
		}
	)
	var cast_context := _profession_skill_cast_started(behavior_type == "damage")
	var legendary_context: Dictionary = _legendary_rule_runtime.call(
		"on_skill_cast_started", behavior_type == "damage"
	)
	var cast_damage_multiplier := (
		float(cast_context.get("damage_multiplier", 1.0))
		* float(legendary_context.get("damage_multiplier", 1.0))
	)
	match behavior_type:
		"damage":
			_execute_damage_skill(skill, cast_damage_multiplier)
		"self_stat_buff", "target_player_damage_taken_debuff":
			_apply_or_refresh_player_effect(skill)
	if _is_running():
		_legendary_rule_runtime.call("on_skill_cast_completed")
		_profession_skill_cast_completed()


func _execute_damage_skill(
	skill: Dictionary, cast_damage_multiplier: float
) -> void:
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
			* float(_state.player.get("skill_damage_multiplier", 0.0))
			* cast_damage_multiplier,
			bool(skill.get("can_crit", false)),
			{
				"skill_id": String(skill.get("id", "")),
				"hit_number": hit_index + 1,
				"hit_count": hit_count,
				"cast_damage_multiplier": cast_damage_multiplier,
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
			_apply_or_refresh_status(status_config, cast_damage_multiplier)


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
	var legendary_multiplier := float(
		_legendary_rule_runtime.call("scheduled_basic_attack_damage_multiplier")
	)
	_execute_player_damage_packet(
		"basic_attack",
		legendary_multiplier,
		true,
		{
			"legendary_damage_multiplier": legendary_multiplier,
			"scheduled_basic_attack": true,
		},
	)
	_legendary_rule_runtime.call("on_scheduled_basic_attack_resolved")
	if not _is_running():
		return
	var follow_up_value: Variant = _legendary_rule_runtime.call("follow_up_config")
	if typeof(follow_up_value) != TYPE_DICTIONARY:
		return
	var follow_up: Dictionary = follow_up_value
	if follow_up.is_empty():
		return
	var trigger_roll := float(_rng.call("next_float"))
	if trigger_roll >= float(follow_up.get("trigger_chance", 0.0)):
		return
	_execute_player_damage_packet(
		"basic_attack_follow_up",
		float(follow_up.get("attack_coefficient", 0.0)),
		true,
		{
			"legendary_rule_id": "basic_attack_follow_up",
			"trigger_roll": trigger_roll,
			"scheduled_basic_attack": false,
		},
	)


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
		_effective_enemy_atk(), float(_state.player.get("def", 0.0)), 0.0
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
	var outgoing_multiplier := _player_outgoing_damage_multiplier(attack_kind)
	var attempted_damage := 0.0
	if attack_kind == "basic_attack":
		attempted_damage = _combat_math.basic_attack_damage(
			_effective_player_atk(),
			_effective_enemy_def(),
			float(_state.player.get("penetration", 0.0))
		)
		attempted_damage *= damage_coefficient
	else:
		attempted_damage = _combat_math.skill_damage(
			_effective_player_atk(),
			damage_coefficient,
			_effective_enemy_def(),
			float(_state.player.get("penetration", 0.0))
		)
	attempted_damage *= outgoing_multiplier
	var critical_resolution := _resolve_player_critical_if_needed(
		attempted_damage, can_crit, "player", target_id, attack_payload
	)
	attempted_damage = float(critical_resolution.get("damage", attempted_damage))
	attempted_damage *= _player_effect_incoming_damage_multiplier()
	attempted_damage *= _boss_incoming_player_damage_multiplier()
	_deal_damage("player", target_id, attempted_damage, attack_payload)
	_after_player_damage_packet(
		"player", bool(critical_resolution.get("was_critical", false))
	)


func _apply_or_refresh_status(
	status_config: Dictionary, cast_damage_multiplier: float = 1.0
) -> void:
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
		status["source_snapshot"] = _create_status_source_snapshot(
			status_config, cast_damage_multiplier
		)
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
			"source_snapshot": _create_status_source_snapshot(
				status_config, cast_damage_multiplier
			),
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


func _create_status_source_snapshot(
	status_config: Dictionary, cast_damage_multiplier: float = 1.0
) -> Dictionary:
	var snapshot: Dictionary = {}
	var source_stat_id := String(status_config.get("source_stat_id", ""))
	var penetration_stat_id := String(status_config.get("penetration_stat_id", ""))
	snapshot[source_stat_id] = (
		_effective_player_atk()
		if source_stat_id == "atk"
		else float(_state.player.get(source_stat_id, 0.0))
	)
	snapshot[penetration_stat_id] = float(_state.player.get(penetration_stat_id, 0.0))
	var multipliers_value: Variant = status_config.get("multiplier_stat_ids", [])
	if typeof(multipliers_value) == TYPE_ARRAY:
		for multiplier_id_value in multipliers_value:
			var multiplier_id := String(multiplier_id_value)
			snapshot[multiplier_id] = float(_state.player.get(multiplier_id, 0.0))
	snapshot["cast_damage_multiplier"] = cast_damage_multiplier
	snapshot["crit_rate"] = float(_state.player.get("crit_rate", 0.0))
	snapshot["crit_damage_multiplier"] = float(
		_state.player.get("crit_damage_multiplier", 0.0)
	)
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
	combined_coefficient *= float(snapshot.get("cast_damage_multiplier", 1.0))
	var attempted_damage: float = _combat_math.skill_damage(
		float(snapshot.get(source_stat_id, 0.0)),
		combined_coefficient,
		_effective_enemy_def(),
		float(snapshot.get(penetration_stat_id, 0.0))
	)
	attempted_damage *= _player_outgoing_damage_multiplier("status_tick")
	var source_id := String(status.get("source_id", "player"))
	var target_id := String(status.get("target_id", "enemy"))
	var status_id := String(status.get("status_id", ""))
	var is_burn := status_id == "burn"
	var can_crit := bool(config.get("can_crit", false))
	if is_burn and bool(_legendary_rule_runtime.call("burn_can_crit")):
		can_crit = true
	var critical_resolution := _resolve_player_critical_if_needed(
		attempted_damage,
		can_crit,
		source_id,
		target_id,
		{
			"status_id": status_id,
			"tick_number": tick_number,
		},
		{
			"crit_rate": float(snapshot.get("crit_rate", 0.0)),
			"crit_damage_multiplier": float(
				snapshot.get("crit_damage_multiplier", 0.0)
			),
		},
	)
	attempted_damage = float(critical_resolution.get("damage", attempted_damage))
	attempted_damage *= _player_effect_incoming_damage_multiplier()
	attempted_damage *= _boss_incoming_player_damage_multiplier()
	_deal_damage(
		source_id,
		target_id,
		attempted_damage,
		{
			"attack_kind": "status_tick",
			"status_id": status_id,
			"tick_number": tick_number,
		}
	)
	_after_player_damage_packet(
		source_id, bool(critical_resolution.get("was_critical", false))
	)
	if not _is_running():
		return
	var tick_interval := float(config.get("tick_interval_seconds", 0.0))
	var is_natural_final_tick := (
		is_burn
		and float(status.get("next_tick_at", INF)) + tick_interval
		> float(status.get("expires_at", -INF)) + _time_epsilon
	)
	status["tick_count"] = tick_number
	status["next_tick_at"] = (
		float(status["next_tick_at"])
		+ tick_interval
	)
	_state.active_statuses[status_key] = status
	if is_natural_final_tick:
		_process_burn_expiration_explosion(status, combined_coefficient)


func _process_burn_expiration_explosion(
	status: Dictionary, final_tick_coefficient: float
) -> void:
	var explosion_ratio := float(
		_legendary_rule_runtime.call("burn_expiration_explosion_ratio")
	)
	if not _is_running() or explosion_ratio <= 0.0:
		return
	if not _consume_internal_event():
		return
	var snapshot: Dictionary = status.get("source_snapshot", {})
	var config: Dictionary = status.get("config", {})
	var source_stat_id := String(config.get("source_stat_id", ""))
	var penetration_stat_id := String(config.get("penetration_stat_id", ""))
	var attempted_damage: float = _combat_math.skill_damage(
		float(snapshot.get(source_stat_id, 0.0)),
		final_tick_coefficient * explosion_ratio,
		_effective_enemy_def(),
		float(snapshot.get(penetration_stat_id, 0.0)),
	)
	attempted_damage *= _player_outgoing_damage_multiplier("rule_explosion")
	attempted_damage *= _player_effect_incoming_damage_multiplier()
	attempted_damage *= _boss_incoming_player_damage_multiplier()
	var source_id := String(status.get("source_id", "player"))
	var target_id := String(status.get("target_id", "enemy"))
	var payload := {
		"attack_kind": "rule_explosion",
		"legendary_rule_id": "burn_expiration_explosion",
		"status_id": "burn",
		"can_crit": false,
	}
	_emit_event("attack", source_id, target_id, payload)
	_deal_damage(source_id, target_id, attempted_damage, payload)


func _process_due_status_expirations() -> void:
	var due_keys := _due_status_keys("expires_at")
	for status_key in due_keys:
		if not _state.active_statuses.has(status_key):
			continue
		if not _consume_internal_event():
			return
		_state.active_statuses.erase(status_key)


func _effective_enemy_atk() -> float:
	if _boss_mechanic_runtime == null:
		return float(_state.enemy.get("atk", 0.0))
	return maxf(
		0.0, float(_boss_mechanic_runtime.get_effective_enemy_atk())
	)


func _effective_enemy_def() -> float:
	if _boss_mechanic_runtime == null:
		return float(_state.enemy.get("def", 0.0))
	return maxf(
		0.0, float(_boss_mechanic_runtime.get_effective_enemy_def())
	)


func _effective_player_atk() -> float:
	var attack := maxf(0.0, float(_state.player.get("atk", 0.0)))
	for effect_value in _state.active_player_effects.values():
		if typeof(effect_value) != TYPE_DICTIONARY:
			continue
		var effect: Dictionary = effect_value
		if String(effect.get("stat_id", "")) != "atk":
			continue
		match String(effect.get("operation", "")):
			"multiply":
				attack *= float(effect.get("value", 1.0))
			"add":
				attack += float(effect.get("value", 0.0))
	return maxf(0.0, attack)


func _effective_player_haste() -> float:
	var haste := maxf(0.0, float(_state.player.get("haste", 0.0)))
	for effect_value in _state.active_player_effects.values():
		if typeof(effect_value) != TYPE_DICTIONARY:
			continue
		var effect: Dictionary = effect_value
		if String(effect.get("stat_id", "")) != "haste":
			continue
		match String(effect.get("operation", "")):
			"multiply":
				haste *= float(effect.get("value", 1.0))
			"add":
				haste += float(effect.get("value", 0.0))
	return maxf(0.0, haste)


func _player_effect_incoming_damage_multiplier() -> float:
	var multiplier := 1.0
	for effect_value in _state.active_player_effects.values():
		if typeof(effect_value) != TYPE_DICTIONARY:
			continue
		var effect: Dictionary = effect_value
		if String(effect.get("stat_id", "")) != "player_damage_taken_multiplier":
			continue
		if String(effect.get("operation", "")) == "multiply":
			multiplier *= float(effect.get("value", 1.0))
	return maxf(0.0, multiplier)


func _boss_incoming_player_damage_multiplier() -> float:
	if _boss_mechanic_runtime == null:
		return 1.0
	return maxf(
		0.0,
		float(
			_boss_mechanic_runtime.get_incoming_player_damage_multiplier()
		)
	)


func _apply_enemy_healing(requested_healing: float) -> Dictionary:
	var maximum_hp := maxf(0.0, float(_state.enemy.get("max_hp", 0.0)))
	var hp_before := clampf(
		float(_state.enemy.get("current_hp", 0.0)), 0.0, maximum_hp
	)
	var non_negative_requested := maxf(0.0, requested_healing)
	var hp_after := minf(maximum_hp, hp_before + non_negative_requested)
	_state.enemy["current_hp"] = hp_after
	return {
		"requested_healing": non_negative_requested,
		"effective_healing": hp_after - hp_before,
	}


func _player_outgoing_damage_multiplier(attack_kind: String) -> float:
	var multiplier := 1.0
	if (
		_profession_passive_runtime != null
		and _profession_passive_runtime.has_method(
			"get_outgoing_damage_multiplier"
		)
	):
		multiplier *= float(
			_profession_passive_runtime.call(
				"get_outgoing_damage_multiplier"
			)
		)
	if attack_kind == "basic_attack":
		multiplier *= float(
			_state.player.get("basic_attack_damage_multiplier", 1.0)
		)
	if String(_state.enemy.get("enemy_type_id", "")) == "boss":
		multiplier *= float(_state.player.get("boss_damage_multiplier", 1.0))
	multiplier *= float(
		_legendary_rule_runtime.call(
			"boss_opening_damage_multiplier",
			String(_state.enemy.get("enemy_type_id", "")) == "boss",
			_state.simulation_time,
		)
	)
	var maximum_hp := maxf(0.0, float(_state.player.get("max_hp", 0.0)))
	var current_hp := clampf(
		float(_state.player.get("current_hp", 0.0)), 0.0, maximum_hp
	)
	if maximum_hp > 0.0 and current_hp >= maximum_hp:
		multiplier *= float(
			_state.player.get("full_hp_damage_multiplier", 1.0)
		)
	var low_hp_activation_ratio := maxf(
		0.0, float(_state.player.get("low_hp_damage_activation_ratio", 0.0))
	)
	if (
		maximum_hp > 0.0
		and low_hp_activation_ratio > 0.0
		and current_hp < maximum_hp * low_hp_activation_ratio
	):
		multiplier *= float(
			_state.player.get("low_hp_damage_multiplier", 1.0)
		)
	return maxf(0.0, multiplier)


func _resolve_player_critical_if_needed(
	attempted_damage: float,
	can_crit: bool,
	source_id: String,
	target_id: String,
	critical_payload: Dictionary,
	critical_snapshot: Dictionary = {}
) -> Dictionary:
	var resolution := {
		"damage": attempted_damage,
		"was_critical": false,
	}
	if not can_crit:
		return resolution
	var crit_rate := float(
		critical_snapshot.get("crit_rate", _state.player.get("crit_rate", 0.0))
	)
	var crit_damage_multiplier := float(
		critical_snapshot.get(
			"crit_damage_multiplier",
			_state.player.get("crit_damage_multiplier", 0.0),
		)
	)
	if source_id == "player":
		crit_damage_multiplier = float(
			_legendary_rule_runtime.call(
				"critical_damage_multiplier",
				crit_damage_multiplier,
				float(_state.player.get("current_hp", 0.0)),
				float(_state.player.get("max_hp", 0.0)),
			)
		)
	var roll := float(_rng.call("next_float"))
	if not _combat_math.is_critical(
		crit_rate, roll
	):
		return resolution
	var critical_damage: float = _combat_math.critical_damage(
		attempted_damage,
		crit_damage_multiplier
	)
	_state.metrics["critical_hit_count"] = (
		int(_state.metrics["critical_hit_count"]) + 1
	)
	var event_payload := critical_payload.duplicate(true)
	event_payload["random_roll"] = roll
	_emit_event("critical_hit", source_id, target_id, event_payload)
	if source_id == "player":
		_try_apply_crit_heal()
	resolution["damage"] = critical_damage
	resolution["was_critical"] = true
	return resolution


func _after_player_damage_packet(source_id: String, was_critical: bool) -> void:
	if (
		not was_critical
		or source_id != "player"
		or not _is_running()
	):
		return
	if (
		_profession_passive_runtime != null
		and _profession_passive_runtime.has_method(
			"on_player_critical_damage_packet_resolved"
		)
	):
		var passive_transition_value: Variant = _profession_passive_runtime.call(
			"on_player_critical_damage_packet_resolved",
			_state.simulation_time,
			_state.next_skill_ready_times.duplicate(true),
		)
		if typeof(passive_transition_value) == TYPE_DICTIONARY:
			var passive_transition: Dictionary = passive_transition_value
			var ready_times_value: Variant = passive_transition.get(
				"next_ready_times"
			)
			if typeof(ready_times_value) == TYPE_DICTIONARY:
				_state.next_skill_ready_times = (
					ready_times_value as Dictionary
				).duplicate(true)
				_sync_legacy_skill_ready_time()
			passive_transition.erase("next_ready_times")
			if not passive_transition.is_empty():
				_emit_event(
					"player_effect",
					"player",
					"player",
					passive_transition,
				)
	if (
		_legendary_rule_runtime != null
		and _legendary_rule_runtime.has_method(
			"on_player_critical_damage_packet_resolved"
		)
	):
		var rule_transition_value: Variant = _legendary_rule_runtime.call(
			"on_player_critical_damage_packet_resolved",
			_state.simulation_time,
			_state.next_skill_ready_times.duplicate(true),
		)
		if typeof(rule_transition_value) == TYPE_DICTIONARY:
			var rule_transition: Dictionary = rule_transition_value
			var rule_ready_times_value: Variant = rule_transition.get(
				"next_ready_times"
			)
			if typeof(rule_ready_times_value) == TYPE_DICTIONARY:
				_state.next_skill_ready_times = (
					rule_ready_times_value as Dictionary
				).duplicate(true)
				_sync_legacy_skill_ready_time()
			rule_transition.erase("next_ready_times")
			if not rule_transition.is_empty():
				_emit_event(
					"player_effect",
					"player",
					"player",
					rule_transition,
				)
	if _boss_mechanic_runtime == null:
		return
	var transition_value: Variant = _boss_mechanic_runtime.call(
		"on_player_critical_damage_packet_resolved",
		_state.simulation_time,
	)
	if typeof(transition_value) == TYPE_DICTIONARY:
		_apply_boss_mechanic_transition(transition_value as Dictionary)


func _try_apply_crit_heal() -> void:
	var heal_ratio := maxf(
		0.0, float(_state.player.get("crit_heal_max_hp_ratio", 0.0))
	)
	if heal_ratio <= 0.0:
		return
	if (
		_state.simulation_time + _time_epsilon
		< _state.next_crit_heal_ready_time
	):
		return
	var maximum_hp := maxf(0.0, float(_state.player.get("max_hp", 0.0)))
	if maximum_hp <= 0.0:
		return
	var hp_before := clampf(
		float(_state.player.get("current_hp", 0.0)), 0.0, maximum_hp
	)
	var requested_healing := maximum_hp * heal_ratio
	var hp_after := minf(maximum_hp, hp_before + requested_healing)
	_state.player["current_hp"] = hp_after
	_state.metrics["crit_heal_trigger_count"] = (
		int(_state.metrics["crit_heal_trigger_count"]) + 1
	)
	_state.metrics["crit_heal_effective_healing"] = (
		float(_state.metrics["crit_heal_effective_healing"])
		+ hp_after
		- hp_before
	)
	var internal_cooldown := maxf(
		0.0,
		float(
			_state.player.get("crit_heal_internal_cooldown_seconds", 0.0)
		)
	)
	_state.next_crit_heal_ready_time = _state.simulation_time + internal_cooldown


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


func _due_skills() -> Array[Dictionary]:
	var due_skills: Array[Dictionary] = []
	for skill in _state.skills:
		var skill_id := String(skill.get("id", ""))
		if _is_due(float(_state.next_skill_ready_times.get(skill_id, INF))):
			due_skills.append(skill.duplicate(true))
	due_skills.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			var left_priority := int(left.get("cast_priority", 20))
			var right_priority := int(right.get("cast_priority", 20))
			if left_priority != right_priority:
				return left_priority < right_priority
			return String(left.get("id", "")) < String(right.get("id", ""))
	)
	return due_skills


func _sync_legacy_skill_ready_time() -> void:
	var primary_skill_id := String(_state.skill.get("id", ""))
	_state.next_skill_ready_time = float(
		_state.next_skill_ready_times.get(primary_skill_id, INF)
	)


func _profession_skill_cast_started(is_damaging_skill: bool) -> Dictionary:
	if (
		_profession_passive_runtime == null
		or not _profession_passive_runtime.has_method("on_skill_cast_started")
	):
		return {"damage_multiplier": 1.0, "consumed_stacks": 0}
	var value: Variant = _profession_passive_runtime.call(
		"on_skill_cast_started", is_damaging_skill
	)
	if typeof(value) != TYPE_DICTIONARY:
		return {"damage_multiplier": 1.0, "consumed_stacks": 0}
	return (value as Dictionary).duplicate(true)


func _profession_skill_cast_completed() -> void:
	if (
		_profession_passive_runtime == null
		or not _profession_passive_runtime.has_method("on_skill_cast_completed")
	):
		return
	var value: Variant = _profession_passive_runtime.call(
		"on_skill_cast_completed"
	)
	if typeof(value) == TYPE_DICTIONARY and not (value as Dictionary).is_empty():
		_emit_event("player_effect", "player", "player", value as Dictionary)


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


func _boss_mechanic_snapshot() -> Dictionary:
	if _boss_mechanic_runtime == null:
		return {}
	var snapshot_value: Variant = _boss_mechanic_runtime.get_snapshot()
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


func _profession_passive_snapshot() -> Dictionary:
	if (
		_profession_passive_runtime == null
		or not _profession_passive_runtime.has_method("get_snapshot")
	):
		return {}
	var snapshot_value: Variant = _profession_passive_runtime.call("get_snapshot")
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


func _legendary_rule_snapshot() -> Dictionary:
	if (
		_legendary_rule_runtime == null
		or not _legendary_rule_runtime.has_method("get_snapshot")
	):
		return {}
	var snapshot_value: Variant = _legendary_rule_runtime.call("get_snapshot")
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


func _enemy_to_dictionary(enemy_state: Variant) -> Dictionary:
	if typeof(enemy_state) == TYPE_DICTIONARY:
		return (enemy_state as Dictionary).duplicate(true)
	if typeof(enemy_state) == TYPE_OBJECT and enemy_state != null and enemy_state.has_method("to_dictionary"):
		var value: Variant = enemy_state.call("to_dictionary")
		if typeof(value) == TYPE_DICTIONARY:
			return (value as Dictionary).duplicate(true)
	return {}


func _normalize_skill_configs(value: Variant) -> Array[Dictionary]:
	var raw_skills: Array = []
	if typeof(value) == TYPE_DICTIONARY:
		if not (value as Dictionary).is_empty():
			raw_skills.append((value as Dictionary).duplicate(true))
	elif typeof(value) == TYPE_ARRAY:
		raw_skills = (value as Array).duplicate(true)
	else:
		return []
	var normalized: Array[Dictionary] = []
	var seen_ids: Dictionary = {}
	for skill_value in raw_skills:
		if typeof(skill_value) != TYPE_DICTIONARY:
			return []
		var skill: Dictionary = (skill_value as Dictionary).duplicate(true)
		var skill_id := String(skill.get("id", ""))
		if skill_id.is_empty() or seen_ids.has(skill_id):
			return []
		seen_ids[skill_id] = true
		if not skill.has("behavior_type"):
			skill["behavior_type"] = "damage"
		if not skill.has("cast_priority"):
			skill["cast_priority"] = 20
		if not skill.has("slot_id"):
			skill["slot_id"] = "primary"
		if not _valid_runtime_skill(skill):
			return []
		normalized.append(skill)
	return normalized


func _normalize_active_legendary_rule_ids(value: Variant) -> Array[String]:
	var normalized: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return normalized
	var seen: Dictionary = {}
	for id_value in value as Array:
		if typeof(id_value) != TYPE_STRING:
			return []
		var rule_id := String(id_value)
		if rule_id.is_empty() or seen.has(rule_id):
			return []
		seen[rule_id] = true
		normalized.append(rule_id)
	return normalized


func _normalize_active_legendary_rules(
	value: Variant, active_rule_ids: Array[String]
) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	if typeof(value) != TYPE_ARRAY:
		return normalized
	var raw_rules: Array = value as Array
	if raw_rules.size() != active_rule_ids.size():
		return normalized
	for index in range(raw_rules.size()):
		var rule_value: Variant = raw_rules[index]
		if typeof(rule_value) != TYPE_DICTIONARY:
			return []
		var rule: Dictionary = (rule_value as Dictionary).duplicate(true)
		if String(rule.get("id", "")) != active_rule_ids[index]:
			return []
		normalized.append(rule)
	return normalized


func _valid_runtime_skill(skill: Dictionary) -> bool:
	var behavior_type := String(skill.get("behavior_type", ""))
	if (
		behavior_type not in [
			"damage",
			"self_stat_buff",
			"target_player_damage_taken_debuff",
		]
		or float(skill.get("cooldown_seconds", 0.0)) <= 0.0
		or not _is_integer_number(skill.get("cast_priority"))
	):
		return false
	if behavior_type == "damage":
		return (
			int(skill.get("hit_count", 0)) > 0
			and float(skill.get("damage_coefficient", -1.0)) >= 0.0
			and typeof(skill.get("can_crit")) == TYPE_BOOL
		)
	return (
		float(skill.get("duration_seconds", 0.0)) > 0.0
		and not String(skill.get("effect_stat_id", "")).is_empty()
		and String(skill.get("effect_operation", "")) in ["add", "multiply"]
		and float(skill.get("effect_value", 0.0)) > 0.0
		and String(skill.get("stacking_rule", "")) == "refresh"
	)


static func _skill_input_is_empty(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_DICTIONARY and (value as Dictionary).is_empty())
		or (typeof(value) == TYPE_ARRAY and (value as Array).is_empty())
	)


static func _is_integer_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and is_equal_approx(float(value), float(int(value)))
	)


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
