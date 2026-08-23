class_name SlotEnhancementEvaluation
extends RefCounted

var slot: int = -1
var slot_id: String = ""
var current_level: int = -1
var next_level: int = -1
var current_multiplier: float = -1.0
var next_multiplier: float = -1.0
var gold_cost: int = 0
var equipment_essence_cost: int = 0
var current_gold: int = 0
var current_equipment_essence: int = 0
var feature_unlocked: bool = false
var has_enough_gold: bool = false
var has_enough_equipment_essence: bool = false
var is_at_cap: bool = false
var is_eligible: bool = false
var technical_error: String = ""
var error_source: String = ""
var diagnostic: String = ""

var _blockers: Array[String] = []

var blockers: Array[String]:
	get:
		return _blockers.duplicate()


func _init(data: Dictionary = {}) -> void:
	slot = int(data.get("slot", -1))
	slot_id = String(data.get("slot_id", ""))
	current_level = int(data.get("current_level", -1))
	next_level = int(data.get("next_level", -1))
	current_multiplier = float(data.get("current_multiplier", -1.0))
	next_multiplier = float(data.get("next_multiplier", -1.0))
	gold_cost = int(data.get("gold_cost", 0))
	equipment_essence_cost = int(data.get("equipment_essence_cost", 0))
	current_gold = int(data.get("current_gold", 0))
	current_equipment_essence = int(data.get("current_equipment_essence", 0))
	feature_unlocked = bool(data.get("feature_unlocked", false))
	has_enough_gold = bool(data.get("has_enough_gold", false))
	has_enough_equipment_essence = bool(
		data.get("has_enough_equipment_essence", false)
	)
	is_at_cap = bool(data.get("is_at_cap", false))
	is_eligible = bool(data.get("is_eligible", false))
	technical_error = String(data.get("technical_error", ""))
	error_source = String(data.get("error_source", ""))
	diagnostic = String(data.get("diagnostic", ""))
	var blockers_value: Variant = data.get("blockers", [])
	if typeof(blockers_value) == TYPE_ARRAY:
		for blocker in blockers_value as Array:
			_blockers.append(String(blocker))


func has_technical_failure() -> bool:
	return not technical_error.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"slot": slot,
		"slot_id": slot_id,
		"current_level": current_level,
		"next_level": next_level,
		"current_multiplier": current_multiplier,
		"next_multiplier": next_multiplier,
		"gold_cost": gold_cost,
		"equipment_essence_cost": equipment_essence_cost,
		"current_gold": current_gold,
		"current_equipment_essence": current_equipment_essence,
		"feature_unlocked": feature_unlocked,
		"has_enough_gold": has_enough_gold,
		"has_enough_equipment_essence": has_enough_equipment_essence,
		"is_at_cap": is_at_cap,
		"is_eligible": is_eligible,
		"blockers": _blockers.duplicate(),
		"technical_error": technical_error,
		"error_source": error_source,
		"diagnostic": diagnostic,
	}
