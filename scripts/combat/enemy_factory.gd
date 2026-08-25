class_name EnemyFactory
extends RefCounted

const EnemyStateScript = preload("res://scripts/combat/enemy_state.gd")
const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")

const ENEMY_TYPE_BOSS := "boss"

var _default_enemy_aps: float = 0.0
var _boss_mechanic_repository


func _init(
	combat_runtime_config: Dictionary = {}, boss_mechanic_repository = null
) -> void:
	_default_enemy_aps = float(combat_runtime_config.get("default_enemy_aps", 0.0))
	_boss_mechanic_repository = boss_mechanic_repository


func create_from_stage(stage_data: Dictionary):
	if stage_data.is_empty() or int(stage_data.get("number", 0)) <= 0:
		return null
	if float(stage_data.get("hp", 0.0)) <= 0.0:
		return null
	var boss_mechanic: Dictionary = {}
	var enemy_type_id := String(stage_data.get("enemy_type_id", ""))
	if enemy_type_id == ENEMY_TYPE_BOSS:
		var mechanic_id := String(stage_data.get("boss_mechanic_id", ""))
		if (
			mechanic_id.is_empty()
			or not _object_has_method(_boss_mechanic_repository, "get_mechanic")
		):
			return null
		var mechanic_value: Variant = _boss_mechanic_repository.call(
			"get_mechanic", mechanic_id
		)
		if typeof(mechanic_value) != TYPE_DICTIONARY:
			return null
		boss_mechanic = (mechanic_value as Dictionary).duplicate(true)
		if (
			boss_mechanic.is_empty()
			or String(boss_mechanic.get("id", "")) != mechanic_id
			or not BalanceValidatorScript.validate_boss_mechanic(
				boss_mechanic
			).is_empty()
		):
			return null
	elif stage_data.has("boss_mechanic_id"):
		return null
	return EnemyStateScript.new(
		stage_data.duplicate(true), _default_enemy_aps, boss_mechanic
	)


static func _object_has_method(object: Variant, method_name: String) -> bool:
	return (
		typeof(object) == TYPE_OBJECT
		and object != null
		and object.has_method(method_name)
	)
