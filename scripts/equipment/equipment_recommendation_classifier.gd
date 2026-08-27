class_name EquipmentRecommendationClassifier
extends RefCounted

const EquipmentRecommendationResultScript = preload(
	"res://scripts/equipment/equipment_recommendation_result.gd"
)

const STRONG_RECOMMENDATION := "strong_recommendation"
const BUILD_CANDIDATE := "build_candidate"
const SIDEGRADE := "sidegrade"
const CLEAR_DOWNGRADE := "clear_downgrade"

const REASON_FILLS_EMPTY_SLOT := "fills_empty_slot"
const REASON_BATTLE_POWER_UP := "battle_power_up"
const REASON_OUTPUT_UP := "output_up"
const REASON_SURVIVABILITY_UP := "survivability_up"
const REASON_OUTPUT_TRADEOFF := "output_tradeoff"
const REASON_SURVIVABILITY_TRADEOFF := "survivability_tradeoff"
const REASON_BASIC_ATTACK_BUILD := "basic_attack_build"
const REASON_SKILL_BUILD := "skill_build"
const REASON_BURN_BUILD := "burn_build"
const REASON_BOSS_BUILD := "boss_build"
const REASON_FULL_HP_BUILD := "full_hp_build"
const REASON_LOW_HP_BUILD := "low_hp_build"
const REASON_CRIT_HEAL_BUILD := "crit_heal_build"
const REASON_MULTI_CORE_DOWN := "multi_core_down"
const REASON_LEGENDARY_RULE_SYNERGY := "legendary_rule_synergy"
const REASON_EVALUATION_UNAVAILABLE := "evaluation_unavailable"

const ERROR_EVALUATION_UNAVAILABLE := "evaluation_unavailable"
const ERROR_INVALID_CLASSIFICATION_POLICY := "invalid_classification_policy"
const ERROR_INVALID_EVALUATION_RESULT := "invalid_evaluation_result"

# Classification thresholds are gameplay ratios loaded from balance data. This
# implementation-only tolerance absorbs IEEE-754 representation noise at exact
# boundaries without creating a second set of gameplay thresholds.
const _THRESHOLD_COMPARISON_EPSILON := 0.000000001

const _CORE_METRICS := [
	{
		"field": "battle_power_delta_percent",
		"reason": REASON_BATTLE_POWER_UP,
		"tradeoff_reason": REASON_BATTLE_POWER_UP,
		"order": 0,
	},
	{
		"field": "output_delta_percent",
		"reason": REASON_OUTPUT_UP,
		"tradeoff_reason": REASON_OUTPUT_TRADEOFF,
		"order": 1,
	},
	{
		"field": "ehp_delta_percent",
		"reason": REASON_SURVIVABILITY_UP,
		"tradeoff_reason": REASON_SURVIVABILITY_TRADEOFF,
		"order": 2,
	},
]
const _DIRECT_BUILD_TRAITS := [
	{"id": "basic_attack_damage", "reason": REASON_BASIC_ATTACK_BUILD},
	{"id": "skill_damage", "reason": REASON_SKILL_BUILD},
	{"id": "burn_damage", "reason": REASON_BURN_BUILD},
]
const _CONDITIONAL_BUILD_TRAITS := [
	{"id": "boss_damage", "reason": REASON_BOSS_BUILD},
	{"id": "full_hp_damage", "reason": REASON_FULL_HP_BUILD},
	{"id": "low_hp_damage", "reason": REASON_LOW_HP_BUILD},
]
const _REQUIRED_THRESHOLDS := [
	"noise_percent",
	"meaningful_percent",
	"downgrade_major_percent",
	"strong_percent",
	"conditional_build_percent",
	"crit_heal_absolute",
]

var _evaluation_config: Dictionary = {}


func _init(equipment_evaluation: Dictionary = {}) -> void:
	_evaluation_config = equipment_evaluation.duplicate(true)


func is_valid() -> bool:
	return _configuration_error().is_empty()


