class_name BossMechanicRepository
extends RefCounted

var _mechanics_by_id: Dictionary = {}


func _init(config: Dictionary = {}) -> void:
	var mechanics_value: Variant = config.get("mechanics", [])
	if typeof(mechanics_value) != TYPE_ARRAY:
		return
	for mechanic_value in mechanics_value:
		if typeof(mechanic_value) != TYPE_DICTIONARY:
			continue
		var mechanic: Dictionary = mechanic_value
		var mechanic_id := String(mechanic.get("id", ""))
		if mechanic_id.is_empty():
			continue
		_mechanics_by_id[mechanic_id] = mechanic.duplicate(true)


func has_mechanic(mechanic_id: String) -> bool:
	return _mechanics_by_id.has(mechanic_id)


func get_mechanic(mechanic_id: String) -> Dictionary:
	var mechanic_value: Variant = _mechanics_by_id.get(mechanic_id, {})
	if typeof(mechanic_value) != TYPE_DICTIONARY:
		return {}
	return (mechanic_value as Dictionary).duplicate(true)
