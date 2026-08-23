class_name SafeCommonAutoSalvageEvaluation
extends RefCounted

var should_salvage: bool = false
var reason: String = ""
var diagnostic: String = ""
var candidate_instance_id: String = ""
var slot: int = -1
var slot_id: String = ""


func _init(data: Dictionary = {}) -> void:
	should_salvage = bool(data.get("should_salvage", false))
	reason = String(data.get("reason", ""))
	diagnostic = String(data.get("diagnostic", ""))
	candidate_instance_id = String(data.get("candidate_instance_id", ""))
	slot = int(data.get("slot", -1))
	slot_id = String(data.get("slot_id", ""))


func to_dictionary() -> Dictionary:
	return {
		"should_salvage": should_salvage,
		"reason": reason,
		"diagnostic": diagnostic,
		"candidate_instance_id": candidate_instance_id,
		"slot": slot,
		"slot_id": slot_id,
	}
