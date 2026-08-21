class_name LootResult
extends RefCounted

var source_session_event_sequence: int = 0
var battle_serial: int = 0
var stage_number: int = 0
var enemy_type_id: String = ""
var loot_seed: int = 0
var drops: Array = []
var error: String = ""


func _init(
	p_source_session_event_sequence: int = 0,
	p_battle_serial: int = 0,
	p_stage_number: int = 0,
	p_enemy_type_id: String = "",
	p_loot_seed: int = 0,
	p_drops: Array = [],
	p_error: String = ""
) -> void:
	source_session_event_sequence = p_source_session_event_sequence
	battle_serial = p_battle_serial
	stage_number = p_stage_number
	enemy_type_id = p_enemy_type_id
	loot_seed = p_loot_seed
	drops = p_drops.duplicate()
	error = p_error


func is_success() -> bool:
	return error.is_empty()


func get_drops() -> Array:
	return drops.duplicate()


func to_dictionary() -> Dictionary:
	var serialized_drops: Array = []
	for drop in drops:
		if typeof(drop) == TYPE_OBJECT and drop != null and drop.has_method("to_dictionary"):
			serialized_drops.append(drop.call("to_dictionary"))
		elif typeof(drop) == TYPE_DICTIONARY:
			serialized_drops.append((drop as Dictionary).duplicate(true))
	return {
		"source_session_event_sequence": source_session_event_sequence,
		"battle_serial": battle_serial,
		"stage_number": stage_number,
		"enemy_type_id": enemy_type_id,
		"loot_seed": loot_seed,
		"success": is_success(),
		"error": error,
		"drops": serialized_drops,
	}
