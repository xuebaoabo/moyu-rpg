class_name StageRepository
extends RefCounted

var _stages_by_number: Dictionary = {}


func _init(stages_config: Dictionary = {}) -> void:
	var stages_value: Variant = stages_config.get("stages", [])
	if typeof(stages_value) != TYPE_ARRAY:
		return
	for stage_value in stages_value:
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		var stage_number := int(stage.get("number", -1))
		if stage_number > 0:
			_stages_by_number[stage_number] = stage.duplicate(true)


func get_stage(stage_number: int) -> Dictionary:
	var stage_value: Variant = _stages_by_number.get(stage_number, {})
	if typeof(stage_value) != TYPE_DICTIONARY:
		return {}
	return (stage_value as Dictionary).duplicate(true)


func get_stage_numbers() -> Array[int]:
	var stage_numbers: Array[int] = []
	for stage_number in _stages_by_number:
		stage_numbers.append(int(stage_number))
	stage_numbers.sort()
	return stage_numbers


func get_stage_count() -> int:
	return _stages_by_number.size()
