extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	var progression_math = ProgressionMathScript.new(repository.get_config("progression"))
	assert_equal(progression_math.exp_to_next_level(1, 1), 100, "Lv.1 first-layer requirement")
	assert_equal(
		progression_math.cumulative_character_exp(1), 7429751, "GlobalLayer 1 exact cumulative exp"
	)
	assert_equal(
		progression_math.cumulative_character_exp(2), 12259041, "GlobalLayer 2 exact cumulative exp"
	)
	assert_equal(
		progression_math.cumulative_character_exp(3), 20227449, "GlobalLayer 3 exact cumulative exp"
	)
	assert_equal(
		progression_math.cumulative_profession_exp(), 175579, "profession Lv.1 to Lv.30 cumulative exp"
	)
	assert_equal(progression_math.cultivation_required(1), 25000, "minor layer 1 to 2 cultivation")
	assert_equal(progression_math.cultivation_required(8), 537356, "minor layer 8 to 9 cultivation")
	assert_equal(
		progression_math.major_breakthrough_cultivation("mortal_body"),
		1250000,
		"mortal body major breakthrough cultivation"
	)
	assert_equal(
		progression_math.major_breakthrough_cultivation("body_refinement"),
		2875000,
		"body refinement major breakthrough cultivation"
	)
	assert_equal(
		progression_math.major_breakthrough_cultivation("qi_gathering"),
		6612500,
		"qi gathering major breakthrough cultivation"
	)
	var requirement: Dictionary = progression_math.major_breakthrough_requirement(
		"mortal_body"
	)
	assert_equal(
		requirement.get("target_major_realm_id"),
		"body_refinement",
		"structured requirement exposes the target realm",
	)
	assert_equal(
		requirement.get("cultivation_required"),
		1250000,
		"structured requirement exposes cultivation",
	)
	assert_equal(
		requirement.get("required_materials"),
		[{"resource_id": "body_refinement_core", "amount": 1.0}],
		"structured requirement exposes required materials",
	)
	(requirement["required_materials"] as Array).clear()
	assert_equal(
		progression_math.major_breakthrough_requirement("mortal_body").get(
			"required_materials"
		),
		[{"resource_id": "body_refinement_core", "amount": 1.0}],
		"structured requirements are returned as deep copies",
	)
	assert_equal(progression_math.exp_to_next_level(100, 1), 0, "maximum level has no next requirement")
	assert_equal(progression_math.profession_exp_to_next(30), 0, "Alpha profession cap has no next requirement")
	assert_equal(progression_math.cultivation_required(9), 0, "minor layer 9 is not a minor breakthrough")
	assert_equal(
		progression_math.major_breakthrough_cultivation("foundation_establishment"),
		-1,
		"undefined next major realm requirement is explicit"
	)
	assert_true(
		progression_math.major_breakthrough_requirement(
			"foundation_establishment"
		).is_empty(),
		"Alpha cap has no structured major breakthrough requirement",
	)
