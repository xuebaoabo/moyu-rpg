extends "res://tests/support/test_suite.gd"

const BattleRewardGrantScript = preload("res://scripts/reward/battle_reward_grant.gd")
const VictoryRewardContextScript = preload("res://scripts/reward/victory_reward_context.gd")


func run() -> void:
	_test_victory_reward_context_snapshot()
	_test_battle_reward_grant()


func _test_victory_reward_context_snapshot() -> void:
	var source_stage := {
		"number": 10,
		"enemy_type_id": "boss",
		"profession_exp_reward": 5,
		"metadata": {"tags": ["first_clear"]},
	}
	var context = VictoryRewardContextScript.new(
		7, 10, "boss", true, "warrior", 12, source_stage
	)
	source_stage["profession_exp_reward"] = 999
	(source_stage["metadata"] as Dictionary)["tags"] = ["mutated"]
	var stage_snapshot: Dictionary = context.get_stage()
	assert_equal(stage_snapshot.get("profession_exp_reward"), 5, "constructor deep-copies stage")
	assert_equal(
		(stage_snapshot.get("metadata", {}) as Dictionary).get("tags"),
		["first_clear"],
		"constructor deep-copies nested stage data"
	)
	stage_snapshot["profession_exp_reward"] = 888
	assert_equal(
		context.get_stage().get("profession_exp_reward"),
		5,
		"get_stage does not expose mutable internal state"
	)

	var dictionary := context.to_dictionary()
	assert_equal(dictionary.get("battle_serial"), 7, "context serializes battle serial")
	assert_equal(dictionary.get("stage_number"), 10, "context serializes stage number")
	assert_equal(dictionary.get("enemy_type_id"), "boss", "context serializes enemy type")
	assert_true(dictionary.get("first_progression_clear"), "context serializes first clear flag")
	assert_equal(
		dictionary.get("profession_id_snapshot"),
		"warrior",
		"context serializes profession snapshot"
	)
	assert_equal(
		dictionary.get("profession_level_snapshot"),
		12,
		"context serializes profession level snapshot"
	)
	(dictionary["stage"] as Dictionary)["profession_exp_reward"] = 777
	assert_equal(
		context.to_dictionary().get("stage").get("profession_exp_reward"),
		5,
		"context dictionary does not expose mutable stage state"
	)


func _test_battle_reward_grant() -> void:
	var default_grant = BattleRewardGrantScript.new()
	assert_equal(
		default_grant.to_dictionary(),
		{
			"character_exp": 0,
			"cultivation": 0,
			"gold": 0,
			"profession_exp": 0,
			"boss_first_clear_exp_bonus": 0,
			"materials": {},
		},
		"reward grant defaults every value to zero"
	)

	var source_materials := {"body_refinement_core": 1}
	var grant = BattleRewardGrantScript.new(1650, 20, 220, 5, 825, source_materials)
	source_materials["body_refinement_core"] = 99
	assert_equal(grant.character_exp, 1650, "reward grant stores Character EXP")
	assert_equal(grant.cultivation, 20, "reward grant stores cultivation")
	assert_equal(grant.gold, 220, "reward grant stores gold")
	assert_equal(grant.profession_exp, 5, "reward grant stores Profession EXP")
	assert_equal(grant.boss_first_clear_exp_bonus, 825, "reward grant stores Boss EXP bonus")
	assert_equal(grant.materials, {"body_refinement_core": 1}, "reward grant deep-copies material input")
	var exposed_materials: Dictionary = grant.materials
	exposed_materials["body_refinement_core"] = 99
	assert_equal(grant.materials, {"body_refinement_core": 1}, "reward grant material getter is isolated")
	assert_equal(
		grant.to_dictionary(),
		{
			"character_exp": 1650,
			"cultivation": 20,
			"gold": 220,
			"profession_exp": 5,
			"boss_first_clear_exp_bonus": 825,
			"materials": {"body_refinement_core": 1},
		},
		"reward grant serializes explicit values"
	)
