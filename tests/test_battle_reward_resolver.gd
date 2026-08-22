extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleRewardResolverScript = preload(
	"res://scripts/reward/battle_reward_resolver.gd"
)
const VictoryRewardContextScript = preload(
	"res://scripts/reward/victory_reward_context.gd"
)

var _reward_policy: Dictionary = {}
var _stages: Dictionary = {}


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	_reward_policy = repository.get_config("reward_policy")
	_stages = repository.get_config("stages")

	_test_materialized_rewards()
	_test_boss_first_clear_bonus()
	_test_data_driven_material_grants()
	_test_invalid_inputs()
	_test_config_snapshot_and_rng_boundary()


func _test_materialized_rewards() -> void:
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	for stage_number in [1, 9, 10]:
		var stage := _stage(stage_number)
		var context = _context(stage, false)
		var grant = resolver.resolve(context)
		assert_true(grant != null, "materialized Stage %d resolves" % stage_number)
		if grant == null:
			continue
		assert_equal(grant.character_exp, stage["exp_reward"], "Character EXP is read directly from Stage")
		assert_equal(grant.cultivation, stage["cultivation_reward"], "cultivation is read directly from Stage")
		assert_equal(grant.gold, stage["gold_reward"], "Gold is read directly from Stage")
		assert_equal(grant.profession_exp, stage["profession_exp_reward"], "Profession EXP is read directly from Stage")
		assert_equal(grant.boss_first_clear_exp_bonus, 0, "ordinary resolve has no Boss bonus")
	assert_equal(resolver.get_last_error(), "", "successful resolve clears last error")


func _test_boss_first_clear_bonus() -> void:
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	var boss_stage := _stage(10)
	var repeat_grant = resolver.resolve(_context(boss_stage, false))
	assert_equal(repeat_grant.character_exp, boss_stage["exp_reward"], "repeat Boss uses materialized Character EXP")
	assert_equal(repeat_grant.boss_first_clear_exp_bonus, 0, "repeat Boss has no first-clear bonus")
	assert_equal(repeat_grant.materials, {}, "repeat Boss grants no progression material")

	var first_grant = resolver.resolve(_context(boss_stage, true))
	assert_equal(first_grant.character_exp, int(boss_stage["exp_reward"]) * 2, "Boss first progression clear applies exact 2x Character EXP")
	assert_equal(first_grant.boss_first_clear_exp_bonus, boss_stage["exp_reward"], "Boss bonus is final minus Stage base EXP")
	assert_equal(first_grant.cultivation, boss_stage["cultivation_reward"], "Boss bonus does not change cultivation")
	assert_equal(first_grant.gold, boss_stage["gold_reward"], "Boss bonus does not change Gold")
	assert_equal(first_grant.profession_exp, boss_stage["profession_exp_reward"], "Boss bonus does not change Profession EXP")
	assert_equal(first_grant.materials, {"body_refinement_core": 1}, "Stage 10 first progression clear grants configured Core")

	var normal_stage := _stage(1)
	var normal_first_grant = resolver.resolve(_context(normal_stage, true))
	assert_equal(normal_first_grant.character_exp, normal_stage["exp_reward"], "non-Boss first progression clear has no EXP bonus")
	assert_equal(normal_first_grant.boss_first_clear_exp_bonus, 0, "non-Boss first clear records zero Boss bonus")
	assert_equal(normal_first_grant.materials, {}, "non-Boss first clear grants no material")


func _test_data_driven_material_grants() -> void:
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	for fixture in [
		{"stage": 10, "materials": {"body_refinement_core": 1}},
		{"stage": 20, "materials": {"qi_gathering_core": 1}},
		{"stage": 30, "materials": {"foundation_establishment_core": 1}},
		{"stage": 40, "materials": {}},
		{"stage": 50, "materials": {}},
	]:
		var stage := _stage(int(fixture["stage"]))
		var grant = resolver.resolve(_context(stage, true))
		assert_true(grant != null, "Stage %d first-clear reward resolves" % fixture["stage"])
		if grant != null:
			assert_equal(grant.materials, fixture["materials"], "Stage material grant comes only from Stage data")
	var isolated_grant = resolver.resolve(_context(_stage(10), true))
	var material_copy: Dictionary = isolated_grant.materials
	material_copy["body_refinement_core"] = 99
	var serialized_copy: Dictionary = isolated_grant.to_dictionary()
	(serialized_copy["materials"] as Dictionary)["body_refinement_core"] = 99
	assert_equal(isolated_grant.materials, {"body_refinement_core": 1}, "grant material snapshots are deep-copy isolated")


