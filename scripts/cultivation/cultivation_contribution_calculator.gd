class_name CultivationContributionCalculator
extends RefCounted

const ALLOWED_EFFECT_IDS: Array[String] = [
	"hp_percent",
	"defense_percent",
	"skill_damage",
	"profession_exp_gain",
	"penetration_flat",
	"crit_heal_max_hp_ratio",
	"haste",
]

var _rules


func _init(rules = null) -> void:
	_rules = rules


func is_valid() -> bool:
	return (
		_object_has_methods(
			_rules,
			[
				"is_valid",
				"get_technique",
				"get_pill",
				"is_technique_qualified",
				"profession_path_multiplier",
			],
		)
		and bool(_rules.call("is_valid"))
	)


func calculate(cultivation: Dictionary) -> Dictionary:
	if not is_valid():
		return {}
	var techniques_value: Variant = cultivation.get("techniques")
	var equipped_value: Variant = cultivation.get(
		"equipped_inheritance_technique_ids"
	)
	var pill_counts_value: Variant = cultivation.get("pill_consumed_counts")
	if (
		typeof(techniques_value) != TYPE_DICTIONARY
		or typeof(equipped_value) != TYPE_ARRAY
		or typeof(pill_counts_value) != TYPE_DICTIONARY
	):
		return {}
	var contribution := _empty_contribution()
	for technique_id in [
		"body_tempering_art", "bone_forging_art", "dao_comprehension_art"
	]:
		if not _accumulate_technique(
			contribution, techniques_value as Dictionary, technique_id
		):
			return {}
	for technique_id_value in equipped_value as Array:
		if technique_id_value == null:
			continue
		if typeof(technique_id_value) != TYPE_STRING:
			return {}
		if not bool(
			_rules.call(
				"is_technique_qualified", cultivation, String(technique_id_value)
			)
		):
			return {}
		if not _accumulate_technique(
			contribution,
			techniques_value as Dictionary,
			String(technique_id_value)
		):
			return {}
	for pill_id in ["body_tempering_pill", "bone_forging_pill"]:
		var count_value: Variant = (pill_counts_value as Dictionary).get(pill_id)
		var pill: Dictionary = _rules.call("get_pill", pill_id)
		if typeof(count_value) != TYPE_INT or int(count_value) < 0 or pill.is_empty():
			return {}
		var effect_id := _pill_effect_id(String(pill.get("effect_type", "")))
		if effect_id.is_empty():
			return {}
		contribution[effect_id] = float(contribution[effect_id]) + (
			int(count_value) * float(pill.get("value_per_consumption", 0.0))
		)
	return contribution.duplicate(true)


func profession_exp_multiplier(cultivation: Dictionary) -> float:
	var contribution := calculate(cultivation)
	if contribution.is_empty():
		return -1.0
	var path_multiplier := float(
		_rules.call("profession_path_multiplier", cultivation)
	)
	var multiplier := path_multiplier * (
		1.0 + float(contribution.get("profession_exp_gain", 0.0))
	)
	return multiplier if is_finite(multiplier) and multiplier > 0.0 else -1.0


func _accumulate_technique(
	contribution: Dictionary, techniques: Dictionary, technique_id: String
) -> bool:
	var state_value: Variant = techniques.get(technique_id)
	var technique: Dictionary = _rules.call("get_technique", technique_id)
	if typeof(state_value) != TYPE_DICTIONARY or technique.is_empty():
		return false
	var level_value: Variant = (state_value as Dictionary).get("level")
	if typeof(level_value) != TYPE_INT or int(level_value) < 0:
		return false
	var level := int(level_value)
	if String(technique.get("category", "")) == "inheritance" and level <= 0:
		return false
	for effect_value in technique.get("effects", []) as Array:
		if typeof(effect_value) != TYPE_DICTIONARY:
			return false
		var effect: Dictionary = effect_value
		var effect_id := String(effect.get("effect_id", ""))
		if not effect_id in ALLOWED_EFFECT_IDS:
			return false
		var amount := float(effect.get("value_per_level", 0.0)) * level
		if not is_finite(amount):
			return false
		contribution[effect_id] = float(contribution[effect_id]) + amount
	return true


static func _empty_contribution() -> Dictionary:
	var result: Dictionary = {}
	for effect_id in ALLOWED_EFFECT_IDS:
		result[effect_id] = 0.0
	return result


static func _pill_effect_id(effect_type: String) -> String:
	match effect_type:
		"hp_percent_per_consumption":
			return "hp_percent"
		"defense_percent_per_consumption":
			return "defense_percent"
		_:
			return ""


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(StringName(method_name)):
			return false
	return true
