class_name StatCalculator
extends RefCounted


static func calculate(
	state: CharacterState, core_stats_config: Dictionary, professions_config: Dictionary
) -> Dictionary:
	var initial_stats: Dictionary = core_stats_config.get("initial_stats", {})
	var stats := {
		"hp": state.foundation_hp,
		"atk": state.foundation_atk,
		"def": state.foundation_def,
		"aps": float(initial_stats.get("aps", 0.0)),
		"crit_rate": float(initial_stats.get("crit_rate", 0.0)),
		"crit_damage_multiplier": float(
			initial_stats.get("crit_damage_multiplier", 0.0)
		),
		"penetration": float(initial_stats.get("penetration", 0.0)),
		"haste": float(initial_stats.get("haste", 0.0)),
		"skill_damage_multiplier": float(
			initial_stats.get("skill_damage_multiplier", 0.0)
		),
		"burn_damage_multiplier": float(initial_stats.get("burn_damage_multiplier", 0.0)),
		"profession_parameters": {},
	}
	if state.profession_id.is_empty():
		return stats
	var profession := _find_profession(state.profession_id, professions_config)
	if profession.is_empty():
		return {}
	for modifier_value in profession.get("base_modifiers", []):
		if typeof(modifier_value) == TYPE_DICTIONARY:
			_apply_modifier(stats, modifier_value)
	var parameters: Dictionary = (profession.get("parameters", {}) as Dictionary).duplicate(true)
	for milestone_value in profession.get("milestones", []):
		if typeof(milestone_value) != TYPE_DICTIONARY:
			continue
		var milestone: Dictionary = milestone_value
		if state.profession_level < int(milestone.get("level", 0)):
			continue
		for modifier_value in milestone.get("modifiers", []):
			if typeof(modifier_value) == TYPE_DICTIONARY:
				_apply_modifier(stats, modifier_value)
		var milestone_parameters: Dictionary = milestone.get("parameters", {})
		for parameter_id in milestone_parameters:
			parameters[parameter_id] = milestone_parameters[parameter_id]
	stats["profession_parameters"] = parameters
	return stats


static func _find_profession(profession_id: String, professions_config: Dictionary) -> Dictionary:
	for profession_value in professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		var profession: Dictionary = profession_value
		if String(profession.get("id", "")) == profession_id:
			return profession
	return {}


static func _apply_modifier(stats: Dictionary, modifier: Dictionary) -> void:
	var stat_id := String(modifier.get("stat", ""))
	if not stats.has(stat_id):
		return
	var value := float(modifier.get("value", 0.0))
	match String(modifier.get("operation", "")):
		"add":
			stats[stat_id] = float(stats[stat_id]) + value
		"multiply":
			stats[stat_id] = float(stats[stat_id]) * value
