class_name ProgressionMath
extends RefCounted

var _rules: Dictionary


func _init(progression_config: Dictionary) -> void:
	_rules = progression_config.duplicate(true)


func exp_to_next_level(level: int, global_layer: int) -> int:
	var level_rules: Dictionary = _rules.get("character_level", {})
	var state_defaults: Dictionary = _rules.get("state_defaults", {})
	var minimum_level := int(level_rules.get("minimum", 0))
	var maximum_level := int(level_rules.get("maximum", 0))
	var minimum_global_layer := int(state_defaults.get("global_layer", 0))
	if level < minimum_level or level >= maximum_level or global_layer < minimum_global_layer:
		return 0
	var base_exp := floori(
		float(level_rules.get("base_exp", 0.0))
		* pow(float(level), float(level_rules.get("exponent", 0.0)))
	)
	var layer_multiplier := pow(
		float(level_rules.get("layer_multiplier_base", 0.0)),
		float(global_layer - minimum_global_layer)
	)
	return floori(float(base_exp) * layer_multiplier)


func profession_exp_to_next(level: int) -> int:
	var level_rules: Dictionary = _rules.get("profession_level", {})
	var minimum_level := int(level_rules.get("minimum", 0))
	var maximum_level := int(level_rules.get("alpha_maximum", 0))
	if level < minimum_level or level >= maximum_level:
		return 0
	return floori(
		float(level_rules.get("base_exp", 0.0))
		* pow(float(level), float(level_rules.get("exponent", 0.0)))
	)


func cultivation_required(minor_layer: int) -> int:
	var cultivation_rules: Dictionary = _rules.get("cultivation", {})
	var rules: Dictionary = cultivation_rules.get("minor_breakthrough", {})
	var minimum_layer := int(rules.get("minimum_source_layer", 0))
	var maximum_layer := int(rules.get("maximum_source_layer", 0))
	if minor_layer < minimum_layer or minor_layer > maximum_layer:
		return 0
	var requirement := (
		float(rules.get("base_required", 0.0))
		* pow(float(rules.get("growth", 0.0)), float(minor_layer - minimum_layer))
	)
	return roundi(requirement)


func major_breakthrough_cultivation(major_realm: String) -> int:
	var requirement := major_breakthrough_requirement(major_realm)
	if requirement.is_empty():
		return -1
	return int(requirement.get("cultivation_required", -1))


func major_breakthrough_requirement(source_major_realm_id: String) -> Dictionary:
	var cultivation_rules: Dictionary = _rules.get("cultivation", {})
	var requirements: Dictionary = cultivation_rules.get("major_breakthrough", {})
	var requirement_value: Variant = requirements.get(source_major_realm_id, {})
	if typeof(requirement_value) != TYPE_DICTIONARY:
		return {}
	return (requirement_value as Dictionary).duplicate(true)


func cumulative_character_exp(global_layer: int) -> int:
	var level_rules: Dictionary = _rules.get("character_level", {})
	var minimum_level := int(level_rules.get("minimum", 0))
	var maximum_level := int(level_rules.get("maximum", 0))
	var total := 0
	for level in range(minimum_level, maximum_level):
		total += exp_to_next_level(level, global_layer)
	return total


func cumulative_profession_exp() -> int:
	var level_rules: Dictionary = _rules.get("profession_level", {})
	var minimum_level := int(level_rules.get("minimum", 0))
	var maximum_level := int(level_rules.get("alpha_maximum", 0))
	var total := 0
	for level in range(minimum_level, maximum_level):
		total += profession_exp_to_next(level)
	return total
