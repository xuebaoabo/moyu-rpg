class_name BattleRewardResolver
extends RefCounted

const BattleRewardGrantScript = preload("res://scripts/reward/battle_reward_grant.gd")
const VictoryRewardContextScript = preload("res://scripts/reward/victory_reward_context.gd")

const ERROR_INVALID_CONTEXT := "invalid_context"
const ERROR_INVALID_STAGE := "invalid_stage"
const ERROR_STAGE_IDENTITY_MISMATCH := "stage_identity_mismatch"
const ERROR_INVALID_STAGE_REWARD := "invalid_stage_reward"
const ERROR_INVALID_POLICY := "invalid_policy"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const MAX_REWARD := 9223372036854775807

var _reward_policy: Dictionary = {}
var _last_error: String = ""


func _init(reward_policy: Dictionary = {}) -> void:
	_reward_policy = reward_policy.duplicate(true)


func resolve(context) -> BattleRewardGrantScript:
	_last_error = _get_policy_error()
	if not _last_error.is_empty():
		return null
	_last_error = _get_context_error(context)
	if not _last_error.is_empty():
		return null

	var stage: Dictionary = context.get_stage()
	var base_character_exp: int = int(stage["exp_reward"])
	var character_exp: int = base_character_exp
	var boss_bonus: int = 0
	var material_grants: Dictionary = {}
	if context.enemy_type_id == "boss" and context.first_progression_clear:
		var policy: Dictionary = _reward_policy["boss_first_progression_clear"]
		var multiplier: float = float(policy["character_exp_multiplier"])
		var scaled_exp: float = float(base_character_exp) * multiplier
		if scaled_exp < 0.0 or scaled_exp > float(MAX_REWARD):
			_last_error = ERROR_NUMERIC_OVERFLOW
			return null
		if not is_equal_approx(scaled_exp, roundf(scaled_exp)):
			_last_error = ERROR_INVALID_POLICY
			return null
		character_exp = roundi(scaled_exp)
		boss_bonus = character_exp - base_character_exp
		for material_value in stage.get(
			"first_progression_clear_material_rewards", []
		) as Array:
			var material: Dictionary = material_value
			material_grants[String(material["resource_id"])] = int(
				material["amount"]
			)

	_last_error = ""
	return BattleRewardGrantScript.new(
		character_exp,
		int(stage["cultivation_reward"]),
		int(stage["gold_reward"]),
		int(stage["profession_exp_reward"]),
		boss_bonus,
		material_grants,
	)


func get_last_error() -> String:
	return _last_error


func _get_policy_error() -> String:
	var boss_policy_value: Variant = _reward_policy.get(
		"boss_first_progression_clear"
	)
	if typeof(boss_policy_value) != TYPE_DICTIONARY:
		return ERROR_INVALID_POLICY
	var boss_policy: Dictionary = boss_policy_value
	var multiplier_value: Variant = boss_policy.get("character_exp_multiplier")
	if not _is_number(multiplier_value):
		return ERROR_INVALID_POLICY
	var multiplier: float = float(multiplier_value)
	if multiplier < 1.0:
		return ERROR_INVALID_POLICY
	return ""


func _get_context_error(context) -> String:
	if (
		typeof(context) != TYPE_OBJECT
		or context == null
		or context.get_script() != VictoryRewardContextScript
		or context.battle_serial <= 0
		or context.stage_number <= 0
		or context.enemy_type_id.is_empty()
		or context.profession_id_snapshot.is_empty()
		or context.profession_level_snapshot <= 0
	):
		return ERROR_INVALID_CONTEXT
	var stage_value: Variant = context.get_stage()
	if typeof(stage_value) != TYPE_DICTIONARY:
		return ERROR_INVALID_STAGE
	var stage: Dictionary = stage_value
	if (
		not _is_integer_value(stage.get("number"))
		or int(stage["number"]) <= 0
		or typeof(stage.get("enemy_type_id")) != TYPE_STRING
		or String(stage["enemy_type_id"]).is_empty()
	):
		return ERROR_INVALID_STAGE
	if (
		int(stage["number"]) != context.stage_number
		or String(stage["enemy_type_id"]) != context.enemy_type_id
	):
		return ERROR_STAGE_IDENTITY_MISMATCH
	for reward_id in [
		"exp_reward",
		"cultivation_reward",
		"gold_reward",
		"profession_exp_reward",
	]:
		if not _is_integer_value(stage.get(reward_id)):
			return ERROR_INVALID_STAGE_REWARD
		if int(stage[reward_id]) < 0:
			return ERROR_INVALID_STAGE_REWARD
	var material_rewards_value: Variant = stage.get(
		"first_progression_clear_material_rewards", []
	)
	if typeof(material_rewards_value) != TYPE_ARRAY:
		return ERROR_INVALID_STAGE_REWARD
	var material_ids: Dictionary = {}
	for material_value in material_rewards_value as Array:
		if typeof(material_value) != TYPE_DICTIONARY:
			return ERROR_INVALID_STAGE_REWARD
		var material: Dictionary = material_value
		var resource_id_value: Variant = material.get("resource_id")
		if (
			typeof(resource_id_value) != TYPE_STRING
			or String(resource_id_value).is_empty()
			or material_ids.has(String(resource_id_value))
			or not _is_integer_value(material.get("amount"))
			or int(material["amount"]) <= 0
		):
			return ERROR_INVALID_STAGE_REWARD
		material_ids[String(resource_id_value)] = true
	return ""


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_value(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), roundf(float(value)))
