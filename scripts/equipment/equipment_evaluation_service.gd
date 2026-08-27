class_name EquipmentEvaluationService
extends RefCounted

const EquipmentEvaluationResultScript = preload(
	"res://scripts/equipment/equipment_evaluation_result.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const ERROR_INVALID_DEPENDENCIES := "invalid_dependencies"
const ERROR_COMPARISON_UNAVAILABLE := "comparison_unavailable"
const ERROR_INVALID_PROFESSION := "invalid_profession"
const ERROR_PRIMARY_SKILL_UNAVAILABLE := "primary_skill_unavailable"
const ERROR_INVALID_PRIMARY_SKILL := "invalid_primary_skill"
const ERROR_INVALID_FINAL_STATS := "invalid_final_stats"
const ERROR_INVALID_COMPARISON := "invalid_comparison"
const ERROR_UNDEFINED_PERCENT_DELTA := "undefined_percent_delta"
const ERROR_NON_FINITE_RESULT := "non_finite_result"
const ERROR_LEGENDARY_RULE_UNAVAILABLE := "legendary_rule_unavailable"

const LEGENDARY_RULE_FEATURE_ID := "legendary_rule"
const LEGENDARY_RULE_SYNERGY := "legendary_rule_synergy"

const _CORE_STAT_FIELDS := [
	"hp",
	"atk",
	"def",
	"aps",
	"crit_rate",
	"crit_damage_multiplier",
	"penetration",
	"haste",
]
const _MULTIPLIER_TRAITS := [
	{
		"id": "basic_attack_damage",
		"field": "basic_attack_damage_multiplier",
		"relevance": "basic_attack",
	},
	{
		"id": "skill_damage",
		"field": "skill_damage_multiplier",
		"relevance": "skill",
	},
	{
		"id": "burn_damage",
		"field": "burn_damage_multiplier",
		"relevance": "burn",
	},
	{
		"id": "boss_damage",
		"field": "boss_damage_multiplier",
		"relevance": "player_damage",
	},
	{
		"id": "full_hp_damage",
		"field": "full_hp_damage_multiplier",
		"relevance": "player_damage",
	},
	{
		"id": "low_hp_damage",
		"field": "low_hp_damage_multiplier",
		"relevance": "player_damage",
	},
]
const _CRIT_HEAL_TRAIT_ID := "crit_heal"
const _CRIT_HEAL_FIELD := "crit_heal_max_hp_ratio"

var _character_state
var _comparison_service
var _combat_math
var _skill_repository
var _feature_unlock_resolver
var _equipment_loadout
var _affix_repository
var _evaluation_config: Dictionary = {}


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_comparison_service = dependencies.get("equipment_comparison_service")
	_combat_math = dependencies.get("combat_math")
	_skill_repository = dependencies.get("skill_repository")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_equipment_loadout = dependencies.get("equipment_loadout")
	_affix_repository = dependencies.get("affix_repository")
	_evaluation_config = _dictionary_copy(
		dependencies.get("equipment_evaluation")
	)


func is_valid() -> bool:
	return (
		_object_has_property(_character_state, "profession_id")
		and _object_has_methods(
			_comparison_service, ["is_valid", "preview", "get_last_error"]
		)
		and bool(_comparison_service.call("is_valid"))
		and _object_has_methods(
			_combat_math,
			[
				"battle_power",
				"effective_hp",
				"real_cooldown",
				"capped_attacks_per_second",
				"capped_crit_rate",
				"penetration_factor",
			]
		)
		and _object_has_methods(_skill_repository, ["get_primary_skill"])
		and _configuration_error().is_empty()
	)


func evaluate(candidate_equipment):
	var data := _base_result_data(candidate_equipment)
	if not is_valid():
		return _failure(
			data,
			ERROR_INVALID_DEPENDENCIES,
			"EquipmentEvaluationService dependencies or policy are invalid",
		)

	var profession_id := String(_character_state.get("profession_id"))
	data["profession_id"] = profession_id
	if profession_id.is_empty():
		return _failure(
			data, ERROR_INVALID_PROFESSION, "Current profession_id is empty"
		)

	var primary_skill_value: Variant = _skill_repository.call(
		"get_primary_skill", profession_id
	)
	if typeof(primary_skill_value) != TYPE_DICTIONARY:
		return _failure(
			data,
			ERROR_PRIMARY_SKILL_UNAVAILABLE,
			"SkillRepository returned a non-Dictionary primary skill",
		)
	var primary_skill: Dictionary = (
		primary_skill_value as Dictionary
	).duplicate(true)
	if primary_skill.is_empty():
		return _failure(
			data,
			ERROR_PRIMARY_SKILL_UNAVAILABLE,
			"Current profession has no formal primary skill",
		)
	data["primary_skill_id"] = String(primary_skill.get("id", ""))
	var skill_error := _primary_skill_error(primary_skill, profession_id)
	if not skill_error.is_empty():
		return _failure(data, ERROR_INVALID_PRIMARY_SKILL, skill_error)

	var comparison_value: Variant = _comparison_service.call(
		"preview", candidate_equipment
	)
	if typeof(comparison_value) != TYPE_DICTIONARY:
		return _failure(
			data,
			ERROR_COMPARISON_UNAVAILABLE,
			"EquipmentComparisonService returned a non-Dictionary result",
		)
	var comparison: Dictionary = (comparison_value as Dictionary).duplicate(true)
	if comparison.is_empty():
		return _failure(
			data,
			ERROR_COMPARISON_UNAVAILABLE,
			String(_comparison_service.call("get_last_error")),
		)
	var comparison_error := _comparison_error(comparison)
	if not comparison_error.is_empty():
		return _failure(data, ERROR_INVALID_COMPARISON, comparison_error)
	_populate_comparison_identity(data, comparison)
	var legendary_context := _legendary_rule_context(
		candidate_equipment, int(data["slot"])
	)
	if not String(legendary_context.get("error", "")).is_empty():
		return _failure(
			data,
			ERROR_LEGENDARY_RULE_UNAVAILABLE,
			String(legendary_context["error"]),
		)
	data.merge(legendary_context, true)

	var current_stats: Dictionary = (
		comparison["current_final_stats"] as Dictionary
	).duplicate(true)
	var preview_stats: Dictionary = (
		comparison["preview_final_stats"] as Dictionary
	).duplicate(true)
	var current_stats_error := _final_stats_error(current_stats)
	if not current_stats_error.is_empty():
		return _failure(
			data,
			ERROR_INVALID_FINAL_STATS,
			"current FinalCombatStats: %s" % current_stats_error,
		)
	var preview_stats_error := _final_stats_error(preview_stats)
	if not preview_stats_error.is_empty():
		return _failure(
			data,
			ERROR_INVALID_FINAL_STATS,
			"preview FinalCombatStats: %s" % preview_stats_error,
		)

	var expected_current_battle_power := int(
		_combat_math.call("battle_power", current_stats)
	)
	var expected_preview_battle_power := int(
		_combat_math.call("battle_power", preview_stats)
	)
	if (
		int(comparison["current_battle_power"])
		!= expected_current_battle_power
		or int(comparison["preview_battle_power"])
		!= expected_preview_battle_power
		or int(comparison["battle_power_delta"])
		!= expected_preview_battle_power - expected_current_battle_power
	):
		return _failure(
			data,
			ERROR_INVALID_COMPARISON,
			"Comparison BattlePower fields differ from CombatMath",
		)

	var current_output := _output_breakdown(current_stats, primary_skill)
	var preview_output := _output_breakdown(preview_stats, primary_skill)
	if current_output.is_empty() or preview_output.is_empty():
		return _failure(
			data,
			ERROR_INVALID_PRIMARY_SKILL,
			"Unable to calculate primary-skill output breakdown",
		)

	data["current_battle_power"] = expected_current_battle_power
	data["preview_battle_power"] = expected_preview_battle_power
	data["battle_power_delta"] = (
		expected_preview_battle_power - expected_current_battle_power
	)
	data["current_output_breakdown"] = current_output
	data["preview_output_breakdown"] = preview_output
	data["current_general_output_index"] = float(
		current_output["general_output_index"]
	)
	data["preview_general_output_index"] = float(
		preview_output["general_output_index"]
	)
	data["current_ehp"] = float(
		_combat_math.call(
			"effective_hp", float(current_stats["hp"]), float(current_stats["def"])
		)
	)
	data["preview_ehp"] = float(
		_combat_math.call(
			"effective_hp", float(preview_stats["hp"]), float(preview_stats["def"])
		)
	)

	var unavailable_metrics: Array[String] = []
	data["battle_power_delta_percent"] = _safe_percent_delta(
		float(data["current_battle_power"]),
		float(data["preview_battle_power"]),
		"battle_power",
		unavailable_metrics,
	)
	data["output_delta_percent"] = _safe_percent_delta(
		float(data["current_general_output_index"]),
		float(data["preview_general_output_index"]),
		"general_output_index",
		unavailable_metrics,
	)
	data["ehp_delta_percent"] = _safe_percent_delta(
		float(data["current_ehp"]),
		float(data["preview_ehp"]),
		"ehp",
		unavailable_metrics,
	)

	var trait_result := _build_trait_data(
		current_stats,
		preview_stats,
		current_output,
		preview_output,
		unavailable_metrics,
	)
	data["current_build_modifiers"] = trait_result["current_modifiers"]
	data["preview_build_modifiers"] = trait_result["preview_modifiers"]
	data["build_traits"] = trait_result["traits"]
	data["synergy_reasons"] = _build_synergy_reasons(
		profession_id,
		current_stats,
		preview_stats,
		String(data["legendary_rule_id"]),
	)
	data["unavailable_metrics"] = unavailable_metrics
	if (
		not unavailable_metrics.is_empty()
		and not bool(data.get("current_slot_empty", false))
	):
		return _failure(
			data,
			ERROR_UNDEFINED_PERCENT_DELTA,
			"Current-to-preview percent delta is undefined for: %s"
			% ", ".join(unavailable_metrics),
		)

	data["evaluation_valid"] = true
	if not _all_numbers_finite(data):
		return _failure(
			data,
			ERROR_NON_FINITE_RESULT,
			"Evaluation produced a non-finite numeric value",
		)
	return EquipmentEvaluationResultScript.new(data)


func _base_result_data(candidate_equipment) -> Dictionary:
	return {
		"evaluation_valid": false,
		"error": "",
		"diagnostic": "",
		"unavailable_metrics": [],
		"candidate_equipment_instance_id": _object_string_property(
			candidate_equipment, "instance_id"
		),
		"profession_id": _object_string_property(
			_character_state, "profession_id"
		),
		"legendary_rule_id": "",
		"legendary_rule_state": "",
		"legendary_rule_duplicate": false,
		"synergy_reasons": [],
	}


func _build_synergy_reasons(
	profession_id: String,
	current_stats: Dictionary,
	preview_stats: Dictionary,
	legendary_rule_id: String
) -> Array[String]:
	var reasons: Array[String] = []
	if _has_profession_passive_synergy(
		profession_id, current_stats, preview_stats
	):
		reasons.append("profession_passive_synergy")
	if (
		_secondary_skill_is_unlocked(profession_id)
		and _has_secondary_skill_synergy(
			profession_id, current_stats, preview_stats
		)
	):
		reasons.append("secondary_skill_synergy")
	if not legendary_rule_id.is_empty():
		reasons.append(LEGENDARY_RULE_SYNERGY)
	return reasons


func _legendary_rule_context(candidate, target_slot: int) -> Dictionary:
	var result := {
		"error": "",
		"legendary_rule_id": "",
		"legendary_rule_state": "",
		"legendary_rule_duplicate": false,
	}
	if (
		not EquipmentInventoryScript.is_equipment_instance(candidate)
		or int(candidate.rarity) != EquipmentRarityScript.LEGENDARY
	):
		return result
	if (
		not _object_has_property(_character_state, "global_layer")
		or not _object_has_methods(
			_feature_unlock_resolver, ["is_valid", "is_unlocked"]
		)
		or not bool(_feature_unlock_resolver.call("is_valid"))
		or not _object_has_methods(_equipment_loadout, ["get_items_by_slot"])
		or not _object_has_methods(
			_affix_repository, ["is_valid", "get_legendary_rule"]
		)
		or not bool(_affix_repository.call("is_valid"))
	):
		result["error"] = "Legendary Rule evaluation dependencies are unavailable"
		return result
	var rule_id := String(candidate.legendary_rule_id)
	var rule_value: Variant = _affix_repository.call("get_legendary_rule", rule_id)
	if (
		rule_id.is_empty()
		or typeof(rule_value) != TYPE_DICTIONARY
		or String((rule_value as Dictionary).get("id", "")) != rule_id
	):
		result["error"] = "Candidate Legendary Rule identity is invalid"
		return result
	var loadout_value: Variant = _equipment_loadout.call("get_items_by_slot")
	if typeof(loadout_value) != TYPE_DICTIONARY:
		result["error"] = "EquipmentLoadout returned an invalid snapshot"
		return result
	var items_by_slot: Dictionary = loadout_value
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			result["error"] = "EquipmentLoadout is missing a formal slot"
			return result
		if slot == target_slot:
			continue
		var equipped: Variant = items_by_slot[slot]
		if equipped == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(equipped):
			result["error"] = "EquipmentLoadout contains an invalid item"
			return result
		if (
			int(equipped.rarity) == EquipmentRarityScript.LEGENDARY
			and String(equipped.legendary_rule_id) == rule_id
		):
			result["legendary_rule_duplicate"] = true
	result["legendary_rule_id"] = rule_id
	result["legendary_rule_state"] = (
		"active"
		if bool(
			_feature_unlock_resolver.call(
				"is_unlocked",
				LEGENDARY_RULE_FEATURE_ID,
				int(_character_state.get("global_layer")),
			)
		)
		else "sealed"
	)
	return result


func _secondary_skill_is_unlocked(profession_id: String) -> bool:
	if (
		not _object_has_property(_character_state, "global_layer")
		or not _object_has_methods(
			_feature_unlock_resolver, ["is_valid", "is_unlocked"]
		)
		or not bool(_feature_unlock_resolver.call("is_valid"))
		or not _object_has_methods(_skill_repository, ["get_secondary_skill"])
	):
		return false
	var secondary_value: Variant = _skill_repository.call(
		"get_secondary_skill", profession_id
	)
	return (
		typeof(secondary_value) == TYPE_DICTIONARY
		and not (secondary_value as Dictionary).is_empty()
		and bool(
			_feature_unlock_resolver.call(
				"is_unlocked",
				"secondary_skill",
				int(_character_state.get("global_layer")),
			)
		)
	)


func _has_profession_passive_synergy(
	profession_id: String,
	current_stats: Dictionary,
	preview_stats: Dictionary
) -> bool:
	match profession_id:
		"warrior":
			return _increased(current_stats, preview_stats, "atk")
		"ranger":
			return _increased(current_stats, preview_stats, "crit_rate")
		"mage":
			return (
				_increased(
					current_stats, preview_stats, "skill_damage_multiplier"
				)
				or _increased(current_stats, preview_stats, "haste")
			)
	return false


func _has_secondary_skill_synergy(
	profession_id: String,
	current_stats: Dictionary,
	preview_stats: Dictionary
) -> bool:
	match profession_id:
		"warrior":
			return _increased(current_stats, preview_stats, "atk")
		"ranger":
			for stat_id in [
				"atk",
				"basic_attack_damage_multiplier",
				"skill_damage_multiplier",
				"burn_damage_multiplier",
				"boss_damage_multiplier",
				"full_hp_damage_multiplier",
				"low_hp_damage_multiplier",
			]:
				if _increased(current_stats, preview_stats, stat_id):
					return true
		"mage":
			return (
				_increased(current_stats, preview_stats, "haste")
				or _increased(
					current_stats, preview_stats, "skill_damage_multiplier"
				)
			)
	return false


func _increased(
	current_stats: Dictionary, preview_stats: Dictionary, stat_id: String
) -> bool:
	return (
		_is_finite_non_negative_number(current_stats.get(stat_id))
		and _is_finite_non_negative_number(preview_stats.get(stat_id))
		and float(preview_stats[stat_id])
		> float(current_stats[stat_id]) + _metric_epsilon()
	)


func _populate_comparison_identity(data: Dictionary, comparison: Dictionary) -> void:
	var slot := int(comparison["slot"])
	var current_equipment: Variant = comparison.get("current_equipment")
	var candidate_equipment: Variant = comparison.get("candidate_equipment")
	data["slot"] = slot
	data["slot_id"] = EquipmentSlotScript.to_id(slot)
	data["current_slot_empty"] = current_equipment == null
	data["current_equipment_instance_id"] = _object_string_property(
		current_equipment, "instance_id"
	)
	data["candidate_equipment_instance_id"] = _object_string_property(
		candidate_equipment, "instance_id"
	)


func _output_breakdown(stats: Dictionary, primary_skill: Dictionary) -> Dictionary:
	var attack := float(stats["atk"])
	var capped_aps := float(
		_combat_math.call("capped_attacks_per_second", float(stats["aps"]))
	)
	var capped_crit_rate := float(
		_combat_math.call("capped_crit_rate", float(stats["crit_rate"]))
	)
	var crit_expectation := (
		1.0
		+ capped_crit_rate
		* (float(stats["crit_damage_multiplier"]) - 1.0)
	)
	var basic_per_second := (
		attack
		* capped_aps
		* crit_expectation
		* float(stats["basic_attack_damage_multiplier"])
	)

	var real_cooldown := float(
		_combat_math.call(
			"real_cooldown",
			float(primary_skill["cooldown_seconds"]),
			float(stats["haste"]),
		)
	)
	if real_cooldown <= _metric_epsilon() or not is_finite(real_cooldown):
		return {}
	var direct_coefficient := (
		float(primary_skill["damage_coefficient"])
		* float(primary_skill["hit_count"])
	)
	var direct_skill_per_second := (
		attack
		* direct_coefficient
		* float(stats["skill_damage_multiplier"])
		/ real_cooldown
	)
	if bool(primary_skill["can_crit"]):
		direct_skill_per_second *= crit_expectation

	var burn_tick_frequency := 0.0
	var burn_per_second := 0.0
	var has_burn_source := false
	var burn_can_crit := false
	var burn_multiplier_ids: Array = []
	var status_value: Variant = primary_skill.get("status_on_hit", {})
	if typeof(status_value) == TYPE_DICTIONARY:
		var status: Dictionary = status_value
		if not status.is_empty():
			has_burn_source = float(status["damage_coefficient"]) > 0.0
			burn_can_crit = bool(status["can_crit"])
			burn_multiplier_ids = (status["multiplier_stat_ids"] as Array).duplicate()
			burn_tick_frequency = minf(
				1.0 / float(status["tick_interval_seconds"]),
				(
					float(status["duration_seconds"])
					/ float(status["tick_interval_seconds"])
				)
				/ real_cooldown,
			)
			var burn_multiplier := 1.0
			for multiplier_id_value in burn_multiplier_ids:
				burn_multiplier *= float(stats[String(multiplier_id_value)])
			burn_per_second = (
				float(stats[String(status["source_stat_id"])])
				* float(status["damage_coefficient"])
				* burn_tick_frequency
				* burn_multiplier
			)
			if burn_can_crit:
				burn_per_second *= crit_expectation

	var penetration_factor := float(
		_combat_math.call("penetration_factor", float(stats["penetration"]))
	)
	var general_output_index := (
		basic_per_second + direct_skill_per_second + burn_per_second
	) * penetration_factor
	var has_basic_attack_packet := basic_per_second > _metric_epsilon()
	var has_direct_skill_packet := direct_skill_per_second > _metric_epsilon()
	var has_burn_damage_packet := burn_per_second > _metric_epsilon()
	return {
		"capped_aps": capped_aps,
		"capped_crit_rate": capped_crit_rate,
		"crit_expectation": crit_expectation,
		"real_cooldown_seconds": real_cooldown,
		"direct_coefficient": direct_coefficient,
		"basic_per_second": basic_per_second,
		"direct_skill_per_second": direct_skill_per_second,
		"burn_tick_frequency": burn_tick_frequency,
		"burn_per_second": burn_per_second,
		"penetration_factor": penetration_factor,
		"general_output_index": general_output_index,
		"has_basic_attack_packet": has_basic_attack_packet,
		"has_direct_skill_packet": has_direct_skill_packet,
		"has_burn_source": has_burn_source,
		"has_burn_damage_packet": has_burn_damage_packet,
		"has_player_damage_packet": (
			has_basic_attack_packet
			or has_direct_skill_packet
			or has_burn_damage_packet
		),
		"has_crittable_player_damage_packet": (
			has_basic_attack_packet
			or (has_direct_skill_packet and bool(primary_skill["can_crit"]))
			or (has_burn_damage_packet and burn_can_crit)
		),
		"consumes_basic_attack_damage_multiplier": has_basic_attack_packet,
		"consumes_skill_damage_multiplier": (
			has_direct_skill_packet
			or (
				has_burn_source
				and burn_multiplier_ids.has("skill_damage_multiplier")
			)
		),
		"consumes_burn_damage_multiplier": (
			has_burn_source
			and burn_multiplier_ids.has("burn_damage_multiplier")
		),
	}


func _build_trait_data(
	current_stats: Dictionary,
	preview_stats: Dictionary,
	current_output: Dictionary,
	preview_output: Dictionary,
	unavailable_metrics: Array[String]
) -> Dictionary:
	var current_modifiers: Dictionary = {}
	var preview_modifiers: Dictionary = {}
	var traits: Dictionary = {}
	for definition in _MULTIPLIER_TRAITS:
		var trait_id := String(definition["id"])
		var field_id := String(definition["field"])
		var current_value := float(current_stats[field_id])
		var preview_value := float(preview_stats[field_id])
		var current_relevant := _trait_relevant(
			String(definition["relevance"]), current_output
		)
		var preview_relevant := _trait_relevant(
			String(definition["relevance"]), preview_output
		)
		current_modifiers[field_id] = current_value
		preview_modifiers[field_id] = preview_value
		var relative_delta: Variant = _safe_percent_delta(
			current_value,
			preview_value,
			"build_trait:%s" % trait_id,
			unavailable_metrics,
		)
		traits[trait_id] = {
			"stat_field": field_id,
			"current_value": current_value,
			"preview_value": preview_value,
			"absolute_delta": preview_value - current_value,
			"relative_delta_percent": relative_delta,
			"current_relevant": current_relevant,
			"preview_relevant": preview_relevant,
			"relevant": current_relevant or preview_relevant,
		}

	var current_crit_heal := float(current_stats[_CRIT_HEAL_FIELD])
	var preview_crit_heal := float(preview_stats[_CRIT_HEAL_FIELD])
	var current_crit_heal_relevant := (
		bool(current_output["has_crittable_player_damage_packet"])
		and float(current_output["capped_crit_rate"]) > 0.0
	)
	var preview_crit_heal_relevant := (
		bool(preview_output["has_crittable_player_damage_packet"])
		and float(preview_output["capped_crit_rate"]) > 0.0
	)
	current_modifiers[_CRIT_HEAL_FIELD] = current_crit_heal
	preview_modifiers[_CRIT_HEAL_FIELD] = preview_crit_heal
	traits[_CRIT_HEAL_TRAIT_ID] = {
		"stat_field": _CRIT_HEAL_FIELD,
		"current_value": current_crit_heal,
		"preview_value": preview_crit_heal,
		"absolute_delta": preview_crit_heal - current_crit_heal,
		"relative_delta_percent": null,
		"current_relevant": current_crit_heal_relevant,
		"preview_relevant": preview_crit_heal_relevant,
		"relevant": current_crit_heal_relevant or preview_crit_heal_relevant,
	}
	return {
		"current_modifiers": current_modifiers,
		"preview_modifiers": preview_modifiers,
		"traits": traits,
	}


static func _trait_relevant(relevance_id: String, output: Dictionary) -> bool:
	match relevance_id:
		"basic_attack":
			return bool(output["consumes_basic_attack_damage_multiplier"])
		"skill":
			return bool(output["consumes_skill_damage_multiplier"])
		"burn":
			return bool(output["consumes_burn_damage_multiplier"])
		"player_damage":
			return bool(output["has_player_damage_packet"])
	return false


func _safe_percent_delta(
	current_value: float,
	preview_value: float,
	metric_id: String,
	unavailable_metrics: Array[String]
) -> Variant:
	if (
		not is_finite(current_value)
		or not is_finite(preview_value)
		or current_value <= _metric_epsilon()
	):
		unavailable_metrics.append(metric_id)
		return null
	var delta := preview_value / current_value - 1.0
	if not is_finite(delta):
		unavailable_metrics.append(metric_id)
		return null
	return delta


func _comparison_error(comparison: Dictionary) -> String:
	for key in [
		"slot",
		"current_final_stats",
		"preview_final_stats",
		"current_battle_power",
		"preview_battle_power",
		"battle_power_delta",
	]:
		if not comparison.has(key):
			return "Comparison result is missing '%s'" % key
	if (
		typeof(comparison["slot"]) != TYPE_INT
		or not EquipmentSlotScript.is_valid(int(comparison["slot"]))
	):
		return "Comparison result has an invalid slot"
	if (
		typeof(comparison["current_final_stats"]) != TYPE_DICTIONARY
		or typeof(comparison["preview_final_stats"]) != TYPE_DICTIONARY
	):
		return "Comparison FinalCombatStats must be Dictionaries"
	for key in [
		"current_battle_power", "preview_battle_power", "battle_power_delta"
	]:
		if typeof(comparison[key]) != TYPE_INT:
			return "Comparison field '%s' must be an integer" % key
	return ""


func _final_stats_error(stats: Dictionary) -> String:
	for field_id in _CORE_STAT_FIELDS:
		if not _is_finite_non_negative_number(stats.get(field_id)):
			return "field '%s' must be finite and non-negative" % field_id
	for definition in _MULTIPLIER_TRAITS:
		var field_id := String(definition["field"])
		if (
			not _is_finite_non_negative_number(stats.get(field_id))
			or float(stats[field_id]) <= 0.0
		):
			return "multiplier '%s' must be finite and positive" % field_id
	if not _is_finite_non_negative_number(stats.get(_CRIT_HEAL_FIELD)):
		return "field '%s' must be finite and non-negative" % _CRIT_HEAL_FIELD
	return ""


func _primary_skill_error(skill: Dictionary, profession_id: String) -> String:
	for field_id in ["id", "profession_id", "slot_id"]:
		if (
			typeof(skill.get(field_id)) != TYPE_STRING
			or String(skill[field_id]).is_empty()
		):
			return "Primary skill '%s' must be a non-empty string" % field_id
	if String(skill["profession_id"]) != profession_id:
		return "Primary skill profession does not match current profession"
	if String(skill["slot_id"]) != "primary":
		return "SkillRepository returned a non-primary skill"
	if not _is_finite_positive_number(skill.get("cooldown_seconds")):
		return "Primary skill cooldown must be finite and positive"
	if not _is_finite_non_negative_number(skill.get("damage_coefficient")):
		return "Primary skill damage coefficient must be finite and non-negative"
	if not _is_integer_number(skill.get("hit_count")) or int(skill["hit_count"]) < 1:
		return "Primary skill hit_count must be a positive integer"
	if typeof(skill.get("can_crit")) != TYPE_BOOL:
		return "Primary skill can_crit must be a boolean"

	var status_value: Variant = skill.get("status_on_hit", {})
	if typeof(status_value) != TYPE_DICTIONARY:
		return "Primary skill status_on_hit must be a Dictionary"
	var status: Dictionary = status_value
	if status.is_empty():
		return ""
	if String(status.get("id", "")) != "burn":
		return "M9 V1 only supports the formal burn status"
	if String(status.get("type", "")) != "damage_over_time":
		return "Burn type must be damage_over_time"
	for field_id in ["duration_seconds", "tick_interval_seconds"]:
		if not _is_finite_positive_number(status.get(field_id)):
			return "Burn %s must be finite and positive" % field_id
	if not _is_finite_non_negative_number(status.get("damage_coefficient")):
		return "Burn damage_coefficient must be finite and non-negative"
	if typeof(status.get("can_crit")) != TYPE_BOOL:
		return "Burn can_crit must be a boolean"
	if String(status.get("source_stat_id", "")) != "atk":
		return "Burn source_stat_id must use formal ATK semantics"
	if String(status.get("penetration_stat_id", "")) != "penetration":
		return "Burn penetration_stat_id must use formal PEN semantics"
	var multipliers_value: Variant = status.get("multiplier_stat_ids")
	if typeof(multipliers_value) != TYPE_ARRAY:
		return "Burn multiplier_stat_ids must be an Array"
	var multipliers: Array = multipliers_value
	if (
		multipliers.size() != 2
		or not multipliers.has("skill_damage_multiplier")
		or not multipliers.has("burn_damage_multiplier")
	):
		return "Burn must consume formal skill and burn multipliers"
	if String(status.get("stacking_rule", "")) != "refresh":
		return "M9 V1 burn requires refresh stacking"
	if typeof(status.get("refresh_resets_next_tick")) != TYPE_BOOL:
		return "Burn refresh_resets_next_tick must be a boolean"
	if bool(status["refresh_resets_next_tick"]):
		return "M9 V1 burn refresh must preserve the next tick cadence"
	return ""


func _configuration_error() -> String:
	if _evaluation_config.is_empty():
		return "equipment_evaluation config is empty"
	if not _is_finite_positive_number(
		_evaluation_config.get("metric_epsilon")
	):
		return "equipment_evaluation.metric_epsilon must be positive"
	var thresholds_value: Variant = _evaluation_config.get("thresholds")
	if typeof(thresholds_value) != TYPE_DICTIONARY:
		return "equipment_evaluation.thresholds must be a Dictionary"
	var thresholds: Dictionary = thresholds_value
	for field_id in [
		"noise_percent",
		"meaningful_percent",
		"downgrade_major_percent",
		"strong_percent",
		"conditional_build_percent",
		"crit_heal_absolute",
	]:
		if (
			not _is_finite_positive_number(thresholds.get(field_id))
			or float(thresholds[field_id]) > 1.0
		):
			return "equipment_evaluation threshold '%s' is invalid" % field_id
	return ""


func _metric_epsilon() -> float:
	return float(_evaluation_config.get("metric_epsilon", 0.0))


static func _failure(
	data: Dictionary, error: String, diagnostic: String
):
	data["evaluation_valid"] = false
	data["error"] = error
	data["diagnostic"] = diagnostic
	return EquipmentEvaluationResultScript.new(data)


static func _all_numbers_finite(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			return is_finite(float(value))
		TYPE_DICTIONARY:
			for nested_value in (value as Dictionary).values():
				if not _all_numbers_finite(nested_value):
					return false
		TYPE_ARRAY:
			for nested_value in value as Array:
				if not _all_numbers_finite(nested_value):
					return false
	return true


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true


static func _object_has_property(value: Variant, property_name: String) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for property in value.get_property_list():
		if String(property.get("name", "")) == property_name:
			return true
	return false


static func _object_string_property(value: Variant, property_name: String) -> String:
	if not _object_has_property(value, property_name):
		return ""
	return String(value.get(property_name))


static func _is_finite_non_negative_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and float(value) >= 0.0
	)


static func _is_finite_positive_number(value: Variant) -> bool:
	return _is_finite_non_negative_number(value) and float(value) > 0.0


static func _is_integer_number(value: Variant) -> bool:
	return (
		_is_finite_non_negative_number(value)
		and is_equal_approx(float(value), float(int(value)))
	)
