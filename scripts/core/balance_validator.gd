class_name BalanceValidator
extends RefCounted

const SUPPORTED_SCHEMA_VERSION := 1
const SUPPORTED_STAT_IDS := {
	"hp": true,
	"atk": true,
	"def": true,
	"aps": true,
	"crit_rate": true,
	"crit_damage_multiplier": true,
	"penetration": true,
	"haste": true,
	"skill_damage_multiplier": true,
	"burn_damage_multiplier": true,
}
const SUPPORTED_MODIFIER_OPERATIONS := {"add": true, "multiply": true}
const SUPPORTED_AFFIX_VALUE_KINDS := {"flat": true, "ratio": true, "max_hp_ratio": true}
const SUPPORTED_RESOURCE_KINDS := {
	"equipment_material": true,
	"progression_material": true,
	"cultivation_herb": true,
	"cultivation_pill": true,
}
const M11_TECHNIQUE_EFFECT_IDS := {
	"hp_percent": true,
	"defense_percent": true,
	"skill_damage": true,
	"profession_exp_gain": true,
	"penetration_flat": true,
	"crit_heal_max_hp_ratio": true,
	"haste": true,
}
const SUPPORTED_ROUNDING_MODES := {"ceil": true, "floor": true, "round": true}
const REQUIRED_COMBAT_PRIORITY_ORDER := [
	"boss_mechanic",
	"player_effect",
	"status_tick",
	"player_skill",
	"player_basic_attack",
	"enemy_basic_attack",
	"status_expire",
]
const REQUIRED_COMBAT_PRIORITY_IDS := {
	"boss_mechanic": true,
	"player_effect": true,
	"status_tick": true,
	"player_skill": true,
	"player_basic_attack": true,
	"enemy_basic_attack": true,
	"status_expire": true,
}
const SUPPORTED_SKILL_BEHAVIOR_TYPES := {
	"damage": true,
	"self_stat_buff": true,
	"target_player_damage_taken_debuff": true,
}
const SUPPORTED_SKILL_SLOTS := {"primary": true, "secondary": true}
const SUPPORTED_SKILL_EFFECT_OPERATIONS := {"add": true, "multiply": true}
const SUPPORTED_BOSS_MECHANIC_TYPES := {
	"periodic_atk_stack": true,
	"periodic_max_hp_regeneration": true,
	"timed_defense_overload": true,
	"post_critical_defense_stack": true,
	"periodic_damage_reduction_window": true,
}


