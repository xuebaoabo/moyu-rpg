extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

var _core: Dictionary = {}
var _progression: Dictionary = {}
var _slots: Dictionary = {}
var _professions: Dictionary = {}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_core = balance.get_config("core_stats")
	_progression = balance.get_config("progression")
	_slots = balance.get_config("equipment_slots")
	_professions = balance.get_config("professions")
	_test_empty_contribution_compatibility()
	_test_flat_percentage_and_additive_stats()
	_test_damage_and_trigger_fields()
	_test_additive_same_affix_semantics()
	_test_profession_ordering_after_equipment()
	_test_no_caps_or_rounding()
	_test_battle_power_formula_unchanged()


func _test_empty_contribution_compatibility() -> void:
	var state = _new_character("mage", 30)
	var legacy: Dictionary = StatCalculatorScript.calculate(
		state, _core, _professions
	)
	var explicit_empty: Dictionary = StatCalculatorScript.calculate(
		state,
		_core,
		_professions,
		EquipmentStatAggregatorScript.empty_contribution()
	)
	assert_equal(
		explicit_empty,
		legacy,
		"explicit zero equipment contribution is fully compatible with the M2 call"
	)
	assert_approx(legacy["basic_attack_damage_multiplier"], 1.0, "basic multiplier defaults neutral")
	assert_approx(legacy["boss_damage_multiplier"], 1.0, "boss multiplier defaults neutral")
	assert_approx(legacy["full_hp_damage_multiplier"], 1.0, "full-HP multiplier defaults neutral")
	assert_approx(legacy["low_hp_damage_multiplier"], 1.0, "low-HP multiplier defaults neutral")
	assert_approx(legacy["crit_heal_max_hp_ratio"], 0.0, "crit-heal defaults disabled")


func _test_flat_percentage_and_additive_stats() -> void:
	var state = _new_character()
	var flat := _contribution()
	flat["flat_hp"] = 10.25
	flat["flat_atk"] = 2.5
	flat["flat_def"] = 1.75
	var flat_stats: Dictionary = StatCalculatorScript.calculate(
		state, _core, _professions, flat
	)
	assert_approx(flat_stats["hp"], 130.25, "flat equipment HP adds to foundation")
	assert_approx(flat_stats["atk"], 12.5, "flat equipment ATK adds to foundation")
	assert_approx(flat_stats["def"], 6.75, "flat equipment DEF adds to foundation")

	var percentages := _contribution()
	percentages["attack_percent"] = 0.25
	percentages["hp_percent"] = 0.20
	percentages["defense_percent"] = 0.30
	percentages["attack_speed_percent"] = 0.50
	var percentage_stats: Dictionary = StatCalculatorScript.calculate(
		state, _core, _professions, percentages
	)
	assert_approx(percentage_stats["atk"], 12.5, "attack_percent applies after flat ATK")
	assert_approx(percentage_stats["hp"], 144.0, "hp_percent applies after flat HP")
	assert_approx(percentage_stats["def"], 6.5, "defense_percent applies after flat DEF")
	assert_approx(percentage_stats["aps"], 1.5, "attack_speed_percent applies to base APS")

	var additive := _contribution()
	additive["crit_rate"] = 0.20
	additive["crit_damage"] = 0.35
	additive["penetration_flat"] = 7.25
	additive["haste"] = 0.40
	var additive_stats: Dictionary = StatCalculatorScript.calculate(
		state, _core, _professions, additive
	)
	assert_approx(additive_stats["crit_rate"], 0.25, "equipment crit rate adds directly")
	assert_approx(additive_stats["crit_damage_multiplier"], 1.85, "equipment crit damage adds directly")
	assert_approx(additive_stats["penetration"], 7.25, "flat penetration adds directly")
	assert_approx(additive_stats["haste"], 0.40, "equipment haste adds directly")


func _test_damage_and_trigger_fields() -> void:
	var contribution := _contribution()
	contribution["basic_attack_damage"] = 0.10
	contribution["skill_damage"] = 0.20
	contribution["burn_damage"] = 0.30
	contribution["boss_damage"] = 0.40
	contribution["full_hp_damage"] = 0.50
	contribution["low_hp_damage"] = 0.60
	contribution["low_hp_damage_activation_ratio"] = 0.40
	contribution["crit_heal_max_hp_ratio"] = 0.008
	contribution["crit_heal_internal_cooldown_seconds"] = 0.50
	var stats: Dictionary = StatCalculatorScript.calculate(
		_new_character(), _core, _professions, contribution
	)
	assert_approx(stats["basic_attack_damage_multiplier"], 1.10, "basic attack damage forms one multiplier")
	assert_approx(stats["skill_damage_multiplier"], 1.20, "skill damage multiplies the existing skill field")
	assert_approx(stats["burn_damage_multiplier"], 1.30, "burn damage multiplies the existing burn field")
	assert_approx(stats["boss_damage_multiplier"], 1.40, "boss damage forms one multiplier")
	assert_approx(stats["full_hp_damage_multiplier"], 1.50, "full-HP damage forms one multiplier")
	assert_approx(stats["low_hp_damage_multiplier"], 1.60, "low-HP damage forms one multiplier")
	assert_approx(stats["low_hp_damage_activation_ratio"], 0.40, "low-HP Repository threshold reaches final stats")
	assert_approx(stats["crit_heal_max_hp_ratio"], 0.008, "summed crit-heal ratio reaches final stats")
	assert_approx(stats["crit_heal_internal_cooldown_seconds"], 0.50, "Repository crit-heal ICD reaches final stats")


