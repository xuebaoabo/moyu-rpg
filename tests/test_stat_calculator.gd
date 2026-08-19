extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	var core: Dictionary = repository.get_config("core_stats")
	var progression: Dictionary = repository.get_config("progression")
	var slots: Dictionary = repository.get_config("equipment_slots")
	var professions: Dictionary = repository.get_config("professions")

	var neutral_state = CharacterStateScript.create_default(core, progression, slots)
	var neutral_stats: Dictionary = StatCalculatorScript.calculate(neutral_state, core, professions)
	assert_approx(neutral_stats["hp"], 120.0, "neutral HP equals foundation")
	assert_approx(neutral_stats["atk"], 10.0, "neutral ATK equals foundation")
	assert_approx(neutral_stats["def"], 5.0, "neutral DEF equals foundation")

	var state = CharacterStateScript.create_default(core, progression, slots, "warrior")
	var foundation_before: Dictionary = state.foundation_snapshot()
	var warrior_stats: Dictionary = StatCalculatorScript.calculate(state, core, professions)
	assert_approx(warrior_stats["hp"], 141.6, "warrior applies HP modifier")
	assert_approx(warrior_stats["atk"], 10.3, "warrior applies ATK modifier")
	assert_approx(warrior_stats["def"], 5.6, "warrior applies DEF modifier")
	assert_equal(state.foundation_snapshot(), foundation_before, "stat calculation does not mutate foundation")

	state.set_active_profession_progress(20, 0)
	warrior_stats = StatCalculatorScript.calculate(state, core, professions)
	assert_approx(warrior_stats["hp"], 148.68, "warrior Lv.10 HP milestone applies")
	assert_approx(warrior_stats["def"], 5.88, "warrior Lv.20 DEF milestone applies")

	state.switch_profession("ranger")
	state.set_active_profession_progress(20, 0)
	var ranger_stats: Dictionary = StatCalculatorScript.calculate(state, core, professions)
	assert_approx(ranger_stats["atk"], 10.2, "ranger applies ATK modifier")
	assert_approx(ranger_stats["aps"], 1.176, "ranger base and milestone APS modifiers apply")
	assert_approx(ranger_stats["crit_rate"], 0.11, "ranger base and milestone CRIT additions apply")
	assert_equal(state.foundation_snapshot(), foundation_before, "ranger switch does not mutate foundation")

	state.switch_profession("mage")
	state.set_active_profession_progress(30, 0)
	var mage_stats: Dictionary = StatCalculatorScript.calculate(state, core, professions)
	assert_approx(mage_stats["atk"], 10.8, "mage applies ATK modifier")
	assert_approx(mage_stats["hp"], 112.8, "mage applies HP modifier")
	assert_approx(mage_stats["skill_damage_multiplier"], 1.2075, "mage skill milestone applies")
	assert_approx(mage_stats["burn_damage_multiplier"], 1.1, "mage burn milestone applies")
	assert_approx(mage_stats["haste"], 0.05, "mage haste milestone applies")
	assert_equal(state.foundation_snapshot(), foundation_before, "mage switch does not mutate foundation")

	var ordering_config := professions.duplicate(true)
	var ordering_professions: Array = ordering_config["professions"]
	ordering_professions.append(
		{
			"id": "ordering_probe",
			"base_modifiers": [
				{"stat": "atk", "operation": "multiply", "value": 2.0},
				{"stat": "atk", "operation": "add", "value": 1.0},
			],
			"parameters": {},
			"milestones": [
				{
					"level": 10,
					"modifiers": [
						{"stat": "atk", "operation": "add", "value": 3.0},
						{"stat": "atk", "operation": "multiply", "value": 2.0},
					],
				},
				{
					"level": 20,
					"modifiers": [
						{"stat": "atk", "operation": "multiply", "value": 0.5},
					],
				},
			],
		}
	)
	var ordering_state = CharacterStateScript.create_default(
		core, progression, slots, "ordering_probe"
	)
	ordering_state.set_active_profession_progress(20, 0)
	var ordering_stats: Dictionary = StatCalculatorScript.calculate(
		ordering_state, core, ordering_config
	)
	assert_approx(
		ordering_stats["atk"],
		24.0,
		"base modifiers, milestones, and in-milestone modifiers preserve formal order"
	)

	state.profession_id = "unknown_profession"
	assert_true(
		StatCalculatorScript.calculate(state, core, professions).is_empty(),
		"unknown profession produces no calculated state"
	)
