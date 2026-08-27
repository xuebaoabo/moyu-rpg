class_name EquipmentEvaluationResult
extends RefCounted

# All fields ending in `_percent` use fractional ratios: 0.10 means 10%.
var evaluation_valid: bool = false
var error: String = ""
var diagnostic: String = ""
var unavailable_metrics: Array[String] = []

var slot: int = -1
var slot_id: String = ""
var current_slot_empty: bool = false
var current_equipment_instance_id: String = ""
var candidate_equipment_instance_id: String = ""
var profession_id: String = ""
var primary_skill_id: String = ""
var legendary_rule_id: String = ""
var legendary_rule_state: String = ""
var legendary_rule_duplicate: bool = false

var current_battle_power: int = 0
var preview_battle_power: int = 0
var battle_power_delta: int = 0
var battle_power_delta_percent: Variant = null

var current_general_output_index: float = 0.0
var preview_general_output_index: float = 0.0
var output_delta_percent: Variant = null
var current_output_breakdown: Dictionary = {}
var preview_output_breakdown: Dictionary = {}

var current_ehp: float = 0.0
var preview_ehp: float = 0.0
var ehp_delta_percent: Variant = null

var current_build_modifiers: Dictionary = {}
var preview_build_modifiers: Dictionary = {}
var build_traits: Dictionary = {}
var synergy_reasons: Array[String] = []


func _init(data: Dictionary = {}) -> void:
	evaluation_valid = bool(data.get("evaluation_valid", false))
	error = String(data.get("error", ""))
	diagnostic = String(data.get("diagnostic", ""))
	var unavailable_value: Variant = data.get("unavailable_metrics", [])
	if typeof(unavailable_value) == TYPE_ARRAY:
		for metric_id in unavailable_value as Array:
			unavailable_metrics.append(String(metric_id))

	slot = int(data.get("slot", -1))
	slot_id = String(data.get("slot_id", ""))
	current_slot_empty = bool(data.get("current_slot_empty", false))
	current_equipment_instance_id = String(
		data.get("current_equipment_instance_id", "")
	)
	candidate_equipment_instance_id = String(
		data.get("candidate_equipment_instance_id", "")
	)
	profession_id = String(data.get("profession_id", ""))
	primary_skill_id = String(data.get("primary_skill_id", ""))
	legendary_rule_id = String(data.get("legendary_rule_id", ""))
	legendary_rule_state = String(data.get("legendary_rule_state", ""))
	legendary_rule_duplicate = bool(data.get("legendary_rule_duplicate", false))

	current_battle_power = int(data.get("current_battle_power", 0))
	preview_battle_power = int(data.get("preview_battle_power", 0))
	battle_power_delta = int(data.get("battle_power_delta", 0))
	battle_power_delta_percent = data.get("battle_power_delta_percent")

	current_general_output_index = float(
		data.get("current_general_output_index", 0.0)
	)
	preview_general_output_index = float(
		data.get("preview_general_output_index", 0.0)
	)
	output_delta_percent = data.get("output_delta_percent")
	current_output_breakdown = _dictionary_copy(
		data.get("current_output_breakdown")
	)
	preview_output_breakdown = _dictionary_copy(
		data.get("preview_output_breakdown")
	)

	current_ehp = float(data.get("current_ehp", 0.0))
	preview_ehp = float(data.get("preview_ehp", 0.0))
	ehp_delta_percent = data.get("ehp_delta_percent")

	current_build_modifiers = _dictionary_copy(
		data.get("current_build_modifiers")
	)
	preview_build_modifiers = _dictionary_copy(
		data.get("preview_build_modifiers")
	)
	build_traits = _dictionary_copy(data.get("build_traits"))
	_copy_string_array(data.get("synergy_reasons", []), synergy_reasons)


func is_success() -> bool:
	return evaluation_valid


func to_dictionary() -> Dictionary:
	return {
		"evaluation_valid": evaluation_valid,
		"error": error,
		"diagnostic": diagnostic,
		"unavailable_metrics": unavailable_metrics.duplicate(),
		"slot": slot,
		"slot_id": slot_id,
		"current_slot_empty": current_slot_empty,
		"current_equipment_instance_id": current_equipment_instance_id,
		"candidate_equipment_instance_id": candidate_equipment_instance_id,
		"profession_id": profession_id,
		"primary_skill_id": primary_skill_id,
		"legendary_rule_id": legendary_rule_id,
		"legendary_rule_state": legendary_rule_state,
		"legendary_rule_duplicate": legendary_rule_duplicate,
		"current_battle_power": current_battle_power,
		"preview_battle_power": preview_battle_power,
		"battle_power_delta": battle_power_delta,
		"battle_power_delta_percent": battle_power_delta_percent,
		"current_general_output_index": current_general_output_index,
		"preview_general_output_index": preview_general_output_index,
		"output_delta_percent": output_delta_percent,
		"current_output_breakdown": current_output_breakdown.duplicate(true),
		"preview_output_breakdown": preview_output_breakdown.duplicate(true),
		"current_ehp": current_ehp,
		"preview_ehp": preview_ehp,
		"ehp_delta_percent": ehp_delta_percent,
		"current_build_modifiers": current_build_modifiers.duplicate(true),
		"preview_build_modifiers": preview_build_modifiers.duplicate(true),
		"build_traits": build_traits.duplicate(true),
		"synergy_reasons": synergy_reasons.duplicate(),
	}


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _copy_string_array(value: Variant, target: Array[String]) -> void:
	if typeof(value) != TYPE_ARRAY:
		return
	for item in value as Array:
		target.append(String(item))