func _test_invalid_inputs() -> void:
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	assert_true(resolver.resolve(null) == null, "null context is rejected")
	assert_equal(resolver.get_last_error(), "invalid_context", "null context reports explicit error")
	assert_true(
		resolver.resolve(VictoryRewardContextScript.new()) == null,
		"default invalid context is rejected"
	)

	var stage := _stage(1)
	var missing_reward := stage.duplicate(true)
	missing_reward.erase("gold_reward")
	_assert_invalid_stage(resolver, missing_reward, "missing Stage reward")
	var negative_reward := stage.duplicate(true)
	negative_reward["profession_exp_reward"] = -1
	_assert_invalid_stage(resolver, negative_reward, "negative Stage reward")
	var fractional_reward := stage.duplicate(true)
	fractional_reward["exp_reward"] = 40.5
	_assert_invalid_stage(resolver, fractional_reward, "fractional Stage reward")
	for invalid_material_rewards in [
		{},
		[{"resource_id": "", "amount": 1}],
		[{"resource_id": "body_refinement_core", "amount": 0}],
		[{"resource_id": "body_refinement_core", "amount": 1.5}],
		[
			{"resource_id": "body_refinement_core", "amount": 1},
			{"resource_id": "body_refinement_core", "amount": 1},
		],
	]:
		var invalid_material_stage := stage.duplicate(true)
		invalid_material_stage["first_progression_clear_material_rewards"] = invalid_material_rewards
		_assert_invalid_stage(resolver, invalid_material_stage, "invalid Stage material reward")

	var number_mismatch = _context(stage, false)
	number_mismatch.stage_number += 1
	assert_true(resolver.resolve(number_mismatch) == null, "Stage number mismatch is rejected")
	assert_equal(resolver.get_last_error(), "stage_identity_mismatch", "number mismatch is explicit")
	var type_mismatch = _context(stage, false)
	type_mismatch.enemy_type_id = "elite"
	assert_true(resolver.resolve(type_mismatch) == null, "enemy type mismatch is rejected")
	assert_equal(resolver.get_last_error(), "stage_identity_mismatch", "type mismatch is explicit")

	for invalid_policy in [
		{},
		{"boss_first_progression_clear": {}},
		{"boss_first_progression_clear": {"character_exp_multiplier": 0.5}},
		{"boss_first_progression_clear": {"character_exp_multiplier": "2"}},
	]:
		var invalid_resolver = BattleRewardResolverScript.new(invalid_policy)
		assert_true(invalid_resolver.resolve(_context(stage, false)) == null, "invalid policy is rejected")
		assert_equal(invalid_resolver.get_last_error(), "invalid_policy", "invalid policy reports explicit error")


func _test_config_snapshot_and_rng_boundary() -> void:
	var policy_copy := _reward_policy.duplicate(true)
	var resolver = BattleRewardResolverScript.new(policy_copy)
	(policy_copy["boss_first_progression_clear"] as Dictionary)["character_exp_multiplier"] = 99.0
	var stage := _stage(10)
	var grant = resolver.resolve(_context(stage, true))
	assert_equal(grant.character_exp, int(stage["exp_reward"]) * 2, "resolver owns a deep-copied policy snapshot")

	var file := FileAccess.open(
		"res://scripts/reward/battle_reward_resolver.gd", FileAccess.READ
	)
	assert_true(file != null, "resolver source is readable")
	if file != null:
		var source := file.get_as_text()
		assert_false(source.contains("GameRNG"), "resolver has no GameRNG dependency")
		assert_false(source.contains("randf("), "resolver does not call random float APIs")
		assert_false(source.contains("randi("), "resolver does not call random integer APIs")
		assert_false(source.contains("Session"), "resolver has no Session dependency")
		assert_false(source.contains("Loot"), "resolver has no Loot dependency")


func _assert_invalid_stage(resolver, stage: Dictionary, message: String) -> void:
	var context = _context(stage, false)
	var result = resolver.resolve(context)
	assert_true(result == null, "%s is rejected" % message)
	assert_true(not resolver.get_last_error().is_empty(), "%s reports explicit error" % message)


func _context(stage: Dictionary, first_clear: bool):
	return VictoryRewardContextScript.new(
		7,
		int(stage.get("number", 1)),
		String(stage.get("enemy_type_id", "normal")),
		first_clear,
		"warrior",
		1,
		stage,
	)


func _stage(stage_number: int) -> Dictionary:
	for stage_value in _stages.get("stages", []):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", 0)) == stage_number:
			return stage.duplicate(true)
	return {}
