class_name EnemyFactory
extends RefCounted

const EnemyStateScript = preload("res://scripts/combat/enemy_state.gd")

var _default_enemy_aps: float = 0.0


func _init(combat_runtime_config: Dictionary = {}) -> void:
	_default_enemy_aps = float(combat_runtime_config.get("default_enemy_aps", 0.0))


func create_from_stage(stage_data: Dictionary):
	if stage_data.is_empty() or int(stage_data.get("number", 0)) <= 0:
		return null
	if float(stage_data.get("hp", 0.0)) <= 0.0:
		return null
	return EnemyStateScript.new(stage_data.duplicate(true), _default_enemy_aps)
