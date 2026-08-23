extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const SlotEnhancementMathScript = preload(
	"res://scripts/equipment/slot_enhancement_math.gd"
)

var _formal_config: Dictionary = {}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_formal_config = balance.get_config("equipment_slots")["enhancement"]
	_test_formal_multiplier_and_cost_boundaries()
	_test_data_driven_parameters_and_rounding()
	_test_invalid_config_and_level_inputs()


func _test_formal_multiplier_and_cost_boundaries() -> void:
	var math = SlotEnhancementMathScript.new(_formal_config)
	assert_true(math.is_valid(), math.get_error_report())
	assert_equal(math.get_level_bounds(), {"minimum": 0, "maximum": 50}, "math reads formal bounds")
	assert_approx(math.multiplier_for_level(0), 1.0, "+0 multiplier is exact")
	assert_approx(math.multiplier_for_level(1), 1.02, "+1 multiplier uses per-level config")
	assert_approx(math.multiplier_for_level(9), 1.18, "+9 has no interval bonus")
	assert_approx(math.multiplier_for_level(10), 1.25, "+10 includes the first interval bonus")
	assert_approx(math.multiplier_for_level(50), 2.25, "+50 multiplier is exact")
	assert_equal(math.gold_cost_for_next_level(0), 100, "+0 to +1 uses N=0 Gold cost")
	assert_equal(math.equipment_essence_cost_for_next_level(0), 2, "+0 to +1 uses N=0 Essence cost")
	assert_equal(math.gold_cost_for_next_level(9), 443, "+9 to +10 uses N=9 Gold cost")
	assert_equal(math.equipment_essence_cost_for_next_level(9), 6, "+9 to +10 uses N=9 Essence cost")
	assert_equal(math.gold_cost_for_next_level(49), 332826, "+49 to +50 Gold cost is exact")
	assert_equal(math.equipment_essence_cost_for_next_level(49), 517, "+49 to +50 Essence cost is exact")
	assert_equal(math.gold_cost_for_next_level(50), SlotEnhancementMathScript.INVALID_COST, "cap has no next Gold cost")
	assert_equal(math.equipment_essence_cost_for_next_level(50), SlotEnhancementMathScript.INVALID_COST, "cap has no next Essence cost")


func _test_data_driven_parameters_and_rounding() -> void:
	var changed := _formal_config.duplicate(true)
	changed["maximum_level"] = 2
	changed["main_stat_per_level"] = 0.1
	changed["bonus_interval"] = 2
	changed["bonus_per_interval"] = 0.3
	changed["gold_cost"] = {"base": 7.0, "growth": 2.0, "rounding": "ceil"}
	changed["essence_cost"] = {"base": 3.0, "growth": 1.5, "rounding": "floor"}
	var math = SlotEnhancementMathScript.new(changed)
	assert_true(math.is_valid(), "changed valid config creates pure enhancement math")
	assert_approx(math.multiplier_for_level(1), 1.1, "multiplier follows changed per-level data")
	assert_approx(math.multiplier_for_level(2), 1.5, "multiplier follows changed interval data")
	assert_equal(math.gold_cost_for_next_level(1), 14, "Gold cost follows changed base/growth/rounding")
	assert_equal(math.equipment_essence_cost_for_next_level(1), 4, "Essence cost follows changed floor rounding")

	var rounded := changed.duplicate(true)
	rounded["maximum_level"] = 1
	rounded["gold_cost"] = {"base": 2.5, "growth": 1.0, "rounding": "round"}
	assert_equal(
		SlotEnhancementMathScript.new(rounded).gold_cost_for_next_level(0),
		3,
		"round mode is data driven",
	)


func _test_invalid_config_and_level_inputs() -> void:
	var missing := _formal_config.duplicate(true)
	missing.erase("gold_cost")
	var missing_math = SlotEnhancementMathScript.new(missing)
	assert_false(missing_math.is_valid(), "missing cost config is invalid")
	assert_equal(missing_math.get_level_bounds(), {}, "invalid math exposes no bounds")

	var unsupported := _formal_config.duplicate(true)
	(unsupported["essence_cost"] as Dictionary)["rounding"] = "truncate"
	assert_false(SlotEnhancementMathScript.new(unsupported).is_valid(), "unsupported rounding is invalid")

	var math = SlotEnhancementMathScript.new(_formal_config)
	assert_equal(math.multiplier_for_level(-1), SlotEnhancementMathScript.INVALID_MULTIPLIER, "below-minimum multiplier is invalid")
	assert_equal(math.multiplier_for_level(51), SlotEnhancementMathScript.INVALID_MULTIPLIER, "above-maximum multiplier is invalid")
