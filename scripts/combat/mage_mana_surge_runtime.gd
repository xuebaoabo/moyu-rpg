class_name MageManaSurgeRuntime
extends RefCounted

var _damage_per_stack := 0.0
var _maximum_stacks := 0
var _stack_count := 0
var _time_epsilon := 0.0


func _init(
	_profession_level: int,
	profession_parameters: Dictionary,
	time_epsilon: float
) -> void:
	_damage_per_stack = float(
		profession_parameters.get("mana_surge_damage_per_stack", 0.0)
	)
	_maximum_stacks = int(
		profession_parameters.get("mana_surge_max_stacks", 0)
	)
	_time_epsilon = time_epsilon


func is_valid() -> bool:
	return (
		_damage_per_stack > 0.0
		and _maximum_stacks > 0
		and _time_epsilon > 0.0
	)


func on_skill_cast_started(is_damaging_skill: bool) -> Dictionary:
	if not is_valid() or not is_damaging_skill:
		return {"damage_multiplier": 1.0, "consumed_stacks": 0}
	var consumed_stacks := _stack_count
	_stack_count = 0
	return {
		"damage_multiplier": 1.0 + consumed_stacks * _damage_per_stack,
		"consumed_stacks": consumed_stacks,
	}


func on_skill_cast_completed() -> Dictionary:
	if not is_valid():
		return {}
	_stack_count = mini(_maximum_stacks, _stack_count + 1)
	return {
		"action": "mana_surge_stack_gained",
		"stack_count": _stack_count,
		"maximum_stacks": _maximum_stacks,
	}


func get_snapshot() -> Dictionary:
	return {
		"passive_id": "mage_mana_surge",
		"stack_count": _stack_count,
		"maximum_stacks": _maximum_stacks,
		"damage_per_stack": _damage_per_stack,
	}