func classify(evaluation):
	var evaluation_data := _evaluation_dictionary(evaluation)
	var result_data := _base_result_data(evaluation_data)
	var configuration_error := _configuration_error()
	if not configuration_error.is_empty():
		return _invalid_result(
			result_data,
			ERROR_INVALID_CLASSIFICATION_POLICY,
			configuration_error,
		)
	if evaluation_data.is_empty():
		return _invalid_result(
			result_data,
			ERROR_INVALID_EVALUATION_RESULT,
			"Classifier requires an EquipmentEvaluationResult",
		)
	if not bool(evaluation_data.get("evaluation_valid", false)):
		result_data["upstream_evaluation_error"] = String(
			evaluation_data.get("error", "")
		)
		result_data["upstream_evaluation_diagnostic"] = String(
			evaluation_data.get("diagnostic", "")
		)
		result_data["upstream_unavailable_metrics"] = _string_array(
			evaluation_data.get("unavailable_metrics", [])
		)
		return _invalid_result(
			result_data,
			ERROR_EVALUATION_UNAVAILABLE,
			"Upstream equipment evaluation is unavailable",
		)

	# Empty-slot replacement is the formal first rule and does not require
	# current-to-preview percent metrics to be defined.
	if bool(evaluation_data.get("current_slot_empty", false)):
		return _valid_result(
			result_data,
			STRONG_RECOMMENDATION,
			[REASON_FILLS_EMPTY_SLOT],
		)

	var core_result := _core_metric_data(evaluation_data)
	if not bool(core_result["valid"]):
		return _invalid_result(
			result_data,
			ERROR_INVALID_EVALUATION_RESULT,
			String(core_result["diagnostic"]),
		)
	var core_metrics: Array = core_result["metrics"]
	var thresholds: Dictionary = _evaluation_config["thresholds"]

	if _is_strong(core_metrics, thresholds):
		var strong_reasons := _core_improvement_reasons(
			core_metrics, float(thresholds["meaningful_percent"])
		)
		_append_unique(
			strong_reasons,
			_build_trait_reasons(evaluation_data, thresholds),
		)
		_append_unique(
			strong_reasons,
			_core_improvement_reasons(
				core_metrics, float(thresholds["noise_percent"])
			),
		)
		return _valid_result(
			result_data, STRONG_RECOMMENDATION, strong_reasons
		)

	var build_reasons: Array[String] = []
	var tradeoff_reason := _core_tradeoff_reason(core_metrics, thresholds)
	if not tradeoff_reason.is_empty():
		build_reasons.append(tradeoff_reason)
	_append_unique(
		build_reasons, _build_trait_reasons(evaluation_data, thresholds)
	)
	if not build_reasons.is_empty():
		_append_unique(
			build_reasons,
			_core_improvement_reasons(
				core_metrics, float(thresholds["noise_percent"])
			),
		)
		return _valid_result(result_data, BUILD_CANDIDATE, build_reasons)

	if _string_array(evaluation_data.get("synergy_reasons", [])).has(
		REASON_LEGENDARY_RULE_SYNERGY
	):
		return _valid_result(
			result_data,
			BUILD_CANDIDATE,
			[REASON_LEGENDARY_RULE_SYNERGY],
		)

	if _is_clear_downgrade(core_metrics, thresholds):
		var downgrade_reasons: Array[String] = [REASON_MULTI_CORE_DOWN]
		_append_unique(
			downgrade_reasons,
			_core_improvement_reasons(
				core_metrics, float(thresholds["noise_percent"])
			),
		)
		return _valid_result(
			result_data, CLEAR_DOWNGRADE, downgrade_reasons
		)

	return _valid_result(
		result_data,
		SIDEGRADE,
		_core_improvement_reasons(
			core_metrics, float(thresholds["noise_percent"])
		),
	)


func _is_strong(core_metrics: Array, thresholds: Dictionary) -> bool:
	var meaningful := float(thresholds["meaningful_percent"])
	var strong := float(thresholds["strong_percent"])
	var meaningful_improvements := 0
	var has_strong_improvement := false
	for metric in core_metrics:
		var delta := float((metric as Dictionary)["delta"])
		if _meets_at_most(delta, -meaningful):
			return false
		if _meets_at_least(delta, meaningful):
			meaningful_improvements += 1
		if _meets_at_least(delta, strong):
			has_strong_improvement = true
	return meaningful_improvements >= 2 or has_strong_improvement


