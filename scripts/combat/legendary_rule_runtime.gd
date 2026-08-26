class_name LegendaryRuleRuntime
extends RefCounted

const BURN_CAN_CRIT := "burn_can_crit"
const CRIT_EXTRA_COOLDOWN_REDUCTION := "crit_extra_cooldown_reduction"
const BASIC_ATTACK_FOLLOW_UP := "basic_attack_follow_up"
const LOW_HP_CRIT_DAMAGE := "low_hp_crit_damage"
const SKILL_EMPOWERS_BASIC_ATTACK := "skill_empowers_basic_attack"
const BOSS_OPENING_DAMAGE := "boss_opening_damage"
const BASIC_ATTACKS_EMPOWER_SKILL := "basic_attacks_empower_skill"
const BURN_EXPIRATION_EXPLOSION := "burn_expiration_explosion"

const RULE_IDS := [
	BURN_CAN_CRIT,
	CRIT_EXTRA_COOLDOWN_REDUCTION,
	BASIC_ATTACK_FOLLOW_UP,
	LOW_HP_CRIT_DAMAGE,
	SKILL_EMPOWERS_BASIC_ATTACK,
	BOSS_OPENING_DAMAGE,
	BASIC_ATTACKS_EMPOWER_SKILL,
	BURN_EXPIRATION_EXPLOSION,
]

var _active_rule_ids: Array[String] = []
var _rules_by_id: Dictionary = {}
var _time_epsilon := 0.0
var _valid := false

var _next_crit_cooldown_reduction_ready_at := 0.0
var _crit_cooldown_reduction_trigger_count := 0
var _empowered_basic_attack_armed := false
var _scheduled_basic_attack_count := 0
var _empowered_skill_armed := false


func _init(
	active_rule_ids: Array[String],
	active_rule_definitions: Array[Dictionary],
	time_epsilon: float
) -> void:
	_active_rule_ids = active_rule_ids.duplicate()
	_time_epsilon = time_epsilon
	if _time_epsilon <= 0.0 or active_rule_definitions.size() != _active_rule_ids.size():
		return
	for index in range(_active_rule_ids.size()):
		var rule_id := _active_rule_ids[index]
		var definition := active_rule_definitions[index].duplicate(true)
		if (
			rule_id.is_empty()
			or rule_id not in RULE_IDS
			or _rules_by_id.has(rule_id)
			or String(definition.get("id", "")) != rule_id
			or not _valid_definition(rule_id, definition)
		):
			_rules_by_id.clear()
			return
		_rules_by_id[rule_id] = definition
	_valid = true


func is_valid() -> bool:
	return _valid


func has_rule(rule_id: String) -> bool:
	return _valid and _rules_by_id.has(rule_id)


func burn_can_crit() -> bool:
	return has_rule(BURN_CAN_CRIT)


func burn_expiration_explosion_ratio() -> float:
	return _parameter(
		BURN_EXPIRATION_EXPLOSION, "remaining_burn_damage_ratio", 0.0
	)


func follow_up_config() -> Dictionary:
	if not has_rule(BASIC_ATTACK_FOLLOW_UP):
		return {}
	return {
		"trigger_chance": _parameter(BASIC_ATTACK_FOLLOW_UP, "trigger_chance", 0.0),
		"attack_coefficient": _parameter(
			BASIC_ATTACK_FOLLOW_UP, "attack_coefficient", 0.0
		),
	}


func critical_damage_multiplier(
	base_multiplier: float, current_hp: float, maximum_hp: float
) -> float:
	if not has_rule(LOW_HP_CRIT_DAMAGE) or maximum_hp <= 0.0:
		return base_multiplier
	var activation_ratio := _parameter(
		LOW_HP_CRIT_DAMAGE, "activation_hp_ratio", 0.0
	)
	if current_hp / maximum_hp >= activation_ratio:
		return base_multiplier
	return base_multiplier + _parameter(
		LOW_HP_CRIT_DAMAGE, "crit_damage_bonus", 0.0
	)


func boss_opening_damage_multiplier(
	is_boss: bool, simulation_time: float
) -> float:
	if not is_boss or not has_rule(BOSS_OPENING_DAMAGE):
		return 1.0
	if simulation_time >= _parameter(BOSS_OPENING_DAMAGE, "duration_seconds", 0.0):
		return 1.0
	return 1.0 + _parameter(BOSS_OPENING_DAMAGE, "damage_bonus", 0.0)


func on_skill_cast_started(is_damaging_skill: bool) -> Dictionary:
	var multiplier := 1.0
	var consumed := false
	if (
		is_damaging_skill
		and has_rule(BASIC_ATTACKS_EMPOWER_SKILL)
		and _empowered_skill_armed
	):
		multiplier += _parameter(
			BASIC_ATTACKS_EMPOWER_SKILL, "skill_damage_bonus", 0.0
		)
		_empowered_skill_armed = false
		consumed = true
	return {
		"damage_multiplier": multiplier,
		"empowered_skill_consumed": consumed,
	}


func on_skill_cast_completed() -> Dictionary:
	if not has_rule(SKILL_EMPOWERS_BASIC_ATTACK):
		return {}
	var was_armed := _empowered_basic_attack_armed
	_empowered_basic_attack_armed = true
	return {
		"basic_attack_armed": true,
		"newly_armed": not was_armed,
	}


func scheduled_basic_attack_damage_multiplier() -> float:
	if not _empowered_basic_attack_armed:
		return 1.0
	return 1.0 + _parameter(
		SKILL_EMPOWERS_BASIC_ATTACK, "basic_attack_damage_bonus", 0.0
	)


