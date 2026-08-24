class_name EquipmentRecommendationResult
extends RefCounted

var recommendation_valid: bool = false
var classification: String = ""
var reason_codes: Array[String] = []

var error: String = ""
var diagnostic: String = ""
var upstream_evaluation_error: String = ""
var upstream_evaluation_diagnostic: String = ""
var upstream_unavailable_metrics: Array[String] = []

var slot: int = -1
var slot_id: String = ""
var current_equipment_instance_id: String = ""
var candidate_equipment_instance_id: String = ""
var profession_id: String = ""


func _init(data: Dictionary = {}) -> void:
	recommendation_valid = bool(data.get("recommendation_valid", false))
	classification = String(data.get("classification", ""))
	_copy_string_array(data.get("reason_codes", []), reason_codes)

	error = String(data.get("error", ""))
	diagnostic = String(data.get("diagnostic", ""))
	upstream_evaluation_error = String(
		data.get("upstream_evaluation_error", "")
	)
	upstream_evaluation_diagnostic = String(
		data.get("upstream_evaluation_diagnostic", "")
	)
	_copy_string_array(
		data.get("upstream_unavailable_metrics", []),
		upstream_unavailable_metrics,
	)

	slot = int(data.get("slot", -1))
	slot_id = String(data.get("slot_id", ""))
	current_equipment_instance_id = String(
		data.get("current_equipment_instance_id", "")
	)
	candidate_equipment_instance_id = String(
		data.get("candidate_equipment_instance_id", "")
	)
	profession_id = String(data.get("profession_id", ""))


func is_success() -> bool:
	return recommendation_valid


func to_dictionary() -> Dictionary:
	return {
		"recommendation_valid": recommendation_valid,
		"classification": classification,
		"reason_codes": reason_codes.duplicate(),
		"error": error,
		"diagnostic": diagnostic,
		"upstream_evaluation_error": upstream_evaluation_error,
		"upstream_evaluation_diagnostic": upstream_evaluation_diagnostic,
		"upstream_unavailable_metrics": upstream_unavailable_metrics.duplicate(),
		"slot": slot,
		"slot_id": slot_id,
		"current_equipment_instance_id": current_equipment_instance_id,
		"candidate_equipment_instance_id": candidate_equipment_instance_id,
		"profession_id": profession_id,
	}


static func _copy_string_array(value: Variant, target: Array[String]) -> void:
	if typeof(value) != TYPE_ARRAY:
		return
	for entry in value as Array:
		target.append(String(entry))