func _core_tradeoff_reason(
	core_metrics: Array, thresholds: Dictionary
) -> String:
	var strong := float(thresholds["strong_percent"])
	var meaningful := float(thresholds["meaningful_percent"])
	var has_meaningful_decline := false
	for metric in core_metrics:
		if _meets_at_most(
			float((metric as Dictionary)["delta"]), -meaningful
		):
			has_meaningful_decline = true
			break
	if not has_meaningful_decline:
		return ""
	var improvements: Array[Dictionary] = []
	for metric in core_metrics:
		var metric_data: Dictionary = metric
		if _meets_at_least(float(metric_data["delta"]), strong):
			improvements.append(metric_data)
	if improvements.is_empty():
		return ""
	_sort_core_metrics(improvements)
	return String(improvements[0]["tradeoff_reason"])


func _build_trait_reasons(
	evaluation_data: Dictionary, thresholds: Dictionary
) -> Array[String]:
	var reasons: Array[String] = []
	var traits_value: Variant = evaluation_data.get("build_traits")
	if typeof(traits_value) != TYPE_DICTIONARY:
		return reasons
	var traits: Dictionary = traits_value
	for definition in _DIRECT_BUILD_TRAITS:
		if _multiplier_trait_reaches(
			traits,
			String(definition["id"]),
			float(thresholds["strong_percent"]),
		):
			reasons.append(String(definition["reason"]))
	for definition in _CONDITIONAL_BUILD_TRAITS:
		if _multiplier_trait_reaches(
			traits,
			String(definition["id"]),
			float(thresholds["conditional_build_percent"]),
		):
			reasons.append(String(definition["reason"]))
	var crit_heal_value: Variant = traits.get("crit_heal")
	if typeof(crit_heal_value) == TYPE_DICTIONARY:
		var crit_heal: Dictionary = crit_heal_value
		if (
			bool(crit_heal.get("preview_relevant", false))
			and _is_finite_number(crit_heal.get("absolute_delta"))
			and _meets_at_least(
				float(crit_heal["absolute_delta"]),
				float(thresholds["crit_heal_absolute"]),
			)
		):
			reasons.append(REASON_CRIT_HEAL_BUILD)
	return reasons


static func _multiplier_trait_reaches(
	traits: Dictionary, trait_id: String, threshold: float
) -> bool:
	var trait_value: Variant = traits.get(trait_id)
	if typeof(trait_value) != TYPE_DICTIONARY:
		return false
	var trait_data: Dictionary = trait_value
	return (
		bool(trait_data.get("preview_relevant", false))
		and _is_finite_number(trait_data.get("relative_delta_percent"))
		and _meets_at_least(
			float(trait_data["relative_delta_percent"]), threshold
		)
	)


static func _is_clear_downgrade(
	core_metrics: Array, thresholds: Dictionary
) -> bool:
	var major := float(thresholds["downgrade_major_percent"])
	var meaningful := float(thresholds["meaningful_percent"])
	var major_declines := 0
	for metric in core_metrics:
		var delta := float((metric as Dictionary)["delta"])
		if _meets_at_least(delta, meaningful):
			return false
		if _meets_at_most(delta, -major):
			major_declines += 1
	return major_declines >= 2


static func _core_metric_data(evaluation_data: Dictionary) -> Dictionary:
	var metrics: Array[Dictionary] = []
	for definition in _CORE_METRICS:
		var field_id := String(definition["field"])
		var delta_value: Variant = evaluation_data.get(field_id)
		if not _is_finite_number(delta_value):
			return {
				"valid": false,
				"diagnostic": "Evaluation field '%s' must be finite" % field_id,
				"metrics": [],
			}
		var metric: Dictionary = (definition as Dictionary).duplicate(true)
		metric["delta"] = float(delta_value)
		metrics.append(metric)
	return {"valid": true, "diagnostic": "", "metrics": metrics}