func _test_additive_same_affix_semantics() -> void:
	var contribution := _contribution()
	contribution["attack_percent"] = 0.10 + 0.15
	contribution["boss_damage"] = 0.10 + 0.10
	var stats: Dictionary = StatCalculatorScript.calculate(
		_new_character(), _core, _professions, contribution
	)
	assert_approx(stats["atk"], 12.5, "two attack_percent rolls become ATK times 1.25")
	assert_true(
		absf(float(stats["atk"]) - 12.65) > 0.1,
		"same attack_percent rolls are not multiplied independently"
	)
	assert_approx(stats["boss_damage_multiplier"], 1.20, "two boss_damage rolls form one 1.20 multiplier")


func _test_profession_ordering_after_equipment() -> void:
	var warrior_contribution := _contribution()
	warrior_contribution["flat_hp"] = 10.0
	warrior_contribution["flat_atk"] = 2.0
	warrior_contribution["flat_def"] = 1.0
	warrior_contribution["hp_percent"] = 0.10
	warrior_contribution["attack_percent"] = 0.25
	warrior_contribution["defense_percent"] = 0.20
	var warrior: Dictionary = StatCalculatorScript.calculate(
		_new_character("warrior", 20),
		_core,
		_professions,
		warrior_contribution
	)
	assert_approx(warrior["hp"], (120.0 + 10.0) * 1.10 * 1.18 * 1.05, "warrior HP modifiers run after equipment")
	assert_approx(warrior["atk"], (10.0 + 2.0) * 1.25 * 1.03, "warrior ATK modifier runs after equipment")
	assert_approx(warrior["def"], (5.0 + 1.0) * 1.20 * 1.12 * 1.05, "warrior DEF modifiers run after equipment")

	var ranger_contribution := _contribution()
	ranger_contribution["attack_speed_percent"] = 0.50
	ranger_contribution["crit_rate"] = 0.20
	var ranger: Dictionary = StatCalculatorScript.calculate(
		_new_character("ranger", 20),
		_core,
		_professions,
		ranger_contribution
	)
	assert_approx(ranger["aps"], 1.0 * 1.50 * 1.12 * 1.05, "ranger APS modifiers preserve formal order")
	assert_approx(ranger["crit_rate"], 0.05 + 0.20 + 0.04 + 0.02, "ranger CRIT additions run after equipment")

	var mage_contribution := _contribution()
	mage_contribution["skill_damage"] = 0.20
	mage_contribution["burn_damage"] = 0.30
	mage_contribution["haste"] = 0.20
	var mage: Dictionary = StatCalculatorScript.calculate(
		_new_character("mage", 30), _core, _professions, mage_contribution
	)
	assert_approx(mage["skill_damage_multiplier"], 1.20 * 1.15 * 1.05, "mage skill multipliers run after equipment")
	assert_approx(mage["burn_damage_multiplier"], 1.30 * 1.10, "mage burn milestone runs after equipment")
	assert_approx(mage["haste"], 0.20 + 0.05, "mage haste milestone runs after equipment")


func _test_no_caps_or_rounding() -> void:
	var contribution := _contribution()
	contribution["flat_atk"] = 0.123456789
	contribution["attack_percent"] = 0.234567891
	contribution["attack_speed_percent"] = 9.0
	contribution["crit_rate"] = 2.0
	contribution["haste"] = 2.0
	var before := contribution.duplicate(true)
	var stats: Dictionary = StatCalculatorScript.calculate(
		_new_character(), _core, _professions, contribution
	)
	assert_approx(stats["atk"], (10.0 + 0.123456789) * 1.234567891, "equipment math keeps full floating precision", 0.000000001)
	assert_approx(stats["aps"], 10.0, "StatCalculator does not apply the APS cap")
	assert_approx(stats["crit_rate"], 2.05, "StatCalculator does not apply the CRIT cap")
	assert_approx(stats["haste"], 2.0, "StatCalculator does not apply the HASTE cap")
	assert_equal(contribution, before, "StatCalculator does not mutate equipment contribution")


func _test_battle_power_formula_unchanged() -> void:
	var combat_math = CombatMathScript.new(_core)
	var neutral = _new_character()
	var bare_stats: Dictionary = StatCalculatorScript.calculate(
		neutral, _core, _professions
	)
	assert_equal(combat_math.battle_power(bare_stats), 132, "profession-neutral naked BattlePower baseline remains 132")

	var main_contribution := _contribution()
	main_contribution["flat_hp"] = 100.0
	main_contribution["flat_atk"] = 10.0
	main_contribution["flat_def"] = 5.0
	var main_stats: Dictionary = StatCalculatorScript.calculate(
		neutral, _core, _professions, main_contribution
	)
	assert_true(
		combat_math.battle_power(main_stats) > combat_math.battle_power(bare_stats),
		"equipment main HP/ATK/DEF naturally affect the existing BattlePower formula"
	)

	var build_contribution := _contribution()
	build_contribution["basic_attack_damage"] = 1.0
	build_contribution["skill_damage"] = 1.0
	build_contribution["boss_damage"] = 1.0
	build_contribution["burn_damage"] = 1.0
	build_contribution["full_hp_damage"] = 1.0
	build_contribution["low_hp_damage"] = 1.0
	build_contribution["crit_heal_max_hp_ratio"] = 0.01
	var build_stats: Dictionary = StatCalculatorScript.calculate(
		neutral, _core, _professions, build_contribution
	)
	assert_equal(
		combat_math.battle_power(build_stats),
		combat_math.battle_power(bare_stats),
		"build-only Affixes do not change CombatMath.battle_power inputs or formula"
	)


func _new_character(profession_id: String = "", profession_level: int = 1):
	var state = CharacterStateScript.create_default(
		_core, _progression, _slots, profession_id
	)
	if not profession_id.is_empty():
		state.set_active_profession_progress(profession_level, 0)
	return state


func _contribution() -> Dictionary:
	return EquipmentStatAggregatorScript.empty_contribution()
