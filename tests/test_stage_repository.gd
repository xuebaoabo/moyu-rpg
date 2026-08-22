extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	var stages = StageRepositoryScript.new(balance.get_config("stages"))
	assert_equal(stages.get_stage_count(), 50, "all M1 stages are indexed")
	assert_equal(stages.get_stage_numbers(), range(1, 51), "stage numbers are sorted and complete")
	for stage_number in range(1, 51):
		var stage: Dictionary = stages.get_stage(stage_number)
		assert_equal(int(stage.get("number", 0)), stage_number, "stage %d is queryable" % stage_number)
		assert_true(float(stage.get("hp", 0.0)) >= 0.0, "stage %d HP comes from data" % stage_number)
		assert_true(float(stage.get("atk", 0.0)) >= 0.0, "stage %d ATK comes from data" % stage_number)
		assert_true(float(stage.get("def", 0.0)) >= 0.0, "stage %d DEF comes from data" % stage_number)
	assert_true(stages.get_stage(0).is_empty(), "unknown lower stage returns empty")
	assert_true(stages.get_stage(51).is_empty(), "unknown upper stage returns empty")
	assert_equal(
		stages.get_stage(10).get("first_progression_clear_material_rewards", []),
		[{"resource_id": "body_refinement_core", "amount": 1.0}],
		"Stage repository exposes first progression material data",
	)
	assert_equal(
		stages.get_stage(40).get("first_progression_clear_material_rewards", []),
		[],
		"missing first progression material data is an empty array to callers",
	)
	var copied_stage := stages.get_stage(1)
	copied_stage["hp"] = -1
	assert_equal(stages.get_stage(1).get("hp"), 100, "stage queries return isolated deep copies")
	var tuned_stages = StageRepositoryScript.new(
		{"stages": [{"number": 1, "hp": 777, "atk": 13, "def": 9}]}
	)
	assert_equal(tuned_stages.get_stage(1).get("hp"), 777, "repository preserves an explicitly tuned stage value")
	assert_equal(tuned_stages.get_stage(1).get("atk"), 13, "repository does not reapply a stage formula")