static func _core_improvement_reasons(
	core_metrics: Array, minimum_delta: float
) -> Array[String]:
	var improvements: Array[Dictionary] = []
	for metric in core_metrics:
		var metric_data: Dictionary = metric
		if _meets_at_least(float(metric_data["delta"]), minimum_delta):
			improvements.append(metric_data)
	_sort_core_metrics(improvements)
	var reasons: Array[String] = []
	for improvement in improvements:
		reasons.append(String(improvement["reason"]))
	return reasons


static func _sort_core_metrics(metrics: Array[Dictionary]) -> void:
	metrics.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			var left_delta := float(left["delta"])
			var right_delta := float(right["delta"])
			if left_delta != right_delta:
				return left_delta > right_delta
			return int(left["order"]) < int(right["order"])
	)


static func _append_unique(target: Array[String], additions: Array[String]) -> void:
	for reason in additions:
		if not target.has(reason):
			target.append(reason)


static func _valid_result(
	data: Dictionary, classification: String, reasons: Array[String]
):
	_append_unique(
		reasons, _string_array(data.get("synergy_reasons", []))
	)
	data["recommendation_valid"] = true
	data["classification"] = classification
	data["reason_codes"] = reasons.duplicate()
	return EquipmentRecommendationResultScript.new(data)


static func _invalid_result(
	data: Dictionary, error: String, diagnostic: String
):
	data["recommendation_valid"] = false
	data["classification"] = ""
	data["reason_codes"] = [REASON_EVALUATION_UNAVAILABLE]
	data["error"] = error
	data["diagnostic"] = diagnostic
	return EquipmentRecommendationResultScript.new(data)


static func _base_result_data(evaluation_data: Dictionary) -> Dictionary:
	return {
		"recommendation_valid": false,
		"classification": "",
		"reason_codes": [],
		"slot": int(evaluation_data.get("slot", -1)),
		"slot_id": String(evaluation_data.get("slot_id", "")),
		"current_equipment_instance_id": String(
			evaluation_data.get("current_equipment_instance_id", "")
		),
		"candidate_equipment_instance_id": String(
			evaluation_data.get("candidate_equipment_instance_id", "")
		),
		"profession_id": String(evaluation_data.get("profession_id", "")),
		"synergy_reasons": _string_array(
			evaluation_data.get("synergy_reasons", [])
		),
	}


static func _evaluation_dictionary(evaluation) -> Dictionary:
	if (
		typeof(evaluation) != TYPE_OBJECT
		or evaluation == null
		or not evaluation.has_method("to_dictionary")
	):
		return {}
	var value: Variant = evaluation.call("to_dictionary")
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


func _configuration_error() -> String:
	var thresholds_value: Variant = _evaluation_config.get("thresholds")
	if typeof(thresholds_value) != TYPE_DICTIONARY:
		return "equipment_evaluation.thresholds must be a Dictionary"
	var thresholds: Dictionary = thresholds_value
	for threshold_id in _REQUIRED_THRESHOLDS:
		if (
			not _is_finite_number(thresholds.get(threshold_id))
			or float(thresholds[threshold_id]) <= 0.0
			or float(thresholds[threshold_id]) > 1.0
		):
			return "equipment_evaluation threshold '%s' is invalid" % threshold_id
	for pair in [
		["noise_percent", "meaningful_percent"],
		["meaningful_percent", "downgrade_major_percent"],
		["downgrade_major_percent", "strong_percent"],
		["strong_percent", "conditional_build_percent"],
	]:
		if float(thresholds[pair[1]]) < float(thresholds[pair[0]]):
			return "equipment_evaluation threshold '%s' must be at least '%s'" % [
				pair[1], pair[0]
			]
	return ""


static func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(value) == TYPE_ARRAY:
		for entry in value as Array:
			result.append(String(entry))
	return result


static func _is_finite_number(value: Variant) -> bool:
	return (
		typeof(value) in [TYPE_INT, TYPE_FLOAT]
		and is_finite(float(value))
	)


static func _meets_at_least(value: float, threshold: float) -> bool:
	return value + _THRESHOLD_COMPARISON_EPSILON >= threshold


static func _meets_at_most(value: float, threshold: float) -> bool:
	return value - _THRESHOLD_COMPARISON_EPSILON <= threshold
