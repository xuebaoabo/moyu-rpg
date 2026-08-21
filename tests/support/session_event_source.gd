extends RefCounted

const BattleSessionStateScript = preload("res://scripts/session/battle_session_state.gd")

var _state = BattleSessionStateScript.new()


func append_event(event_type: String, payload: Dictionary = {}) -> void:
	_state.append_event(event_type, payload)


func get_session_events_since(sequence_exclusive: int) -> Array[Dictionary]:
	return _state.get_events_since(sequence_exclusive)
