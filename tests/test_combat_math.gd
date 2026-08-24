extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	var core: Dictionary = repository.get_config("core_stats")
	var combat_math = CombatMathScript.new(core)
	assert_approx(combat_math.effective_defense(50.0, 12.0), 38.0, "penetration lowers defense")
	assert_approx(combat_math.effective_defense(5.0, 12.0), 0.0, "effective defense cannot be negative")
	assert_approx(combat_math.damage_reduction(100.0), 0.5, "100 defense gives 50 percent reduction")
	assert_approx(combat_math.damage_reduction(1000.0), 0.8, "damage reduction respects cap")
	assert_approx(combat_math.basic_attack_damage(100.0, 100.0), 50.0, "basic attack damage")
	assert_approx(combat_math.skill_damage(100.0, 1.8, 100.0), 90.0, "skill coefficient damage")
	assert_true(combat_math.is_critical(0.05, 0.049), "roll below crit rate is critical")
	assert_false(combat_math.is_critical(0.05, 0.05), "roll at crit rate is not critical")
	assert_true(combat_math.is_critical(1.0, 0.749), "crit rate is capped at 75 percent")
	assert_false(combat_math.is_critical(1.0, 0.75), "roll at crit cap is not critical")
	assert_approx(combat_math.capped_crit_rate(-1.0), 0.0, "formal CRIT cap clamps negative rates")
	assert_approx(combat_math.capped_crit_rate(1.0), 0.75, "formal CRIT cap is reusable by evaluators")
	assert_approx(combat_math.critical_damage(100.0, 1.5), 150.0, "critical damage multiplier")
	assert_approx(
		combat_math.real_cooldown(10.0, 0.5), 10.0 / 1.5, "haste shortens cooldown"
	)
	assert_approx(combat_math.real_cooldown(10.0, 2.0), 5.0, "haste respects 100 percent cap")
	assert_approx(combat_math.capped_attacks_per_second(1.25), 1.25, "APS below cap is unchanged")
	assert_approx(combat_math.capped_attacks_per_second(10.0), 5.0, "runtime APS uses the formal cap")
	assert_approx(combat_math.expected_dps(10.0, 1.0, 0.05, 1.5), 10.25, "initial expected DPS")
	assert_approx(combat_math.expected_dps(10.0, 10.0, 0.0, 1.5), 50.0, "APS respects cap")
	assert_approx(combat_math.effective_hp(120.0, 5.0), 126.0, "initial effective HP")
	assert_approx(
		combat_math.effective_hp(100.0, 1000.0),
		500.0,
		"effective HP respects the 80 percent damage-reduction cap"
	)
	assert_equal(
		combat_math.battle_power(core["initial_stats"]),
		132,
		"profession-neutral initial BattlePower benchmark"
	)
	assert_approx(
		combat_math.offense_score(10.0, 1.0, 0.05, 1.5, 100.0),
		20.5,
		"penetration contributes to offense score"
	)
	assert_approx(combat_math.penetration_factor(-10.0), 1.0, "negative PEN has a neutral factor")
	assert_approx(combat_math.penetration_factor(100.0), 2.0, "formal penetration_scale is reusable by evaluators")
