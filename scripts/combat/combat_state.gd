class_name CombatState
extends RefCounted

var simulation_time: float = 0.0
var player: Dictionary = {}
var enemy: Dictionary = {}
var skill: Dictionary = {}
var skills: Array[Dictionary] = []
var next_player_basic_attack_time: float = INF
var next_enemy_basic_attack_time: float = INF
var next_skill_ready_time: float = INF
var next_skill_ready_times: Dictionary = {}
var next_crit_heal_ready_time: float = 0.0
var active_statuses: Dictionary = {}
var active_player_effects: Dictionary = {}
var active_legendary_rule_ids: Array[String] = []
var event_sequence: int = 0
var events: Array = []
var metrics: Dictionary = {}
var battle_status: String = "not_started"
var processed_internal_events: int = 0
var seed: int = 0


func initialize(
	player_stats: Dictionary,
	profession_id: String,
	profession_level: int,
	enemy_snapshot: Dictionary,
	skill_configs: Array[Dictionary],
	legendary_rule_ids: Array[String],
	battle_seed: int
) -> void:
	simulation_time = 0.0
	player = _create_player_snapshot(player_stats, profession_id, profession_level)
	enemy = _create_enemy_snapshot(enemy_snapshot)
	skills = []
	skill = {}
	next_skill_ready_times = {}
	for skill_config in skill_configs:
		var detached_skill := skill_config.duplicate(true)
		var skill_id := String(detached_skill.get("id", ""))
		skills.append(detached_skill)
		next_skill_ready_times[skill_id] = 0.0
		if String(detached_skill.get("slot_id", "")) == "primary":
			skill = detached_skill.duplicate(true)
	next_player_basic_attack_time = INF
	next_enemy_basic_attack_time = INF
	next_skill_ready_time = 0.0 if not skills.is_empty() else INF
	next_crit_heal_ready_time = 0.0
	active_statuses = {}
	active_player_effects = {}
	active_legendary_rule_ids = legendary_rule_ids.duplicate()
	event_sequence = 0
	events = []
	metrics = {
		"player_effective_damage": 0.0,
		"enemy_effective_damage": 0.0,
		"player_basic_attack_count": 0,
		"enemy_basic_attack_count": 0,
		"skill_cast_count": 0,
		"skill_cast_counts_by_id": {},
		"critical_hit_count": 0,
		"crit_heal_trigger_count": 0,
		"crit_heal_effective_healing": 0.0,
		"damage_packet_count": 0,
	}
	battle_status = "running"
	processed_internal_events = 0
	seed = battle_seed


func next_event_sequence() -> int:
	event_sequence += 1
	return event_sequence


func get_events_as_dictionaries() -> Array[Dictionary]:
	return get_events_since(0)


func get_events_since(sequence_exclusive: int) -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	var start_index := clampi(sequence_exclusive, 0, events.size())
	for event_index in range(start_index, events.size()):
		copies.append(events[event_index].to_dictionary())
	return copies


static func _create_player_snapshot(
	stats: Dictionary, profession_id: String, profession_level: int
) -> Dictionary:
	var profession_parameters: Dictionary = {}
	var parameters_value: Variant = stats.get("profession_parameters", {})
	if typeof(parameters_value) == TYPE_DICTIONARY:
		profession_parameters = (parameters_value as Dictionary).duplicate(true)
	return {
		"unit_id": "player",
		"max_hp": maxf(0.0, float(stats.get("hp", 0.0))),
		"current_hp": maxf(0.0, float(stats.get("hp", 0.0))),
		"atk": maxf(0.0, float(stats.get("atk", 0.0))),
		"def": maxf(0.0, float(stats.get("def", 0.0))),
		"aps": maxf(0.0, float(stats.get("aps", 0.0))),
		"crit_rate": float(stats.get("crit_rate", 0.0)),
		"crit_damage_multiplier": maxf(
			0.0, float(stats.get("crit_damage_multiplier", 0.0))
		),
		"penetration": maxf(0.0, float(stats.get("penetration", 0.0))),
		"haste": maxf(0.0, float(stats.get("haste", 0.0))),
		"skill_damage_multiplier": maxf(
			0.0, float(stats.get("skill_damage_multiplier", 0.0))
		),
		"burn_damage_multiplier": maxf(
			0.0, float(stats.get("burn_damage_multiplier", 0.0))
		),
		"basic_attack_damage_multiplier": maxf(
			0.0, float(stats.get("basic_attack_damage_multiplier", 1.0))
		),
		"boss_damage_multiplier": maxf(
			0.0, float(stats.get("boss_damage_multiplier", 1.0))
		),
		"full_hp_damage_multiplier": maxf(
			0.0, float(stats.get("full_hp_damage_multiplier", 1.0))
		),
		"low_hp_damage_multiplier": maxf(
			0.0, float(stats.get("low_hp_damage_multiplier", 1.0))
		),
		"low_hp_damage_activation_ratio": maxf(
			0.0, float(stats.get("low_hp_damage_activation_ratio", 0.0))
		),
		"crit_heal_max_hp_ratio": maxf(
			0.0, float(stats.get("crit_heal_max_hp_ratio", 0.0))
		),
		"crit_heal_internal_cooldown_seconds": maxf(
			0.0,
			float(stats.get("crit_heal_internal_cooldown_seconds", 0.0))
		),
		"profession_parameters": profession_parameters,
		"profession_id": profession_id,
		"profession_level": profession_level,
	}


static func _create_enemy_snapshot(enemy_snapshot: Dictionary) -> Dictionary:
	var maximum_hp := maxf(0.0, float(enemy_snapshot.get("max_hp", 0.0)))
	var boss_mechanic: Dictionary = {}
	var boss_mechanic_value: Variant = enemy_snapshot.get("boss_mechanic", {})
	if typeof(boss_mechanic_value) == TYPE_DICTIONARY:
		boss_mechanic = (boss_mechanic_value as Dictionary).duplicate(true)
	return {
		"unit_id": String(enemy_snapshot.get("unit_id", "enemy")),
		"stage_number": int(enemy_snapshot.get("stage_number", 0)),
		"enemy_type_id": String(enemy_snapshot.get("enemy_type_id", "")),
		"enemy_display_name_zh": String(
			enemy_snapshot.get("enemy_display_name_zh", "")
		),
		"boss_mechanic_id": String(
			enemy_snapshot.get("boss_mechanic_id", "")
		),
		"boss_mechanic": boss_mechanic,
		"max_hp": maximum_hp,
		"current_hp": clampf(
			float(enemy_snapshot.get("current_hp", maximum_hp)), 0.0, maximum_hp
		),
		"atk": maxf(0.0, float(enemy_snapshot.get("atk", 0.0))),
		"def": maxf(0.0, float(enemy_snapshot.get("def", 0.0))),
		"aps": maxf(0.0, float(enemy_snapshot.get("aps", 0.0))),
	}
