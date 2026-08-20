class_name CombatEvent
extends RefCounted

var sequence: int = 0
var sim_time: float = 0.0
var type: String = ""
var source_id: String = ""
var target_id: String = ""
var payload: Dictionary = {}


func _init(
	p_sequence: int = 0,
	p_sim_time: float = 0.0,
	p_type: String = "",
	p_source_id: String = "",
	p_target_id: String = "",
	p_payload: Dictionary = {}
) -> void:
	sequence = p_sequence
	sim_time = p_sim_time
	type = p_type
	source_id = p_source_id
	target_id = p_target_id
	payload = p_payload.duplicate(true)


func to_dictionary() -> Dictionary:
	return {
		"sequence": sequence,
		"sim_time": sim_time,
		"type": type,
		"source_id": source_id,
		"target_id": target_id,
		"payload": payload.duplicate(true),
	}