static func validate_all(configs: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	_validate_versions(configs, errors)
	var core_stats := _as_dictionary(configs.get("core_stats", {}))
	var progression := _as_dictionary(configs.get("progression", {}))
	var resources := _as_dictionary(configs.get("resources", {}))
	var stages := _as_dictionary(configs.get("stages", {}))
	var boss_mechanics := _as_dictionary(configs.get("boss_mechanics", {}))
	var equipment_slots := _as_dictionary(configs.get("equipment_slots", {}))
	var equipment := _as_dictionary(configs.get("equipment", {}))
	var affixes := _as_dictionary(configs.get("affixes", {}))
	var professions := _as_dictionary(configs.get("professions", {}))
	var loot := _as_dictionary(configs.get("loot", {}))
	var reward_policy := _as_dictionary(configs.get("reward_policy", {}))
	var combat_runtime := _as_dictionary(configs.get("combat_runtime", {}))
	var skills := _as_dictionary(configs.get("skills", {}))
	var session_runtime := _as_dictionary(configs.get("session_runtime", {}))
	var offline := _as_dictionary(configs.get("offline", {}))
	var equipment_evaluation := _as_dictionary(
		configs.get("equipment_evaluation", {})
	)
	var cultivation_domain := _as_dictionary(
		configs.get("cultivation_domain", {})
	)
	var alchemy := _as_dictionary(configs.get("alchemy", {}))
	var resource_ids := _validate_resources(resources, errors)
	var boss_mechanic_ids := _validate_boss_mechanics(boss_mechanics, errors)
	_validate_core_stats(core_stats, errors)
	_validate_progression(progression, resource_ids, errors)
	_validate_stages(stages, resource_ids, errors)
	_validate_equipment_slots(equipment_slots, errors)
	_validate_equipment(equipment, errors)
	_validate_affixes(affixes, errors)
	_validate_professions(professions, progression, errors)
	_validate_loot(loot, errors)
	_validate_reward_policy(reward_policy, errors)
	_validate_combat_runtime(combat_runtime, errors)
	_validate_skills(skills, professions, errors)
	_validate_session_runtime(session_runtime, errors)
	_validate_offline(offline, errors)
	_validate_equipment_evaluation(equipment_evaluation, errors)
	_validate_m11_configs(
		cultivation_domain,
		alchemy,
		progression,
		resources,
		affixes,
		resource_ids,
		errors,
	)
	_validate_cross_config(
		stages,
		equipment,
		affixes,
		loot,
		progression,
		resource_ids,
		boss_mechanic_ids,
		errors
	)
	return errors


static func is_supported_boss_mechanic_type(mechanic_type: String) -> bool:
	return SUPPORTED_BOSS_MECHANIC_TYPES.has(mechanic_type)


static func validate_boss_mechanic(mechanic: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	_validate_boss_mechanics({"mechanics": [mechanic.duplicate(true)]}, errors)
	return errors


static func validate_runtime_configs(
	combat_runtime: Dictionary, session_runtime: Dictionary
) -> Array[String]:
	var errors: Array[String] = []
	_validate_versions(
		{
			"combat_runtime": combat_runtime,
			"session_runtime": session_runtime,
		},
		errors
	)
	_validate_combat_runtime(combat_runtime, errors)
	_validate_session_runtime(session_runtime, errors)
	return errors


static func _validate_versions(configs: Dictionary, errors: Array[String]) -> void:
	var shared_balance_version := ""
	for config_id_value in configs:
		var config_id := String(config_id_value)
		var config_value: Variant = configs[config_id_value]
		if typeof(config_value) != TYPE_DICTIONARY:
			errors.append("%s: root value must be an object" % config_id)
			continue
		var config: Dictionary = config_value
		if not _is_integer_value(config.get("schema_version")):
			errors.append("%s.schema_version: expected an integer" % config_id)
		elif int(config["schema_version"]) != SUPPORTED_SCHEMA_VERSION:
			errors.append(
				"%s.schema_version: unsupported version %s; expected %d"
				% [config_id, config["schema_version"], SUPPORTED_SCHEMA_VERSION]
			)
		var balance_version_value: Variant = config.get("balance_version")
		if typeof(balance_version_value) != TYPE_STRING or String(balance_version_value).is_empty():
			errors.append("%s.balance_version: expected a non-empty string" % config_id)
			continue
		var balance_version := String(balance_version_value)
		if shared_balance_version.is_empty():
			shared_balance_version = balance_version
		elif balance_version != shared_balance_version:
			errors.append(
				"%s.balance_version: expected shared version %s, got %s"
				% [config_id, shared_balance_version, balance_version]
			)


static func _validate_core_stats(config: Dictionary, errors: Array[String]) -> void:
	_require_dictionary(config, "initial_stats", "core_stats", errors)
	_require_dictionary(config, "foundation_growth_per_level", "core_stats", errors)
	_require_dictionary(config, "combat", "core_stats", errors)
	var initial_stats := _as_dictionary(config.get("initial_stats", {}))
	for stat_id in SUPPORTED_STAT_IDS:
		_require_non_negative_number(initial_stats, stat_id, "core_stats.initial_stats", errors)
	_require_ratio(initial_stats, "crit_rate", "core_stats.initial_stats", errors)
	var foundation_growth := _as_dictionary(config.get("foundation_growth_per_level", {}))
	for stat_id in ["hp", "atk", "def"]:
		_require_non_negative_number(
			foundation_growth, stat_id, "core_stats.foundation_growth_per_level", errors
		)
	var combat := _as_dictionary(config.get("combat", {}))
	_require_non_negative_number(combat, "normal_attack_coefficient", "core_stats.combat", errors)
	_require_positive_number(combat, "defense_constant", "core_stats.combat", errors)
	_require_dictionary(combat, "caps", "core_stats.combat", errors)
	_require_dictionary(combat, "battle_power", "core_stats.combat", errors)
	var caps := _as_dictionary(combat.get("caps", {}))
	for cap_id in ["crit_rate", "damage_reduction", "haste"]:
		_require_ratio(caps, cap_id, "core_stats.combat.caps", errors)
	if (
		_is_number(caps.get("damage_reduction"))
		and float(caps["damage_reduction"]) >= 1.0
	):
		errors.append("core_stats.combat.caps.damage_reduction: must be less than 1")
	_require_positive_number(caps, "aps", "core_stats.combat.caps", errors)
	var battle_power := _as_dictionary(combat.get("battle_power", {}))
	_require_positive_number(
		battle_power, "penetration_scale", "core_stats.combat.battle_power", errors
	)
	for key in ["offense_weight", "ehp_weight"]:
		_require_non_negative_number(battle_power, key, "core_stats.combat.battle_power", errors)


static func _validate_resources(
	config: Dictionary, errors: Array[String]
) -> Dictionary:
	var resource_ids := _validate_id_array(
		config.get("resources"), "resources.resources", errors
	)
	var resources_value: Variant = config.get("resources")
	if typeof(resources_value) != TYPE_ARRAY:
		return resource_ids
	var resources: Array = resources_value
	for index in range(resources.size()):
		var resource_value: Variant = resources[index]
		if typeof(resource_value) != TYPE_DICTIONARY:
			continue
		var resource: Dictionary = resource_value
		var path := "resources.resources[%d]" % index
		_require_non_empty_string(resource, "display_name_zh", path, errors)
		_require_non_empty_string(resource, "kind", path, errors)
		var kind := String(resource.get("kind", ""))
		if not kind.is_empty() and not SUPPORTED_RESOURCE_KINDS.has(kind):
			errors.append("%s.kind: unsupported resource kind '%s'" % [path, kind])
	return resource_ids


static func _validate_boss_mechanics(
	config: Dictionary, errors: Array[String]
) -> Dictionary:
	var mechanic_ids := _validate_id_array(
		config.get("mechanics"), "boss_mechanics.mechanics", errors
	)
	var mechanics_value: Variant = config.get("mechanics")
	if typeof(mechanics_value) != TYPE_ARRAY:
		return mechanic_ids
	var mechanics: Array = mechanics_value
	for index in range(mechanics.size()):
		var mechanic_value: Variant = mechanics[index]
		if typeof(mechanic_value) != TYPE_DICTIONARY:
			continue
		var mechanic: Dictionary = mechanic_value
		var path := "boss_mechanics.mechanics[%d]" % index
		for key in ["type", "display_name_zh", "description_zh"]:
			_require_non_empty_string(mechanic, key, path, errors)
		var mechanic_type := String(mechanic.get("type", ""))
		if not mechanic_type.is_empty() and not is_supported_boss_mechanic_type(
			mechanic_type
		):
			errors.append(
				"%s.type: unsupported Boss mechanic type '%s'"
				% [path, mechanic_type]
			)
			continue
		match mechanic_type:
			"periodic_atk_stack":
				_require_positive_finite_number(
					mechanic, "interval_seconds", path, errors
				)
				_require_non_negative_finite_number(
					mechanic, "attack_per_stack_ratio", path, errors
				)
			"periodic_max_hp_regeneration":
				_require_positive_finite_number(
					mechanic, "interval_seconds", path, errors
				)
				_require_finite_ratio(
					mechanic, "max_hp_heal_ratio", path, errors
				)
			"timed_defense_overload":
				_require_positive_finite_number(
					mechanic, "fortified_duration_seconds", path, errors
				)
				_require_positive_finite_number(
					mechanic, "fortified_defense_multiplier", path, errors
				)
				_require_non_negative_finite_number(
					mechanic,
					"overload_incoming_damage_multiplier",
					path,
					errors
				)
			"post_critical_defense_stack":
				_require_non_negative_finite_number(
					mechanic, "defense_per_stack_ratio", path, errors
				)
				_require_finite_integer_at_least(
					mechanic, "max_stacks", path, 1, errors
				)
				_require_positive_finite_number(
					mechanic, "duration_seconds", path, errors
				)
			"periodic_damage_reduction_window":
				_require_positive_finite_number(
					mechanic, "cycle_seconds", path, errors
				)
				_require_positive_finite_number(
					mechanic, "active_duration_seconds", path, errors
				)
				_require_finite_ratio(
					mechanic, "incoming_damage_multiplier", path, errors
				)
				if (
					_is_finite_number(mechanic.get("cycle_seconds"))
					and _is_finite_number(
						mechanic.get("active_duration_seconds")
					)
					and float(mechanic["active_duration_seconds"])
					>= float(mechanic["cycle_seconds"])
				):
					errors.append(
						"%s.active_duration_seconds: must be less than cycle_seconds"
						% path
					)
	return mechanic_ids


static func _validate_progression(
	config: Dictionary, resource_ids: Dictionary, errors: Array[String]
) -> void:
	_require_dictionary(config, "state_defaults", "progression", errors)
	_require_dictionary(config, "character_level", "progression", errors)
	_require_dictionary(config, "profession_level", "progression", errors)
	_require_dictionary(config, "cultivation", "progression", errors)
	var state_defaults := _as_dictionary(config.get("state_defaults", {}))
	for key in ["global_layer", "minor_layer"]:
		_require_integer_at_least(state_defaults, key, "progression.state_defaults", 1, errors)
	var character_level := _as_dictionary(config.get("character_level", {}))
	_require_integer_at_least(character_level, "minimum", "progression.character_level", 1, errors)
	_require_integer_at_least(character_level, "maximum", "progression.character_level", 1, errors)
	_validate_minimum_not_above_maximum(
		character_level, "minimum", "maximum", "progression.character_level", errors
	)
	for key in ["base_exp", "exponent", "layer_multiplier_base"]:
		_require_positive_number(character_level, key, "progression.character_level", errors)
	_require_ratio(
		character_level,
		"overflow_exp_to_cultivation_rate",
		"progression.character_level",
		errors
	)
	var profession_level := _as_dictionary(config.get("profession_level", {}))
	_require_integer_at_least(profession_level, "minimum", "progression.profession_level", 1, errors)
	_require_integer_at_least(
		profession_level, "alpha_maximum", "progression.profession_level", 1, errors
	)
	_validate_minimum_not_above_maximum(
		profession_level, "minimum", "alpha_maximum", "progression.profession_level", errors
	)
	for key in ["base_exp", "exponent"]:
		_require_positive_number(profession_level, key, "progression.profession_level", errors)
	var cultivation := _as_dictionary(config.get("cultivation", {}))
	_require_integer_at_least(cultivation, "minor_layer_count", "progression.cultivation", 1, errors)
	var minor_layer_count := int(cultivation.get("minor_layer_count", 0))
	if (
		_is_integer_value(state_defaults.get("minor_layer"))
		and minor_layer_count > 0
		and int(state_defaults["minor_layer"]) > minor_layer_count
	):
		errors.append(
			"progression.state_defaults.minor_layer: expected a value from 1 to %d"
			% minor_layer_count
		)
	_require_dictionary(cultivation, "minor_breakthrough", "progression.cultivation", errors)
	_require_dictionary(cultivation, "major_breakthrough", "progression.cultivation", errors)
	var minor_breakthrough := _as_dictionary(cultivation.get("minor_breakthrough", {}))
	for key in ["minimum_source_layer", "maximum_source_layer"]:
		_require_integer_at_least(
			minor_breakthrough, key, "progression.cultivation.minor_breakthrough", 1, errors
		)
	_validate_minimum_not_above_maximum(
		minor_breakthrough,
		"minimum_source_layer",
		"maximum_source_layer",
		"progression.cultivation.minor_breakthrough",
		errors
	)
	for key in ["minimum_source_layer", "maximum_source_layer"]:
		if (
			_is_integer_value(minor_breakthrough.get(key))
			and minor_layer_count > 0
			and int(minor_breakthrough[key]) >= minor_layer_count
		):
			errors.append(
				"progression.cultivation.minor_breakthrough.%s: source layer must be less than minor_layer_count %d"
				% [key, minor_layer_count]
			)
	for key in ["base_required", "growth"]:
		_require_positive_number(
			minor_breakthrough, key, "progression.cultivation.minor_breakthrough", errors
		)
	var realm_ids := _validate_id_array(
		config.get("major_realms"), "progression.major_realms", errors
	)
	var realms_value: Variant = config.get("major_realms")
	var realms: Array = realms_value if typeof(realms_value) == TYPE_ARRAY else []
	var realm_index_by_id: Dictionary = {}
	for index in range(realms.size()):
		var realm_value: Variant = realms[index]
		if typeof(realm_value) != TYPE_DICTIONARY:
			continue
		var realm: Dictionary = realm_value
		var path := "progression.major_realms[%d]" % index
		_require_non_empty_string(realm, "display_name_zh", path, errors)
		var realm_id := String(realm.get("id", ""))
		if not realm_id.is_empty() and not realm_index_by_id.has(realm_id):
			realm_index_by_id[realm_id] = index
	_validate_id_array(config.get("feature_unlocks"), "progression.feature_unlocks", errors)
	var feature_unlocks_value: Variant = config.get("feature_unlocks")
	if typeof(feature_unlocks_value) == TYPE_ARRAY:
		var minimum_global_layer := int(state_defaults.get("global_layer", 0))
		var initial_minor_layer := int(state_defaults.get("minor_layer", 0))
		var maximum_global_layer := (
			minimum_global_layer
			+ realms.size() * minor_layer_count
			- initial_minor_layer
		)
		var feature_unlocks: Array = feature_unlocks_value
		for index in range(feature_unlocks.size()):
			var feature_value: Variant = feature_unlocks[index]
			if typeof(feature_value) != TYPE_DICTIONARY:
				continue
			var feature: Dictionary = feature_value
			var path := "progression.feature_unlocks[%d]" % index
			_require_integer_at_least(
				feature,
				"minimum_global_layer",
				path,
				minimum_global_layer,
				errors
			)
			if (
				_is_integer_value(feature.get("minimum_global_layer"))
				and maximum_global_layer >= minimum_global_layer
				and int(feature["minimum_global_layer"]) > maximum_global_layer
			):
				errors.append(
					"%s.minimum_global_layer: expected a value of at most %d"
					% [path, maximum_global_layer]
				)
	var major_breakthrough := _as_dictionary(cultivation.get("major_breakthrough", {}))
	for source_realm_value in major_breakthrough:
		var source_realm_id := String(source_realm_value)
		var path := "progression.cultivation.major_breakthrough.%s" % source_realm_id
		var requirement_value: Variant = major_breakthrough[source_realm_value]
		if not realm_ids.has(source_realm_id):
			errors.append("%s: unknown source major realm" % path)
		if typeof(requirement_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var requirement: Dictionary = requirement_value
		_require_non_empty_string(requirement, "target_major_realm_id", path, errors)
		_require_integer_at_least(requirement, "cultivation_required", path, 1, errors)
		_validate_material_array(
			requirement.get("required_materials"),
			path + ".required_materials",
			resource_ids,
			errors
		)
		if not realm_index_by_id.has(source_realm_id):
			continue
		var source_realm_index := int(realm_index_by_id[source_realm_id])
		if source_realm_index == realms.size() - 1:
			errors.append("%s: final major realm must not define a breakthrough" % path)
			continue
		var target_realm_id := String(requirement.get("target_major_realm_id", ""))
		if target_realm_id.is_empty():
			continue
		if not realm_ids.has(target_realm_id):
			errors.append("%s.target_major_realm_id: unknown major realm '%s'" % [path, target_realm_id])
			continue
		var expected_target_value: Variant = realms[source_realm_index + 1]
		if typeof(expected_target_value) != TYPE_DICTIONARY:
			continue
		var expected_target: Dictionary = expected_target_value
		var expected_target_id := String(expected_target.get("id", ""))
		if target_realm_id != expected_target_id:
			errors.append(
				"%s.target_major_realm_id: expected adjacent next major realm '%s'"
				% [path, expected_target_id]
			)


static func _validate_stages(
	config: Dictionary, resource_ids: Dictionary, errors: Array[String]
) -> void:
	if String(config.get("runtime_source", "")) != "stages":
		errors.append("stages.runtime_source: expected 'stages'")
	var region_ids := _validate_id_array(config.get("regions"), "stages.regions", errors)
	_require_dictionary(config, "baseline_generation", "stages", errors)
	var generation := _as_dictionary(config.get("baseline_generation", {}))
	var enemy_type_ids := _validate_stage_generation(generation, errors)
	var stages_value: Variant = config.get("stages")
	if typeof(stages_value) != TYPE_ARRAY:
		errors.append("stages.stages: expected an array")
		return
	var stages: Array = stages_value
	if stages.is_empty():
		errors.append("stages.stages: must not be empty")
		return
	var seen_numbers: Dictionary = {}
	for index in range(stages.size()):
		var entry_value: Variant = stages[index]
		if typeof(entry_value) != TYPE_DICTIONARY:
			errors.append("stages.stages[%d]: expected an object" % index)
			continue
		var entry: Dictionary = entry_value
		var path := "stages.stages[%d]" % index
		_require_integer_at_least(entry, "number", path, 1, errors)
		if _is_integer_value(entry.get("number")):
			var number := int(entry["number"])
			if number > stages.size():
				errors.append("%s.number: expected a value from 1 to %d" % [path, stages.size()])
			elif seen_numbers.has(number):
				errors.append("%s.number: duplicate stage %d" % [path, number])
			else:
				seen_numbers[number] = true
		for string_key in ["region_id", "enemy_type_id"]:
			_require_non_empty_string(entry, string_key, path, errors)
		var region_id := String(entry.get("region_id", ""))
		if not region_id.is_empty() and not region_ids.has(region_id):
			errors.append("%s.region_id: unknown region '%s'" % [path, region_id])
		var enemy_type_id := String(entry.get("enemy_type_id", ""))
		if not enemy_type_id.is_empty() and not enemy_type_ids.has(enemy_type_id):
			errors.append("%s.enemy_type_id: unknown enemy type '%s'" % [path, enemy_type_id])
		_require_positive_number(entry, "hp", path, errors)
		for numeric_key in [
			"atk",
			"def",
			"exp_reward",
			"gold_reward",
			"cultivation_reward",
			"profession_exp_reward",
		]:
			_require_non_negative_number(entry, numeric_key, path, errors)
		for item_level_key in ["item_level_min", "item_level_max"]:
			_require_integer_at_least(entry, item_level_key, path, 1, errors)
		_validate_minimum_not_above_maximum(
			entry, "item_level_min", "item_level_max", path, errors
		)
		if entry.has("first_progression_clear_material_rewards"):
			_validate_material_array(
				entry.get("first_progression_clear_material_rewards"),
				path + ".first_progression_clear_material_rewards",
				resource_ids,
				errors
			)
			if enemy_type_id != "boss":
				errors.append(
					"%s.first_progression_clear_material_rewards: only Boss stages may define progression material rewards"
					% path
				)
	for expected_number in range(1, stages.size() + 1):
		if not seen_numbers.has(expected_number):
			errors.append("stages.stages: missing stage %d" % expected_number)


static func _validate_stage_generation(
	generation: Dictionary, errors: Array[String]
) -> Dictionary:
	_require_dictionary(generation, "enemy_stats", "stages.baseline_generation", errors)
	_require_dictionary(generation, "rewards", "stages.baseline_generation", errors)
	_require_dictionary(
		generation, "enemy_type_multipliers", "stages.baseline_generation", errors
	)
	var enemy_stats := _as_dictionary(generation.get("enemy_stats", {}))
	for stat_id in ["hp", "atk", "def"]:
		var stat_path := "stages.baseline_generation.enemy_stats.%s" % stat_id
		_require_dictionary(enemy_stats, stat_id, "stages.baseline_generation.enemy_stats", errors)
		var rule := _as_dictionary(enemy_stats.get(stat_id, {}))
		_require_non_negative_number(rule, "base", stat_path, errors)
		_require_positive_number(rule, "growth", stat_path, errors)
	var rewards := _as_dictionary(generation.get("rewards", {}))
	for reward_id in ["exp", "gold", "profession_exp"]:
		var reward_path := "stages.baseline_generation.rewards.%s" % reward_id
		_require_dictionary(rewards, reward_id, "stages.baseline_generation.rewards", errors)
		var rule := _as_dictionary(rewards.get(reward_id, {}))
		_require_non_negative_number(rule, "base", reward_path, errors)
		_require_positive_number(rule, "growth", reward_path, errors)
	var profession_exp := _as_dictionary(rewards.get("profession_exp", {}))
	_require_integer_at_least(
		profession_exp,
		"minimum",
		"stages.baseline_generation.rewards.profession_exp",
		0,
		errors
	)
	_require_dictionary(rewards, "cultivation", "stages.baseline_generation.rewards", errors)
	var cultivation := _as_dictionary(rewards.get("cultivation", {}))
	_require_non_negative_number(
		cultivation, "base", "stages.baseline_generation.rewards.cultivation", errors
	)
	_require_positive_number(
		cultivation, "stage_interval", "stages.baseline_generation.rewards.cultivation", errors
	)
	var multipliers := _as_dictionary(generation.get("enemy_type_multipliers", {}))
	if multipliers.is_empty():
		errors.append("stages.baseline_generation.enemy_type_multipliers: must not be empty")
	var enemy_type_ids: Dictionary = {}
	for enemy_type_value in multipliers:
		var enemy_type_id := String(enemy_type_value)
		if enemy_type_id.is_empty():
			errors.append("stages.baseline_generation.enemy_type_multipliers: empty enemy type id")
			continue
		enemy_type_ids[enemy_type_id] = true
		var entry_value: Variant = multipliers[enemy_type_value]
		var path := "stages.baseline_generation.enemy_type_multipliers.%s" % enemy_type_id
		if typeof(entry_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var entry: Dictionary = entry_value
		for key in ["hp", "atk", "def", "exp", "gold", "cultivation"]:
			_require_non_negative_number(entry, key, path, errors)
	return enemy_type_ids


static func _validate_reward_policy(config: Dictionary, errors: Array[String]) -> void:
	_require_dictionary(config, "boss_first_progression_clear", "reward_policy", errors)
	var boss_first_progression_clear := _as_dictionary(
		config.get("boss_first_progression_clear", {})
	)
	var path := "reward_policy.boss_first_progression_clear"
	_require_number(
		boss_first_progression_clear, "character_exp_multiplier", path, errors
	)
	if (
		_is_number(boss_first_progression_clear.get("character_exp_multiplier"))
		and float(boss_first_progression_clear["character_exp_multiplier"]) < 1.0
	):
		errors.append("%s.character_exp_multiplier: must be at least 1" % path)


static func _validate_equipment_slots(config: Dictionary, errors: Array[String]) -> void:
	_validate_id_array(config.get("slots"), "equipment_slots.slots", errors)
	var slots_value: Variant = config.get("slots")
	if typeof(slots_value) == TYPE_ARRAY:
		var slots: Array = slots_value
		for index in range(slots.size()):
			if typeof(slots[index]) != TYPE_DICTIONARY:
				continue
			var slot: Dictionary = slots[index]
			var path := "equipment_slots.slots[%d]" % index
			_require_dictionary(slot, "base_stats", path, errors)
			var base_stats := _as_dictionary(slot.get("base_stats", {}))
			for stat_id in ["hp", "atk", "def"]:
				_require_non_negative_number(base_stats, stat_id, path + ".base_stats", errors)
	_require_dictionary(config, "enhancement", "equipment_slots", errors)
	var enhancement := _as_dictionary(config.get("enhancement", {}))
	for key in ["minimum_level", "maximum_level"]:
		_require_integer_at_least(enhancement, key, "equipment_slots.enhancement", 0, errors)
	_require_integer_at_least(
		enhancement, "bonus_interval", "equipment_slots.enhancement", 1, errors
	)
	_validate_minimum_not_above_maximum(
		enhancement, "minimum_level", "maximum_level", "equipment_slots.enhancement", errors
	)
	for key in ["main_stat_per_level", "bonus_per_interval"]:
		_require_non_negative_number(enhancement, key, "equipment_slots.enhancement", errors)
	for cost_id in ["gold_cost", "essence_cost"]:
		_require_dictionary(enhancement, cost_id, "equipment_slots.enhancement", errors)
		var cost := _as_dictionary(enhancement.get(cost_id, {}))
		_require_non_negative_number(cost, "base", "equipment_slots.enhancement.%s" % cost_id, errors)
		_require_positive_number(cost, "growth", "equipment_slots.enhancement.%s" % cost_id, errors)
		_require_non_empty_string(
			cost, "rounding", "equipment_slots.enhancement.%s" % cost_id, errors
		)
		var rounding := String(cost.get("rounding", ""))
		if not rounding.is_empty() and not SUPPORTED_ROUNDING_MODES.has(rounding):
			errors.append(
				"equipment_slots.enhancement.%s.rounding: unsupported rounding mode '%s'"
				% [cost_id, rounding]
			)


static func _validate_equipment(config: Dictionary, errors: Array[String]) -> void:
	_require_dictionary(config, "item_level", "equipment", errors)
	var item_level := _as_dictionary(config.get("item_level", {}))
	_require_integer_at_least(item_level, "minimum", "equipment.item_level", 1, errors)
	_require_positive_number(item_level, "main_stat_growth", "equipment.item_level", errors)
	if typeof(item_level.get("round_only_after_final_aggregation")) != TYPE_BOOL:
		errors.append("equipment.item_level.round_only_after_final_aggregation: expected a boolean")
	_validate_id_array(config.get("qualities"), "equipment.qualities", errors)
	var qualities_value: Variant = config.get("qualities")
	if typeof(qualities_value) != TYPE_ARRAY:
		return
	var qualities: Array = qualities_value
	for index in range(qualities.size()):
		if typeof(qualities[index]) != TYPE_DICTIONARY:
			continue
		var quality: Dictionary = qualities[index]
		var path := "equipment.qualities[%d]" % index
		_require_non_empty_string(quality, "display_color", path, errors)
		if (
			typeof(quality.get("display_color")) == TYPE_STRING
			and not String(quality.get("display_color", "")).is_empty()
			and not _is_rgb_hex_color(String(quality["display_color"]))
		):
			errors.append("%s.display_color: expected a #RRGGBB hex string" % path)
		_require_non_negative_number(quality, "main_stat_multiplier", path, errors)
		_require_integer_at_least(quality, "salvage_essence", path, 0, errors)
		for key in ["affix_minimum", "affix_maximum"]:
			_require_integer_at_least(quality, key, path, 0, errors)
		_validate_minimum_not_above_maximum(
			quality, "affix_minimum", "affix_maximum", path, errors
		)
		if String(quality.get("id", "")) == "legendary":
			_require_integer_at_least(quality, "legendary_rule_count", path, 1, errors)
			if int(quality.get("legendary_rule_count", 0)) != 1:
				errors.append("%s.legendary_rule_count: expected 1" % path)
		elif quality.has("legendary_rule_count"):
			errors.append("%s.legendary_rule_count: only Legendary may declare a rule" % path)


static func _validate_affixes(config: Dictionary, errors: Array[String]) -> void:
	var tier_ids := _validate_id_array(config.get("tiers"), "affixes.tiers", errors)
	var tier_ranges: Array[Dictionary] = []
	var tiers_value: Variant = config.get("tiers")
	if typeof(tiers_value) == TYPE_ARRAY:
		var tiers: Array = tiers_value
		for index in range(tiers.size()):
			if typeof(tiers[index]) != TYPE_DICTIONARY:
				continue
			var tier: Dictionary = tiers[index]
			var path := "affixes.tiers[%d]" % index
			for key in ["item_level_min", "item_level_max"]:
				_require_integer_at_least(tier, key, path, 1, errors)
			_validate_minimum_not_above_maximum(
				tier, "item_level_min", "item_level_max", path, errors
			)
			if (
				_is_integer_value(tier.get("item_level_min"))
				and _is_integer_value(tier.get("item_level_max"))
				and int(tier["item_level_min"]) <= int(tier["item_level_max"])
			):
				tier_ranges.append(
					{
						"id": String(tier.get("id", "")),
						"minimum": int(tier["item_level_min"]),
						"maximum": int(tier["item_level_max"]),
					}
				)
	_validate_tier_continuity(tier_ranges, errors)
	_validate_id_array(config.get("affixes"), "affixes.affixes", errors)
	var affixes_value: Variant = config.get("affixes")
	if typeof(affixes_value) == TYPE_ARRAY:
		var affixes: Array = affixes_value
		for index in range(affixes.size()):
			if typeof(affixes[index]) != TYPE_DICTIONARY:
				continue
			var affix: Dictionary = affixes[index]
			var path := "affixes.affixes[%d]" % index
			_require_non_empty_string(affix, "value_kind", path, errors)
			var value_kind := String(affix.get("value_kind", ""))
			if not value_kind.is_empty() and not SUPPORTED_AFFIX_VALUE_KINDS.has(value_kind):
				errors.append("%s.value_kind: unsupported value '%s'" % [path, value_kind])
			_require_dictionary(affix, "ranges", path, errors)
			_validate_affix_ranges(_as_dictionary(affix.get("ranges", {})), tier_ids, path, errors)
			if affix.has("activation_hp_ratio"):
				_require_ratio(affix, "activation_hp_ratio", path, errors)
			if affix.has("internal_cooldown_seconds"):
				_require_non_negative_number(affix, "internal_cooldown_seconds", path, errors)
	_validate_id_array(config.get("legendary_rules"), "affixes.legendary_rules", errors, false)
	_validate_legendary_probabilities(config.get("legendary_rules"), errors)


static func _validate_tier_continuity(
	tier_ranges: Array[Dictionary], errors: Array[String]
) -> void:
	tier_ranges.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			return int(left["minimum"]) < int(right["minimum"])
	)
	for index in range(1, tier_ranges.size()):
		var previous: Dictionary = tier_ranges[index - 1]
		var current: Dictionary = tier_ranges[index]
		if int(current["minimum"]) <= int(previous["maximum"]):
			errors.append(
				"affixes.tiers: ranges '%s' and '%s' overlap"
				% [previous["id"], current["id"]]
			)
		elif int(current["minimum"]) > int(previous["maximum"]) + 1:
			errors.append(
				"affixes.tiers: gap between ItemLevel %d and %d"
				% [int(previous["maximum"]), int(current["minimum"])]
			)


static func _validate_affix_ranges(
	ranges: Dictionary, tier_ids: Dictionary, path: String, errors: Array[String]
) -> void:
	for tier_id_value in tier_ids:
		var tier_id := String(tier_id_value)
		if not ranges.has(tier_id):
			errors.append("%s.ranges: missing tier '%s'" % [path, tier_id])
	for range_id_value in ranges:
		var range_id := String(range_id_value)
		var range_path := "%s.ranges.%s" % [path, range_id]
		if not tier_ids.has(range_id):
			errors.append("%s: unknown tier" % range_path)
		var range_value: Variant = ranges[range_id_value]
		if typeof(range_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % range_path)
			continue
		var range_entry: Dictionary = range_value
		for key in ["minimum", "maximum"]:
			_require_non_negative_number(range_entry, key, range_path, errors)
		_validate_minimum_not_above_maximum(
			range_entry, "minimum", "maximum", range_path, errors
		)


static func _validate_legendary_probabilities(
	legendary_rules_value: Variant, errors: Array[String]
) -> void:
	if typeof(legendary_rules_value) != TYPE_ARRAY:
		return
	var legendary_rules: Array = legendary_rules_value
	for index in range(legendary_rules.size()):
		if typeof(legendary_rules[index]) != TYPE_DICTIONARY:
			continue
		var rule: Dictionary = legendary_rules[index]
		var path := "affixes.legendary_rules[%d]" % index
		for probability_key in [
			"trigger_chance", "activation_hp_ratio", "remaining_burn_damage_ratio"
		]:
			if rule.has(probability_key):
				_require_ratio(rule, probability_key, path, errors)


static func _validate_professions(
	config: Dictionary, progression_config: Dictionary, errors: Array[String]
) -> void:
	_validate_id_array(config.get("professions"), "professions.professions", errors)
	var profession_level := _as_dictionary(progression_config.get("profession_level", {}))
	var minimum_level := int(profession_level.get("minimum", 1))
	var maximum_level := int(profession_level.get("alpha_maximum", 0))
	var professions_value: Variant = config.get("professions")
	if typeof(professions_value) != TYPE_ARRAY:
		return
	var professions: Array = professions_value
	for profession_index in range(professions.size()):
		if typeof(professions[profession_index]) != TYPE_DICTIONARY:
			continue
		var profession: Dictionary = professions[profession_index]
		var path := "professions.professions[%d]" % profession_index
		_validate_modifier_array(profession.get("base_modifiers"), path + ".base_modifiers", errors)
		var milestones_value: Variant = profession.get("milestones")
		if typeof(milestones_value) != TYPE_ARRAY:
			errors.append("%s.milestones: expected an array" % path)
			continue
		var milestones: Array = milestones_value
		var previous_level := minimum_level - 1
		for milestone_index in range(milestones.size()):
			var milestone_value: Variant = milestones[milestone_index]
			var milestone_path := "%s.milestones[%d]" % [path, milestone_index]
			if typeof(milestone_value) != TYPE_DICTIONARY:
				errors.append("%s: expected an object" % milestone_path)
				continue
			var milestone: Dictionary = milestone_value
			if not _is_integer_value(milestone.get("level")):
				errors.append("%s.level: expected an integer" % milestone_path)
			else:
				var level := int(milestone["level"])
				if level < minimum_level or level > maximum_level:
					errors.append(
						"%s.level: expected a value from %d to %d"
						% [milestone_path, minimum_level, maximum_level]
					)
				if level <= previous_level:
					errors.append("%s.level: milestone levels must be strictly increasing" % milestone_path)
				previous_level = level
			if milestone.has("modifiers"):
				_validate_modifier_array(
					milestone.get("modifiers"), milestone_path + ".modifiers", errors
				)
			if milestone.has("parameters") and typeof(milestone["parameters"]) != TYPE_DICTIONARY:
				errors.append("%s.parameters: expected an object" % milestone_path)


static func _validate_modifier_array(
	value: Variant, path: String, errors: Array[String]
) -> void:
	if typeof(value) != TYPE_ARRAY:
		errors.append("%s: expected an array" % path)
		return
	var modifiers: Array = value
	for index in range(modifiers.size()):
		var modifier_value: Variant = modifiers[index]
		var modifier_path := "%s[%d]" % [path, index]
		if typeof(modifier_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % modifier_path)
			continue
		var modifier: Dictionary = modifier_value
		_require_non_empty_string(modifier, "stat", modifier_path, errors)
		var stat_id := String(modifier.get("stat", ""))
		if not stat_id.is_empty() and not SUPPORTED_STAT_IDS.has(stat_id):
			errors.append("%s.stat: unsupported stat '%s'" % [modifier_path, stat_id])
		_require_non_empty_string(modifier, "operation", modifier_path, errors)
		var operation := String(modifier.get("operation", ""))
		if not operation.is_empty() and not SUPPORTED_MODIFIER_OPERATIONS.has(operation):
			errors.append("%s.operation: expected 'add' or 'multiply'" % modifier_path)
		_require_number(modifier, "value", modifier_path, errors)


static func _validate_loot(config: Dictionary, errors: Array[String]) -> void:
	_require_dictionary(config, "drops", "loot", errors)
	_require_dictionary(config, "quality_weights", "loot", errors)
	_require_dictionary(config, "item_level_offsets", "loot", errors)
	var drops := _as_dictionary(config.get("drops", {}))
	if drops.is_empty():
		errors.append("loot.drops: must not be empty")
	for enemy_type_value in drops:
		var enemy_type_id := String(enemy_type_value)
		var path := "loot.drops.%s" % enemy_type_id
		var drop_value: Variant = drops[enemy_type_value]
		if typeof(drop_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var drop: Dictionary = drop_value
		_require_ratio(drop, "equipment_drop_chance", path, errors)
		_require_integer_at_least(drop, "guaranteed_equipment_count", path, 0, errors)
		if drop.has("quality_upward_rerolls"):
			_require_integer_at_least(drop, "quality_upward_rerolls", path, 0, errors)
	var quality_weights := _as_dictionary(config.get("quality_weights", {}))
	if quality_weights.is_empty():
		errors.append("loot.quality_weights: must not be empty")
	var total_weight := 0.0
	for quality_id_value in quality_weights:
		var quality_id := String(quality_id_value)
		var value: Variant = quality_weights[quality_id_value]
		if not _is_number(value):
			errors.append("loot.quality_weights.%s: expected a number" % quality_id)
			continue
		var weight := float(value)
		if weight < 0.0 or weight > 1.0:
			errors.append("loot.quality_weights.%s: expected a value in [0, 1]" % quality_id)
		total_weight += weight
	if not is_equal_approx(total_weight, 1.0):
		errors.append("loot.quality_weights: weights must add up to 1.0")
	var offsets := _as_dictionary(config.get("item_level_offsets", {}))
	for enemy_type_value in offsets:
		var enemy_type_id := String(enemy_type_value)
		var path := "loot.item_level_offsets.%s" % enemy_type_id
		var offset_value: Variant = offsets[enemy_type_value]
		if typeof(offset_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var offset: Dictionary = offset_value
		_require_integer(offset, "minimum", path, errors)
		_require_integer(offset, "maximum", path, errors)
		_validate_minimum_not_above_maximum(offset, "minimum", "maximum", path, errors)
	_require_integer_at_least(config, "legendary_pity_drop_count", "loot", 1, errors)
	_require_dictionary(config, "boss_first_kill", "loot", errors)
	var boss_first_kill := _as_dictionary(config.get("boss_first_kill", {}))
	_require_non_empty_string(boss_first_kill, "minimum_quality", "loot.boss_first_kill", errors)
	_require_integer_at_least(
		boss_first_kill, "minimum_quality_count", "loot.boss_first_kill", 0, errors
	)
	_require_ratio(boss_first_kill, "legendary_chance", "loot.boss_first_kill", errors)


static func _validate_combat_runtime(
	config: Dictionary, errors: Array[String]
) -> void:
	for key in ["default_enemy_aps", "max_battle_duration_seconds", "time_epsilon"]:
		_require_positive_number(config, key, "combat_runtime", errors)
	_require_integer_at_least(config, "max_processed_events", "combat_runtime", 1, errors)
	var priority_ids := _validate_id_array(
		config.get("same_timestamp_priorities"),
		"combat_runtime.same_timestamp_priorities",
		errors
	)
	for required_id in REQUIRED_COMBAT_PRIORITY_IDS:
		if not priority_ids.has(required_id):
			errors.append(
				"combat_runtime.same_timestamp_priorities: missing priority '%s'"
				% required_id
			)
	for priority_id in priority_ids:
		if not REQUIRED_COMBAT_PRIORITY_IDS.has(priority_id):
			errors.append(
				"combat_runtime.same_timestamp_priorities: unsupported priority '%s'"
				% priority_id
			)
	var priorities_value: Variant = config.get("same_timestamp_priorities")
	if typeof(priorities_value) != TYPE_ARRAY:
		return
	var seen_orders: Dictionary = {}
	var ordered_priorities: Array[Dictionary] = []
	var priorities: Array = priorities_value
	for index in range(priorities.size()):
		if typeof(priorities[index]) != TYPE_DICTIONARY:
			continue
		var priority: Dictionary = priorities[index]
		ordered_priorities.append(priority.duplicate(true))
		var path := "combat_runtime.same_timestamp_priorities[%d]" % index
		_require_integer_at_least(priority, "order", path, 0, errors)
		if not _is_integer_value(priority.get("order")):
			continue
		var order := int(priority["order"])
		if seen_orders.has(order):
			errors.append("%s.order: duplicate priority order %d" % [path, order])
		else:
			seen_orders[order] = true
	if (
		ordered_priorities.size() == REQUIRED_COMBAT_PRIORITY_ORDER.size()
		and seen_orders.size() == REQUIRED_COMBAT_PRIORITY_ORDER.size()
	):
		ordered_priorities.sort_custom(
			func(left: Dictionary, right: Dictionary) -> bool:
				return int(left.get("order", 0)) < int(right.get("order", 0))
		)
		var ordered_ids: Array[String] = []
		for priority in ordered_priorities:
			ordered_ids.append(String(priority.get("id", "")))
		if ordered_ids != REQUIRED_COMBAT_PRIORITY_ORDER:
			errors.append(
				"combat_runtime.same_timestamp_priorities: priority order must be %s"
				% " -> ".join(REQUIRED_COMBAT_PRIORITY_ORDER)
			)


static func _validate_session_runtime(
	config: Dictionary, errors: Array[String]
) -> void:
	for key in [
		"encounter_transition_seconds",
		"revive_delay_seconds",
		"boss_bottleneck_hint_seconds",
	]:
		_require_positive_number(config, key, "session_runtime", errors)
	for key in [
		"boss_failures_before_fallback",
		"max_session_transitions_per_advance",
	]:
		_require_integer_at_least(config, key, "session_runtime", 1, errors)


static func _validate_offline(config: Dictionary, errors: Array[String]) -> void:
	_require_integer_at_least(
		config, "max_offline_seconds", "offline", 1, errors
	)
	_require_integer_at_least(
		config, "settlement_chunk_seconds", "offline", 1, errors
	)
	if (
		_is_integer_value(config.get("max_offline_seconds"))
		and _is_integer_value(config.get("settlement_chunk_seconds"))
		and int(config["settlement_chunk_seconds"])
		> int(config["max_offline_seconds"])
	):
		errors.append(
			"offline.settlement_chunk_seconds: must not exceed max_offline_seconds"
		)


static func _validate_equipment_evaluation(
	config: Dictionary, errors: Array[String]
) -> void:
	_require_positive_number(
		config, "metric_epsilon", "equipment_evaluation", errors
	)
	_require_dictionary(
		config, "thresholds", "equipment_evaluation", errors
	)
	var thresholds := _as_dictionary(config.get("thresholds", {}))
	for threshold_id in [
		"noise_percent",
		"meaningful_percent",
		"downgrade_major_percent",
		"strong_percent",
		"conditional_build_percent",
		"crit_heal_absolute",
	]:
		_require_ratio(
			thresholds,
			threshold_id,
			"equipment_evaluation.thresholds",
			errors,
		)
		if (
			_is_number(thresholds.get(threshold_id))
			and float(thresholds[threshold_id]) <= 0.0
		):
			errors.append(
				"equipment_evaluation.thresholds.%s: must be greater than 0"
				% threshold_id
			)
	var ordered_ids := [
		"noise_percent",
		"meaningful_percent",
		"downgrade_major_percent",
		"strong_percent",
		"conditional_build_percent",
	]
	for index in range(1, ordered_ids.size()):
		var previous_id := String(ordered_ids[index - 1])
		var current_id := String(ordered_ids[index])
		if (
			_is_number(thresholds.get(previous_id))
			and _is_number(thresholds.get(current_id))
			and float(thresholds[current_id]) < float(thresholds[previous_id])
		):
			errors.append(
				"equipment_evaluation.thresholds.%s: must be at least %s"
				% [current_id, previous_id]
			)


static func _validate_m11_configs(
	cultivation: Dictionary,
	alchemy: Dictionary,
	progression: Dictionary,
	resources: Dictionary,
	affixes: Dictionary,
	resource_ids: Dictionary,
	errors: Array[String]
) -> void:
	var root_ids := _validate_cultivation_domain(cultivation, progression, errors)
	_validate_alchemy(
		alchemy,
		progression,
		resources,
		resource_ids,
		root_ids,
		errors,
	)
	var rule_ids := _validate_id_array(
		affixes.get("legendary_rules"), "affixes.legendary_rules", errors, false
	)
	_require_exact_id_set(
		rule_ids,
		[
			"burn_can_crit",
			"crit_extra_cooldown_reduction",
			"basic_attack_follow_up",
			"low_hp_crit_damage",
			"skill_empowers_basic_attack",
			"boss_opening_damage",
			"basic_attacks_empower_skill",
			"burn_expiration_explosion",
		],
		"affixes.legendary_rules",
		errors,
	)


static func _validate_cultivation_domain(
	config: Dictionary, progression: Dictionary, errors: Array[String]
) -> Dictionary:
	_require_exact_fields(
		config,
		[
			"schema_version",
			"balance_version",
			"base_insight_per_minute",
			"insight_requirement",
			"paths",
			"spirit_gathering_array",
			"spiritual_roots",
			"inheritance_slot_count",
			"techniques",
		],
		"cultivation_domain",
		errors,
	)
	_require_positive_number(config, "base_insight_per_minute", "cultivation_domain", errors)
	_require_integer_at_least(config, "inheritance_slot_count", "cultivation_domain", 1, errors)
	if int(config.get("inheritance_slot_count", 0)) != 2:
		errors.append("cultivation_domain.inheritance_slot_count: expected 2")
	var requirement := _as_dictionary(config.get("insight_requirement", {}))
	_require_exact_fields(requirement, ["base", "growth", "rounding"], "cultivation_domain.insight_requirement", errors)
	_require_positive_number(requirement, "base", "cultivation_domain.insight_requirement", errors)
	_require_positive_number(requirement, "growth", "cultivation_domain.insight_requirement", errors)
	if String(requirement.get("rounding", "")) != "round":
		errors.append("cultivation_domain.insight_requirement.rounding: expected 'round'")

	var path_ids := _validate_id_array(config.get("paths"), "cultivation_domain.paths", errors)
	_require_exact_id_set(path_ids, ["body_tempering", "bone_forging", "dao_comprehension"], "cultivation_domain.paths", errors)
	var technique_ids := _validate_id_array(config.get("techniques"), "cultivation_domain.techniques", errors)
	_require_exact_id_set(
		technique_ids,
		[
			"body_tempering_art", "bone_forging_art", "dao_comprehension_art",
			"metal_spirit_art", "wood_spirit_art", "water_spirit_art",
			"fire_spirit_art", "earth_spirit_art",
		],
		"cultivation_domain.techniques",
		errors,
	)
	var paths_value: Variant = config.get("paths")
	if typeof(paths_value) == TYPE_ARRAY:
		for index in range((paths_value as Array).size()):
			var path_value: Variant = (paths_value as Array)[index]
			if typeof(path_value) != TYPE_DICTIONARY:
				continue
			var path_entry: Dictionary = path_value
			var entry_path := "cultivation_domain.paths[%d]" % index
			_require_exact_fields(path_entry, ["id", "display_name_zh", "cultivation_multiplier", "insight_multiplier", "profession_exp_multiplier", "favored_technique_id", "favored_technique_insight_multiplier"], entry_path, errors)
			_require_non_empty_string(path_entry, "display_name_zh", entry_path, errors)
			for multiplier_id in ["cultivation_multiplier", "insight_multiplier", "profession_exp_multiplier", "favored_technique_insight_multiplier"]:
				_require_positive_number(path_entry, multiplier_id, entry_path, errors)
			var favored_id := String(path_entry.get("favored_technique_id", ""))
			if not technique_ids.has(favored_id):
				errors.append("%s.favored_technique_id: unknown technique '%s'" % [entry_path, favored_id])

	var roots_config := _as_dictionary(config.get("spiritual_roots", {}))
	_require_exact_fields(roots_config, ["base_effective_level", "extra_points_per_global_layer_after_first", "matching_technique_insight_bonus_per_effective_level", "matching_crop_growth_bonus_per_effective_level", "reset_gold_per_global_layer", "roots"], "cultivation_domain.spiritual_roots", errors)
	for integer_id in ["base_effective_level", "extra_points_per_global_layer_after_first", "reset_gold_per_global_layer"]:
		_require_integer_at_least(roots_config, integer_id, "cultivation_domain.spiritual_roots", 1, errors)
	for ratio_id in ["matching_technique_insight_bonus_per_effective_level", "matching_crop_growth_bonus_per_effective_level"]:
		_require_ratio(roots_config, ratio_id, "cultivation_domain.spiritual_roots", errors)
	var root_ids := _validate_id_array(roots_config.get("roots"), "cultivation_domain.spiritual_roots.roots", errors)
	_require_exact_id_set(root_ids, ["metal", "wood", "water", "fire", "earth"], "cultivation_domain.spiritual_roots.roots", errors)

	var techniques_value: Variant = config.get("techniques")
	if typeof(techniques_value) == TYPE_ARRAY:
		for index in range((techniques_value as Array).size()):
			var technique_value: Variant = (techniques_value as Array)[index]
			if typeof(technique_value) != TYPE_DICTIONARY:
				continue
			var technique: Dictionary = technique_value
			var entry_path := "cultivation_domain.techniques[%d]" % index
			_require_exact_fields(technique, ["id", "display_name_zh", "category", "root_affinity_id", "required_effective_root_level", "effects"], entry_path, errors)
			_require_non_empty_string(technique, "display_name_zh", entry_path, errors)
			var category := String(technique.get("category", ""))
			if category != "basic" and category != "inheritance":
				errors.append("%s.category: expected basic or inheritance" % entry_path)
			var root_value: Variant = technique.get("root_affinity_id")
			if category == "basic" and root_value != null:
				errors.append("%s.root_affinity_id: basic technique must use null" % entry_path)
			elif category == "inheritance" and (typeof(root_value) != TYPE_STRING or not root_ids.has(String(root_value))):
				errors.append("%s.root_affinity_id: unknown root" % entry_path)
			_require_integer_at_least(technique, "required_effective_root_level", entry_path, 0, errors)
			_validate_m11_effects(technique.get("effects"), entry_path + ".effects", errors)

	var array_config := _as_dictionary(config.get("spirit_gathering_array", {}))
	_require_exact_fields(array_config, ["speed_bonus_per_level", "level_caps_by_major_realm", "gold_cost"], "cultivation_domain.spirit_gathering_array", errors)
	_require_ratio(array_config, "speed_bonus_per_level", "cultivation_domain.spirit_gathering_array", errors)
	var realm_ids := _id_set(progression.get("major_realms"))
	var caps := _as_dictionary(array_config.get("level_caps_by_major_realm", {}))
	_validate_dictionary_key_correspondence(caps, realm_ids, "cultivation_domain.spirit_gathering_array.level_caps_by_major_realm", "major realm", errors)
	for realm_id in caps:
		if not _is_integer_value(caps[realm_id]) or int(caps[realm_id]) < 0:
			errors.append("cultivation_domain.spirit_gathering_array.level_caps_by_major_realm.%s: expected a non-negative integer" % String(realm_id))
	var gold_cost := _as_dictionary(array_config.get("gold_cost", {}))
	_require_exact_fields(gold_cost, ["base", "growth", "rounding"], "cultivation_domain.spirit_gathering_array.gold_cost", errors)
	_require_positive_number(gold_cost, "base", "cultivation_domain.spirit_gathering_array.gold_cost", errors)
	_require_positive_number(gold_cost, "growth", "cultivation_domain.spirit_gathering_array.gold_cost", errors)
	if String(gold_cost.get("rounding", "")) != "floor":
		errors.append("cultivation_domain.spirit_gathering_array.gold_cost.rounding: expected 'floor'")
	return root_ids


static func _validate_alchemy(
	config: Dictionary,
	progression: Dictionary,
	resources: Dictionary,
	resource_ids: Dictionary,
	root_ids: Dictionary,
	errors: Array[String]
) -> void:
	_require_exact_fields(config, ["schema_version", "balance_version", "garden_plots", "crops", "recipes", "pills"], "alchemy", errors)
	var feature_ids := _id_set(progression.get("feature_unlocks"))
	var plot_ids := _validate_id_array(config.get("garden_plots"), "alchemy.garden_plots", errors)
	_require_exact_id_set(plot_ids, ["garden_plot_1", "garden_plot_2", "garden_plot_3"], "alchemy.garden_plots", errors)
	var plots_value: Variant = config.get("garden_plots")
	if typeof(plots_value) == TYPE_ARRAY:
		for index in range((plots_value as Array).size()):
			var plot_value: Variant = (plots_value as Array)[index]
			if typeof(plot_value) != TYPE_DICTIONARY:
				continue
			var plot: Dictionary = plot_value
			var path := "alchemy.garden_plots[%d]" % index
			_require_exact_fields(plot, ["id", "unlock_feature_id"], path, errors)
			var feature_value: Variant = plot.get("unlock_feature_id")
			if index == 0 and feature_value != null:
				errors.append("%s.unlock_feature_id: plot 1 must be unlocked" % path)
			elif index > 0 and (typeof(feature_value) != TYPE_STRING or not feature_ids.has(String(feature_value))):
				errors.append("%s.unlock_feature_id: unknown feature gate" % path)

	var crop_ids := _validate_id_array(config.get("crops"), "alchemy.crops", errors)
	_require_exact_id_set(crop_ids, ["spirit_gathering_herb", "body_tempering_flower", "insight_fruit"], "alchemy.crops", errors)
	var crops_value: Variant = config.get("crops")
	if typeof(crops_value) == TYPE_ARRAY:
		for index in range((crops_value as Array).size()):
			var crop_value: Variant = (crops_value as Array)[index]
			if typeof(crop_value) != TYPE_DICTIONARY:
				continue
			var crop: Dictionary = crop_value
			var path := "alchemy.crops[%d]" % index
			_require_exact_fields(crop, ["id", "display_name_zh", "root_affinity_id", "base_cycle_seconds", "yield_resource_id", "yield_amount"], path, errors)
			_require_non_empty_string(crop, "display_name_zh", path, errors)
			var root_id := String(crop.get("root_affinity_id", ""))
			if not root_ids.has(root_id):
				errors.append("%s.root_affinity_id: unknown root '%s'" % [path, root_id])
			_require_positive_number(crop, "base_cycle_seconds", path, errors)
			_require_integer_at_least(crop, "yield_amount", path, 1, errors)
			var resource_id := String(crop.get("yield_resource_id", ""))
			if not resource_ids.has(resource_id):
				errors.append("%s.yield_resource_id: unknown resource '%s'" % [path, resource_id])

	var recipe_ids := _validate_id_array(config.get("recipes"), "alchemy.recipes", errors)
	_require_exact_id_set(recipe_ids, ["cultivation_pill_recipe", "body_tempering_pill_recipe", "bone_forging_pill_recipe", "insight_pill_recipe"], "alchemy.recipes", errors)
	var recipes_value: Variant = config.get("recipes")
	if typeof(recipes_value) == TYPE_ARRAY:
		for index in range((recipes_value as Array).size()):
			var recipe_value: Variant = (recipes_value as Array)[index]
			if typeof(recipe_value) != TYPE_DICTIONARY:
				continue
			var recipe: Dictionary = recipe_value
			var path := "alchemy.recipes[%d]" % index
			_require_exact_fields(recipe, ["id", "display_name_zh", "output_resource_id", "output_amount", "required_root_id", "required_effective_root_level", "ingredients"], path, errors)
			_require_non_empty_string(recipe, "display_name_zh", path, errors)
			var output_id := String(recipe.get("output_resource_id", ""))
			if not resource_ids.has(output_id):
				errors.append("%s.output_resource_id: unknown resource '%s'" % [path, output_id])
			_require_integer_at_least(recipe, "output_amount", path, 1, errors)
			_require_integer_at_least(recipe, "required_effective_root_level", path, 0, errors)
			var required_root_value: Variant = recipe.get("required_root_id")
			if required_root_value != null and (typeof(required_root_value) != TYPE_STRING or not root_ids.has(String(required_root_value))):
				errors.append("%s.required_root_id: unknown root" % path)
			_validate_m11_ingredients(recipe.get("ingredients"), resource_ids, path + ".ingredients", errors)

	var pill_resource_ids: Dictionary = {}
	var pills_value: Variant = config.get("pills")
	if typeof(pills_value) != TYPE_ARRAY:
		errors.append("alchemy.pills: expected an array")
	else:
		for index in range((pills_value as Array).size()):
			var pill_value: Variant = (pills_value as Array)[index]
			if typeof(pill_value) != TYPE_DICTIONARY:
				errors.append("alchemy.pills[%d]: expected an object" % index)
				continue
			var pill: Dictionary = pill_value
			var path := "alchemy.pills[%d]" % index
			var resource_id := String(pill.get("resource_id", ""))
			if resource_id.is_empty() or pill_resource_ids.has(resource_id):
				errors.append("%s.resource_id: empty or duplicate id '%s'" % [path, resource_id])
			pill_resource_ids[resource_id] = true
			if not resource_ids.has(resource_id):
				errors.append("%s.resource_id: unknown resource '%s'" % [path, resource_id])
			_require_non_empty_string(pill, "display_name_zh", path, errors)
			var effect_type := String(pill.get("effect_type", ""))
			match effect_type:
				"cultivation_instant":
					_require_exact_fields(pill, ["resource_id", "display_name_zh", "effect_type", "base_amount", "amount_per_global_layer_after_first"], path, errors)
					_require_positive_number(pill, "base_amount", path, errors)
					_require_non_negative_number(pill, "amount_per_global_layer_after_first", path, errors)
				"hp_percent_per_consumption", "defense_percent_per_consumption":
					_require_exact_fields(pill, ["resource_id", "display_name_zh", "effect_type", "value_per_consumption", "maximum_consumptions_per_major_realm"], path, errors)
					_require_ratio(pill, "value_per_consumption", path, errors)
					_require_integer_at_least(pill, "maximum_consumptions_per_major_realm", path, 1, errors)
				"insight_instant":
					_require_exact_fields(pill, ["resource_id", "display_name_zh", "effect_type", "amount"], path, errors)
					_require_positive_number(pill, "amount", path, errors)
				_:
					errors.append("%s.effect_type: unsupported effect '%s'" % [path, effect_type])
	_require_exact_id_set(pill_resource_ids, ["cultivation_pill", "body_tempering_pill", "bone_forging_pill", "insight_pill"], "alchemy.pills", errors)

	var resources_by_id: Dictionary = {}
	for resource_value in resources.get("resources", []) as Array:
		if typeof(resource_value) == TYPE_DICTIONARY:
			resources_by_id[String((resource_value as Dictionary).get("id", ""))] = resource_value
	for herb_id in crop_ids:
		if String((resources_by_id.get(String(herb_id), {}) as Dictionary).get("kind", "")) != "cultivation_herb":
			errors.append("resources.resources.%s.kind: expected cultivation_herb" % String(herb_id))
	for pill_id in pill_resource_ids:
		if String((resources_by_id.get(String(pill_id), {}) as Dictionary).get("kind", "")) != "cultivation_pill":
			errors.append("resources.resources.%s.kind: expected cultivation_pill" % String(pill_id))


static func _validate_m11_ingredients(value: Variant, resource_ids: Dictionary, path: String, errors: Array[String]) -> void:
	if typeof(value) != TYPE_ARRAY or (value as Array).is_empty():
		errors.append("%s: expected a non-empty array" % path)
		return
	var seen: Dictionary = {}
	for index in range((value as Array).size()):
		var ingredient_value: Variant = (value as Array)[index]
		if typeof(ingredient_value) != TYPE_DICTIONARY:
			errors.append("%s[%d]: expected an object" % [path, index])
			continue
		var ingredient: Dictionary = ingredient_value
		var item_path := "%s[%d]" % [path, index]
		_require_exact_fields(ingredient, ["resource_id", "amount"], item_path, errors)
		var resource_id := String(ingredient.get("resource_id", ""))
		if not resource_ids.has(resource_id):
			errors.append("%s.resource_id: unknown resource '%s'" % [item_path, resource_id])
		elif seen.has(resource_id):
			errors.append("%s.resource_id: duplicate resource '%s'" % [item_path, resource_id])
		seen[resource_id] = true
		_require_integer_at_least(ingredient, "amount", item_path, 1, errors)


static func _validate_m11_effects(value: Variant, path: String, errors: Array[String]) -> void:
	if typeof(value) != TYPE_ARRAY or (value as Array).is_empty():
		errors.append("%s: expected a non-empty array" % path)
		return
	var seen: Dictionary = {}
	for index in range((value as Array).size()):
		var effect_value: Variant = (value as Array)[index]
		if typeof(effect_value) != TYPE_DICTIONARY:
			errors.append("%s[%d]: expected an object" % [path, index])
			continue
		var effect: Dictionary = effect_value
		var effect_path := "%s[%d]" % [path, index]
		_require_exact_fields(effect, ["effect_id", "value_per_level"], effect_path, errors)
		var effect_id := String(effect.get("effect_id", ""))
		if not M11_TECHNIQUE_EFFECT_IDS.has(effect_id):
			errors.append("%s.effect_id: unsupported effect '%s'" % [effect_path, effect_id])
		elif seen.has(effect_id):
			errors.append("%s.effect_id: duplicate effect '%s'" % [effect_path, effect_id])
		seen[effect_id] = true
		_require_positive_number(effect, "value_per_level", effect_path, errors)


static func _validate_skills(
	config: Dictionary, professions_config: Dictionary, errors: Array[String]
) -> void:
	_validate_id_array(config.get("skills"), "skills.skills", errors)
	var status_ids := _validate_id_array(config.get("statuses"), "skills.statuses", errors)
	var profession_ids := _id_set(professions_config.get("professions"))
	var profession_slots: Dictionary = {}
	var skills_value: Variant = config.get("skills")
	if typeof(skills_value) == TYPE_ARRAY:
		var skills: Array = skills_value
		for index in range(skills.size()):
			if typeof(skills[index]) != TYPE_DICTIONARY:
				continue
			var skill: Dictionary = skills[index]
			var path := "skills.skills[%d]" % index
			var behavior_type := String(skill.get("behavior_type", ""))
			var exact_fields: Array[String] = [
				"id",
				"display_name_zh",
				"profession_id",
				"slot_id",
				"behavior_type",
				"cast_priority",
				"cooldown_seconds",
			]
			if behavior_type == "damage":
				exact_fields.append_array(
					["damage_coefficient", "hit_count", "can_crit"]
				)
				if skill.has("status_on_hit_id"):
					exact_fields.append("status_on_hit_id")
			elif behavior_type in [
				"self_stat_buff",
				"target_player_damage_taken_debuff",
			]:
				exact_fields.append_array(
					[
						"duration_seconds",
						"effect_stat_id",
						"effect_operation",
						"effect_value",
						"stacking_rule",
					]
				)
			_require_exact_fields(skill, exact_fields, path, errors)
			_require_non_empty_string(skill, "profession_id", path, errors)
			var profession_id := String(skill.get("profession_id", ""))
			if not profession_id.is_empty() and not profession_ids.has(profession_id):
				errors.append("%s.profession_id: unknown profession '%s'" % [path, profession_id])
			_require_non_empty_string(skill, "slot_id", path, errors)
			var slot_id := String(skill.get("slot_id", ""))
			if not slot_id.is_empty() and not SUPPORTED_SKILL_SLOTS.has(slot_id):
				errors.append("%s.slot_id: unsupported slot '%s'" % [path, slot_id])
			var profession_slot_id := "%s:%s" % [profession_id, slot_id]
			if not profession_id.is_empty() and not slot_id.is_empty():
				if profession_slots.has(profession_slot_id):
					errors.append("%s: duplicate profession/slot '%s'" % [path, profession_slot_id])
				else:
					profession_slots[profession_slot_id] = true
			_require_non_empty_string(skill, "behavior_type", path, errors)
			if (
				not behavior_type.is_empty()
				and not SUPPORTED_SKILL_BEHAVIOR_TYPES.has(behavior_type)
			):
				errors.append(
					"%s.behavior_type: unsupported behavior '%s'"
					% [path, behavior_type]
				)
			_require_integer_at_least(skill, "cast_priority", path, 0, errors)
			_require_positive_number(skill, "cooldown_seconds", path, errors)
			if behavior_type == "damage":
				if slot_id != "primary":
					errors.append("%s: damage behavior must use primary slot" % path)
				_require_non_negative_number(skill, "damage_coefficient", path, errors)
				_require_integer_at_least(skill, "hit_count", path, 1, errors)
				_require_bool(skill, "can_crit", path, errors)
			if skill.has("status_on_hit_id"):
				_require_non_empty_string(skill, "status_on_hit_id", path, errors)
				var status_id := String(skill.get("status_on_hit_id", ""))
				if not status_id.is_empty() and not status_ids.has(status_id):
					errors.append("%s.status_on_hit_id: unknown status '%s'" % [path, status_id])
			if behavior_type != "damage":
				if slot_id != "secondary":
					errors.append("%s: setup behavior must use secondary slot" % path)
				_require_positive_number(skill, "duration_seconds", path, errors)
				_require_non_empty_string(skill, "effect_stat_id", path, errors)
				var effect_stat_id := String(skill.get("effect_stat_id", ""))
				var allowed_effect_stat_ids := (
					["atk", "haste"]
					if behavior_type == "self_stat_buff"
					else ["player_damage_taken_multiplier"]
				)
				if (
					not effect_stat_id.is_empty()
					and not allowed_effect_stat_ids.has(effect_stat_id)
				):
					errors.append(
						"%s.effect_stat_id: unsupported effect stat '%s'"
						% [path, effect_stat_id]
					)
				_require_non_empty_string(skill, "effect_operation", path, errors)
				var effect_operation := String(skill.get("effect_operation", ""))
				if (
					not effect_operation.is_empty()
					and not SUPPORTED_SKILL_EFFECT_OPERATIONS.has(effect_operation)
				):
					errors.append(
						"%s.effect_operation: unsupported operation '%s'"
						% [path, effect_operation]
					)
				_require_positive_number(skill, "effect_value", path, errors)
				_require_non_empty_string(skill, "stacking_rule", path, errors)
				if String(skill.get("stacking_rule", "")) != "refresh":
					errors.append("%s.stacking_rule: expected 'refresh'" % path)
	var statuses_value: Variant = config.get("statuses")
	if typeof(statuses_value) != TYPE_ARRAY:
		return
	var statuses: Array = statuses_value
	for index in range(statuses.size()):
		if typeof(statuses[index]) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = statuses[index]
		var path := "skills.statuses[%d]" % index
		_require_non_empty_string(status, "type", path, errors)
		if String(status.get("type", "")) != "damage_over_time":
			errors.append("%s.type: M1 only supports 'damage_over_time'" % path)
		_require_positive_number(status, "duration_seconds", path, errors)
		_require_positive_number(status, "tick_interval_seconds", path, errors)
		if (
			_is_number(status.get("duration_seconds"))
			and _is_number(status.get("tick_interval_seconds"))
			and float(status["duration_seconds"]) < float(status["tick_interval_seconds"])
		):
			errors.append("%s: duration_seconds must be at least tick_interval_seconds" % path)
		_require_non_negative_number(status, "damage_coefficient", path, errors)
		_require_bool(status, "can_crit", path, errors)
		for stat_key in ["source_stat_id", "penetration_stat_id"]:
			_require_non_empty_string(status, stat_key, path, errors)
			var stat_id := String(status.get(stat_key, ""))
			if not stat_id.is_empty() and not SUPPORTED_STAT_IDS.has(stat_id):
				errors.append("%s.%s: unsupported stat '%s'" % [path, stat_key, stat_id])
		_validate_supported_stat_id_array(
			status.get("multiplier_stat_ids"), path + ".multiplier_stat_ids", errors
		)
		_require_non_empty_string(status, "stacking_rule", path, errors)
		if String(status.get("stacking_rule", "")) != "refresh":
			errors.append("%s.stacking_rule: M1 only supports 'refresh'" % path)
		_require_bool(status, "refresh_resets_next_tick", path, errors)


static func _validate_supported_stat_id_array(
	value: Variant, path: String, errors: Array[String]
) -> void:
	if typeof(value) != TYPE_ARRAY:
		errors.append("%s: expected an array" % path)
		return
	var stat_ids: Array = value
	var seen: Dictionary = {}
	for index in range(stat_ids.size()):
		if typeof(stat_ids[index]) != TYPE_STRING or String(stat_ids[index]).is_empty():
			errors.append("%s[%d]: expected a non-empty string" % [path, index])
			continue
		var stat_id := String(stat_ids[index])
		if not SUPPORTED_STAT_IDS.has(stat_id):
			errors.append("%s[%d]: unsupported stat '%s'" % [path, index, stat_id])
		if seen.has(stat_id):
			errors.append("%s[%d]: duplicate stat '%s'" % [path, index, stat_id])
		else:
			seen[stat_id] = true


static func _validate_cross_config(
	stages_config: Dictionary,
	equipment_config: Dictionary,
	affixes_config: Dictionary,
	loot_config: Dictionary,
	progression_config: Dictionary,
	resource_ids: Dictionary,
	boss_mechanic_ids: Dictionary,
	errors: Array[String]
) -> void:
	_validate_boss_mechanic_stage_references(
		stages_config, boss_mechanic_ids, errors
	)
	var quality_ids := _id_set(equipment_config.get("qualities"))
	_validate_dictionary_key_correspondence(
		_as_dictionary(loot_config.get("quality_weights", {})),
		quality_ids,
		"loot.quality_weights",
		"equipment quality",
		errors
	)
	var minimum_quality := String(
		_as_dictionary(loot_config.get("boss_first_kill", {})).get("minimum_quality", "")
	)
	if not minimum_quality.is_empty() and not quality_ids.has(minimum_quality):
		errors.append(
			"loot.boss_first_kill.minimum_quality: unknown equipment quality '%s'"
			% minimum_quality
		)
	var stage_enemy_types: Dictionary = {}
	var generated_item_levels: Dictionary = {}
	var stages_value: Variant = stages_config.get("stages")
	if typeof(stages_value) == TYPE_ARRAY:
		for stage_value in stages_value:
			if typeof(stage_value) != TYPE_DICTIONARY:
				continue
			var stage: Dictionary = stage_value
			var enemy_type_id := String(stage.get("enemy_type_id", ""))
			if not enemy_type_id.is_empty():
				stage_enemy_types[enemy_type_id] = true
			if (
				_is_integer_value(stage.get("item_level_min"))
				and _is_integer_value(stage.get("item_level_max"))
				and int(stage["item_level_min"]) <= int(stage["item_level_max"])
			):
				for item_level in range(
					int(stage["item_level_min"]), int(stage["item_level_max"]) + 1
				):
					generated_item_levels[item_level] = true
	_validate_dictionary_key_correspondence(
		_as_dictionary(loot_config.get("drops", {})),
		stage_enemy_types,
		"loot.drops",
		"stage enemy type",
		errors
	)
	_validate_dictionary_key_correspondence(
		_as_dictionary(loot_config.get("item_level_offsets", {})),
		stage_enemy_types,
		"loot.item_level_offsets",
		"stage enemy type",
		errors
	)
	_validate_generated_item_level_coverage(
		generated_item_levels, affixes_config.get("tiers"), errors
	)
	_validate_major_material_sources(
		progression_config, stages_config, resource_ids, errors
	)


static func _validate_boss_mechanic_stage_references(
	stages_config: Dictionary,
	boss_mechanic_ids: Dictionary,
	errors: Array[String]
) -> void:
	var stages_value: Variant = stages_config.get("stages")
	if typeof(stages_value) != TYPE_ARRAY:
		return
	var boss_stage_count := 0
	var referenced_mechanic_ids: Dictionary = {}
	var stages: Array = stages_value
	for index in range(stages.size()):
		var stage_value: Variant = stages[index]
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		var path := "stages.stages[%d]" % index
		var enemy_type_id := String(stage.get("enemy_type_id", ""))
		if enemy_type_id != "boss":
			if stage.has("boss_mechanic_id"):
				errors.append(
					"%s.boss_mechanic_id: only Boss stages may define a Boss mechanic"
					% path
				)
			continue
		boss_stage_count += 1
		_require_non_empty_string(
			stage, "enemy_display_name_zh", path, errors
		)
		_require_non_empty_string(stage, "boss_mechanic_id", path, errors)
		var mechanic_id := String(stage.get("boss_mechanic_id", ""))
		if mechanic_id.is_empty():
			continue
		if not boss_mechanic_ids.has(mechanic_id):
			errors.append(
				"%s.boss_mechanic_id: unknown Boss mechanic '%s'"
				% [path, mechanic_id]
			)
		if referenced_mechanic_ids.has(mechanic_id):
			errors.append(
				"%s.boss_mechanic_id: Boss mechanic '%s' is already assigned to another Boss stage"
				% [path, mechanic_id]
			)
		else:
			referenced_mechanic_ids[mechanic_id] = true
	if boss_stage_count != 5:
		errors.append(
			"stages.stages: expected the current content baseline of 5 Boss stages; got %d"
			% boss_stage_count
		)


static func _validate_major_material_sources(
	progression_config: Dictionary,
	stages_config: Dictionary,
	resource_ids: Dictionary,
	errors: Array[String]
) -> void:
	var available_material_ids: Dictionary = {}
	var stages_value: Variant = stages_config.get("stages")
	if typeof(stages_value) == TYPE_ARRAY:
		for stage_value in stages_value:
			if typeof(stage_value) != TYPE_DICTIONARY:
				continue
			var stage: Dictionary = stage_value
			if String(stage.get("enemy_type_id", "")) != "boss":
				continue
			var rewards_value: Variant = stage.get(
				"first_progression_clear_material_rewards", []
			)
			if typeof(rewards_value) != TYPE_ARRAY:
				continue
			for reward_value in rewards_value:
				if typeof(reward_value) != TYPE_DICTIONARY:
					continue
				var reward: Dictionary = reward_value
				var resource_id := String(reward.get("resource_id", ""))
				if (
					resource_ids.has(resource_id)
					and _is_integer_value(reward.get("amount"))
					and int(reward["amount"]) > 0
				):
					available_material_ids[resource_id] = true
	var cultivation := _as_dictionary(progression_config.get("cultivation", {}))
	var requirements := _as_dictionary(cultivation.get("major_breakthrough", {}))
	for source_realm_value in requirements:
		var source_realm_id := String(source_realm_value)
		var requirement_value: Variant = requirements[source_realm_value]
		if typeof(requirement_value) != TYPE_DICTIONARY:
			continue
		var requirement: Dictionary = requirement_value
		var materials_value: Variant = requirement.get("required_materials")
		if typeof(materials_value) != TYPE_ARRAY:
			continue
		for material_value in materials_value:
			if typeof(material_value) != TYPE_DICTIONARY:
				continue
			var resource_id := String((material_value as Dictionary).get("resource_id", ""))
			if resource_ids.has(resource_id) and not available_material_ids.has(resource_id):
				errors.append(
					"progression.cultivation.major_breakthrough.%s.required_materials: resource '%s' has no valid Boss first progression clear source"
					% [source_realm_id, resource_id]
				)


static func _validate_material_array(
	value: Variant,
	path: String,
	resource_ids: Dictionary,
	errors: Array[String]
) -> Dictionary:
	var material_ids: Dictionary = {}
	if typeof(value) != TYPE_ARRAY:
		errors.append("%s: expected an array" % path)
		return material_ids
	var materials: Array = value
	for index in range(materials.size()):
		var material_value: Variant = materials[index]
		if typeof(material_value) != TYPE_DICTIONARY:
			errors.append("%s[%d]: expected an object" % [path, index])
			continue
		var material: Dictionary = material_value
		var material_path := "%s[%d]" % [path, index]
		_require_non_empty_string(material, "resource_id", material_path, errors)
		_require_integer_at_least(material, "amount", material_path, 1, errors)
		var resource_id := String(material.get("resource_id", ""))
		if resource_id.is_empty():
			continue
		if not resource_ids.has(resource_id):
			errors.append("%s.resource_id: unknown resource '%s'" % [material_path, resource_id])
		if material_ids.has(resource_id):
			errors.append("%s.resource_id: duplicate resource '%s'" % [material_path, resource_id])
		else:
			material_ids[resource_id] = true
	return material_ids


static func _validate_generated_item_level_coverage(
	generated_item_levels: Dictionary, tiers_value: Variant, errors: Array[String]
) -> void:
	if typeof(tiers_value) != TYPE_ARRAY:
		return
	var tiers: Array = tiers_value
	for item_level_value in generated_item_levels:
		var item_level := int(item_level_value)
		var coverage_count := 0
		for tier_value in tiers:
			if typeof(tier_value) != TYPE_DICTIONARY:
				continue
			var tier: Dictionary = tier_value
			if (
				_is_integer_value(tier.get("item_level_min"))
				and _is_integer_value(tier.get("item_level_max"))
				and item_level >= int(tier["item_level_min"])
				and item_level <= int(tier["item_level_max"])
			):
				coverage_count += 1
		if coverage_count != 1:
			errors.append(
				"affixes.tiers: generated ItemLevel %d must be covered by exactly one tier; got %d"
				% [item_level, coverage_count]
			)


static func _validate_dictionary_key_correspondence(
	entries: Dictionary,
	expected_ids: Dictionary,
	path: String,
	expected_label: String,
	errors: Array[String]
) -> void:
	for expected_id_value in expected_ids:
		var expected_id := String(expected_id_value)
		if not entries.has(expected_id):
			errors.append("%s: missing %s '%s'" % [path, expected_label, expected_id])
	for entry_id_value in entries:
		var entry_id := String(entry_id_value)
		if not expected_ids.has(entry_id):
			errors.append("%s.%s: unknown %s" % [path, entry_id, expected_label])


static func _validate_id_array(
	value: Variant,
	path: String,
	errors: Array[String],
	require_non_empty: bool = true
) -> Dictionary:
	var ids: Dictionary = {}
	if typeof(value) != TYPE_ARRAY:
		errors.append("%s: expected an array" % path)
		return ids
	var entries: Array = value
	if require_non_empty and entries.is_empty():
		errors.append("%s: must not be empty" % path)
	for index in range(entries.size()):
		var entry_value: Variant = entries[index]
		if typeof(entry_value) != TYPE_DICTIONARY:
			errors.append("%s[%d]: expected an object" % [path, index])
			continue
		var entry: Dictionary = entry_value
		var entry_path := "%s[%d]" % [path, index]
		_require_non_empty_string(entry, "id", entry_path, errors)
		var entry_id := String(entry.get("id", ""))
		if entry_id.is_empty():
			continue
		if ids.has(entry_id):
			errors.append("%s.id: duplicate id '%s'" % [entry_path, entry_id])
		else:
			ids[entry_id] = true
	return ids


static func _require_exact_id_set(
	actual_ids: Dictionary,
	expected_ids: Array[String],
	path: String,
	errors: Array[String]
) -> void:
	if actual_ids.size() != expected_ids.size():
		errors.append("%s: expected exactly %d IDs" % [path, expected_ids.size()])
	for expected_id in expected_ids:
		if not actual_ids.has(expected_id):
			errors.append("%s: missing required id '%s'" % [path, expected_id])
	for actual_id_value in actual_ids:
		var actual_id := String(actual_id_value)
		if not actual_id in expected_ids:
			errors.append("%s: unexpected id '%s'" % [path, actual_id])


static func _require_exact_fields(
	container: Dictionary,
	expected_fields: Array[String],
	path: String,
	errors: Array[String]
) -> void:
	var expected: Dictionary = {}
	for field_id in expected_fields:
		expected[field_id] = true
		if not container.has(field_id):
			errors.append("%s.%s: missing required field" % [path, field_id])
	for field_id_value in container:
		var field_id := String(field_id_value)
		if not expected.has(field_id):
			errors.append("%s.%s: unexpected field" % [path, field_id])


static func _id_set(value: Variant) -> Dictionary:
	var ids: Dictionary = {}
	if typeof(value) != TYPE_ARRAY:
		return ids
	for entry_value in value:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		var entry_id := String(entry.get("id", ""))
		if not entry_id.is_empty():
			ids[entry_id] = true
	return ids


static func _require_dictionary(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	if not container.has(key) or typeof(container[key]) != TYPE_DICTIONARY:
		errors.append("%s.%s: expected an object" % [path, key])


static func _require_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	if not container.has(key) or not _is_number(container[key]):
		errors.append("%s.%s: expected a number" % [path, key])


static func _require_finite_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_number(container, key, path, errors)
	if container.has(key) and _is_number(container[key]) and not is_finite(
		float(container[key])
	):
		errors.append("%s.%s: must be finite" % [path, key])


static func _require_non_negative_finite_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_finite_number(container, key, path, errors)
	if _is_finite_number(container.get(key)) and float(container[key]) < 0.0:
		errors.append("%s.%s: must not be negative" % [path, key])


static func _require_positive_finite_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_finite_number(container, key, path, errors)
	if _is_finite_number(container.get(key)) and float(container[key]) <= 0.0:
		errors.append("%s.%s: must be greater than zero" % [path, key])


static func _require_finite_ratio(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_finite_number(container, key, path, errors)
	if not _is_finite_number(container.get(key)):
		return
	var value := float(container[key])
	if value < 0.0 or value > 1.0:
		errors.append("%s.%s: expected a value in [0, 1]" % [path, key])


static func _require_finite_integer_at_least(
	container: Dictionary,
	key: String,
	path: String,
	minimum: int,
	errors: Array[String]
) -> void:
	if not container.has(key) or not _is_finite_number(container[key]):
		if container.has(key) and _is_number(container[key]):
			errors.append("%s.%s: must be finite" % [path, key])
		else:
			errors.append("%s.%s: expected an integer" % [path, key])
		return
	if not _is_integer_value(container[key]):
		errors.append("%s.%s: expected an integer" % [path, key])
		return
	if int(container[key]) < minimum:
		errors.append(
			"%s.%s: expected a value of at least %d" % [path, key, minimum]
		)


static func _require_non_negative_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_number(container, key, path, errors)
	if container.has(key) and _is_number(container[key]) and float(container[key]) < 0.0:
		errors.append("%s.%s: must not be negative" % [path, key])


static func _require_positive_number(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_number(container, key, path, errors)
	if container.has(key) and _is_number(container[key]) and float(container[key]) <= 0.0:
		errors.append("%s.%s: must be greater than zero" % [path, key])


static func _require_ratio(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	_require_number(container, key, path, errors)
	if not container.has(key) or not _is_number(container[key]):
		return
	var value := float(container[key])
	if value < 0.0 or value > 1.0:
		errors.append("%s.%s: expected a value in [0, 1]" % [path, key])


static func _require_integer(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	if not container.has(key) or not _is_integer_value(container[key]):
		errors.append("%s.%s: expected an integer" % [path, key])


static func _require_integer_at_least(
	container: Dictionary,
	key: String,
	path: String,
	minimum: int,
	errors: Array[String]
) -> void:
	_require_integer(container, key, path, errors)
	if container.has(key) and _is_integer_value(container[key]) and int(container[key]) < minimum:
		errors.append("%s.%s: expected a value of at least %d" % [path, key, minimum])


static func _validate_minimum_not_above_maximum(
	container: Dictionary,
	minimum_key: String,
	maximum_key: String,
	path: String,
	errors: Array[String]
) -> void:
	if not _is_number(container.get(minimum_key)) or not _is_number(container.get(maximum_key)):
		return
	if float(container[minimum_key]) > float(container[maximum_key]):
		errors.append("%s: %s must not exceed %s" % [path, minimum_key, maximum_key])


static func _require_non_empty_string(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	if not container.has(key) or typeof(container[key]) != TYPE_STRING:
		errors.append("%s.%s: expected a string" % [path, key])
	elif String(container[key]).is_empty():
		errors.append("%s.%s: must not be empty" % [path, key])


static func _require_bool(
	container: Dictionary, key: String, path: String, errors: Array[String]
) -> void:
	if not container.has(key) or typeof(container[key]) != TYPE_BOOL:
		errors.append("%s.%s: expected a boolean" % [path, key])


static func _as_dictionary(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_finite_number(value: Variant) -> bool:
	return _is_number(value) and is_finite(float(value))


static func _is_integer_value(value: Variant) -> bool:
	return _is_finite_number(value) and is_equal_approx(
		float(value), roundf(float(value))
	)


static func _is_rgb_hex_color(color: String) -> bool:
	if color.length() != 7 or color[0] != "#":
		return false
	for index in range(1, color.length()):
		var code := color.unicode_at(index)
		var is_digit := code >= 48 and code <= 57
		var is_upper_hex := code >= 65 and code <= 70
		var is_lower_hex := code >= 97 and code <= 102
		if not is_digit and not is_upper_hex and not is_lower_hex:
			return false
	return true