func on_scheduled_basic_attack_resolved() -> Dictionary:
	var consumed_basic_empowerment := _empowered_basic_attack_armed
	_empowered_basic_attack_armed = false
	var armed_skill := false
	if has_rule(BASIC_ATTACKS_EMPOWER_SKILL) and not _empowered_skill_armed:
		_scheduled_basic_attack_count += 1
		var required_attacks := int(
			_parameter(
				BASIC_ATTACKS_EMPOWER_SKILL, "required_basic_attacks", 0.0
			)
		)
		if _scheduled_basic_attack_count >= required_attacks:
			_scheduled_basic_attack_count = 0
			_empowered_skill_armed = true
			armed_skill = true
	return {
		"basic_attack_empowerment_consumed": consumed_basic_empowerment,
		"scheduled_basic_attack_count": _scheduled_basic_attack_count,
		"empowered_skill_armed": _empowered_skill_armed,
		"empowered_skill_newly_armed": armed_skill,
	}


func on_player_critical_damage_packet_resolved(
	current_time: float, next_ready_times: Dictionary
) -> Dictionary:
	if not has_rule(CRIT_EXTRA_COOLDOWN_REDUCTION):
		return {}
	if current_time + _time_epsilon < _next_crit_cooldown_reduction_ready_at:
		return {}
	var reduction_seconds := _parameter(
		CRIT_EXTRA_COOLDOWN_REDUCTION, "cooldown_reduction_seconds", 0.0
	)
	var earliest_ready_at := current_time + _time_epsilon
	var updated_times := next_ready_times.duplicate(true)
	var changed_skill_ids: Array[String] = []
	var skill_ids: Array[String] = []
	for skill_id_value in updated_times:
		skill_ids.append(String(skill_id_value))
	skill_ids.sort()
	for skill_id in skill_ids:
		var ready_at := float(updated_times.get(skill_id, INF))
		if not is_finite(ready_at):
			continue
		var reduced_ready_at := maxf(earliest_ready_at, ready_at - reduction_seconds)
		if reduced_ready_at < ready_at:
			updated_times[skill_id] = reduced_ready_at
			changed_skill_ids.append(skill_id)
	_next_crit_cooldown_reduction_ready_at = current_time + _parameter(
		CRIT_EXTRA_COOLDOWN_REDUCTION,
		"trigger_internal_cooldown_seconds",
		0.0,
	)
	_crit_cooldown_reduction_trigger_count += 1
	return {
		"action": "legendary_crit_cooldown_reduction_triggered",
		"rule_id": CRIT_EXTRA_COOLDOWN_REDUCTION,
		"cooldown_reduction_seconds": reduction_seconds,
		"trigger_count": _crit_cooldown_reduction_trigger_count,
		"next_trigger_ready_at": _next_crit_cooldown_reduction_ready_at,
		"changed_skill_ids": changed_skill_ids,
		"next_ready_times": updated_times,
	}


func get_snapshot() -> Dictionary:
	return {
		"active_rule_ids": _active_rule_ids.duplicate(),
		"next_crit_cooldown_reduction_ready_at": (
			_next_crit_cooldown_reduction_ready_at
		),
		"crit_cooldown_reduction_trigger_count": (
			_crit_cooldown_reduction_trigger_count
		),
		"empowered_basic_attack_armed": _empowered_basic_attack_armed,
		"scheduled_basic_attack_count": _scheduled_basic_attack_count,
		"empowered_skill_armed": _empowered_skill_armed,
	}


func _parameter(
	rule_id: String, parameter_id: String, fallback: float
) -> float:
	var definition_value: Variant = _rules_by_id.get(rule_id)
	if typeof(definition_value) != TYPE_DICTIONARY:
		return fallback
	return float((definition_value as Dictionary).get(parameter_id, fallback))


static func _valid_definition(rule_id: String, definition: Dictionary) -> bool:
	match rule_id:
		BURN_CAN_CRIT:
			return true
		CRIT_EXTRA_COOLDOWN_REDUCTION:
			return (
				_positive_number(definition.get("cooldown_reduction_seconds"))
				and _positive_number(
					definition.get("trigger_internal_cooldown_seconds")
				)
			)
		BASIC_ATTACK_FOLLOW_UP:
			return (
				_ratio(definition.get("trigger_chance"))
				and _positive_number(definition.get("attack_coefficient"))
			)
		LOW_HP_CRIT_DAMAGE:
			return (
				_ratio(definition.get("activation_hp_ratio"))
				and _positive_number(definition.get("crit_damage_bonus"))
			)
		SKILL_EMPOWERS_BASIC_ATTACK:
			return _positive_number(definition.get("basic_attack_damage_bonus"))
		BOSS_OPENING_DAMAGE:
			return (
				_positive_number(definition.get("duration_seconds"))
				and _positive_number(definition.get("damage_bonus"))
			)
		BASIC_ATTACKS_EMPOWER_SKILL:
			return (
				_positive_integer(definition.get("required_basic_attacks"))
				and _positive_number(definition.get("skill_damage_bonus"))
			)
		BURN_EXPIRATION_EXPLOSION:
			return _positive_number(
				definition.get("remaining_burn_damage_ratio")
			)
	return false


static func _positive_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and float(value) > 0.0
	)


static func _positive_integer(value: Variant) -> bool:
	return (
		_positive_number(value)
		and is_equal_approx(float(value), float(int(value)))
	)


static func _ratio(value: Variant) -> bool:
	return _positive_number(value) and float(value) <= 1.0
