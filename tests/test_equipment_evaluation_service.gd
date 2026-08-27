extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")


class StubComparisonService:
	extends RefCounted

	var result: Dictionary = {}
	var last_error: String = ""

	func _init(p_result: Dictionary) -> void:
		result = p_result.duplicate(true)

	func is_valid() -> bool:
		return true

	func preview(_candidate) -> Dictionary:
		return result.duplicate(true)

	func get_last_error() -> String:
		return last_error


var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository
var _slot_enhancement_state
var _aggregator
var _combat_math
var _skill_repository
var _evaluation_combat_rng


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_slot_enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		_slot_enhancement_state,
	)
	_combat_math = CombatMathScript.new(_configs["core_stats"])
	_skill_repository = SkillRepositoryScript.new(_configs["skills"])
	assert_true(_equipment_repository.is_valid(), "evaluation EquipmentRepository initializes")
	assert_true(_affix_repository.is_valid(), "evaluation AffixRepository initializes")
	assert_true(_aggregator.is_valid(), "evaluation EquipmentStatAggregator initializes")
	_test_policy_baseline()
	_test_primary_skill_and_profession_relevance()
	_test_formal_caps_haste_and_penetration()
	_test_build_modifier_contributions()
	_test_conditional_traits_stay_out_of_core_metrics()
	_test_battle_power_and_ehp_consistency()
	_test_deterministic_read_only_and_zero_rng()
	_test_undefined_percent_delta_is_explicit()
	_test_legendary_rule_synergy_sealed_active_and_duplicate()


func _test_legendary_rule_synergy_sealed_active_and_duplicate() -> void:
	var character = _new_character("warrior", 1)
	character.global_layer = 27
	var loadout = EquipmentLoadoutScript.new()
	var current_weapon = EquipmentInstanceScript.new(
		"rule-current", "weapon", 1, EquipmentRarityScript.COMMON,
		{"atk": 100.0, "hp": 0.0, "def": 0.0}, []
	)
	var duplicate_ring = EquipmentInstanceScript.new(
		"rule-duplicate", "ring", 1, EquipmentRarityScript.LEGENDARY,
		{"atk": 0.0, "hp": 0.0, "def": 0.0},
		_rule_test_affixes(), "burn_can_crit", true
	)
	var snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		snapshot[slot] = null
	snapshot[EquipmentSlotScript.WEAPON] = current_weapon
	snapshot[EquipmentSlotScript.RING] = duplicate_ring
	assert_true(loadout.restore_snapshot(snapshot), loadout.get_last_error())
	var candidate = EquipmentInstanceScript.new(
		"rule-candidate", "weapon", 1, EquipmentRarityScript.LEGENDARY,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
		_rule_test_affixes(), "burn_can_crit", true
	)
	var service = _new_service(character, loadout)
	var sealed = service.evaluate(candidate)
	assert_true(sealed.is_success(), "Legendary Rule candidate evaluates without exact DPS simulation: %s / %s" % [sealed.error, sealed.diagnostic])
	assert_equal(sealed.legendary_rule_id, "burn_can_crit", "Rule identity is retained")
	assert_equal(sealed.legendary_rule_state, "sealed", "layer 27 Rule is reported sealed")
	assert_true(sealed.legendary_rule_duplicate, "same Rule in another slot is reported duplicate")
	assert_true(sealed.synergy_reasons.has("legendary_rule_synergy"), "Legendary Rule synergy reason is present")
	var classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	var recommendation = classifier.classify(sealed)
	assert_true(recommendation.is_success(), "Rule candidate recommendation is valid")
	assert_equal(recommendation.classification, "build_candidate", "Rule Legendary is not a deterministic clear downgrade from generic metrics alone")
	assert_true(recommendation.reason_codes.has("legendary_rule_synergy"), "recommendation retains Rule reason")
	character.global_layer = 28
	var active = service.evaluate(candidate)
	assert_equal(active.legendary_rule_state, "active", "layer 28 Rule is reported active")
	var different = EquipmentInstanceScript.new(
		"different-rule", "weapon", 1, EquipmentRarityScript.LEGENDARY,
		{"atk": 1.0, "hp": 0.0, "def": 0.0},
		_rule_test_affixes(), "low_hp_crit_damage", true
	)
	assert_false(service.evaluate(different).legendary_rule_duplicate, "different Rule is not reported as non-stacking duplicate")


func _rule_test_affixes() -> Array[Dictionary]:
	return [
		_affix("attack_percent", 0.05),
		_affix("hp_percent", 0.05),
		_affix("defense_percent", 0.05),
		_affix("crit_rate", 0.02),
	]


func _test_policy_baseline() -> void:
	var config: Dictionary = _configs["equipment_evaluation"]
	var thresholds: Dictionary = config["thresholds"]
	assert_approx(float(thresholds["noise_percent"]), 0.02, "M9 Noise threshold is data-driven")
	assert_approx(float(thresholds["meaningful_percent"]), 0.05, "M9 Meaningful threshold is data-driven")
	assert_approx(float(thresholds["downgrade_major_percent"]), 0.08, "M9 major downgrade threshold is data-driven")
	assert_approx(float(thresholds["strong_percent"]), 0.10, "M9 Strong threshold is data-driven")
	assert_approx(float(thresholds["conditional_build_percent"]), 0.15, "M9 conditional threshold is data-driven")
	assert_approx(float(thresholds["crit_heal_absolute"]), 0.0025, "M9 Crit Heal threshold is data-driven")


func _test_primary_skill_and_profession_relevance() -> void:
	for profession_id in ["warrior", "ranger", "mage"]:
		var character = _new_character(profession_id, 1)
		var loadout = EquipmentLoadoutScript.new()
		var candidate = _common_item("%s-primary" % profession_id, "weapon", {})
		var result = _new_service(character, loadout).evaluate(candidate)
		assert_true(result.is_success(), "%s evaluation succeeds" % profession_id)
		if not result.is_success():
			continue
		var stats: Dictionary = _final_stats(character, loadout)
		var skill: Dictionary = _skill_repository.get_primary_skill(profession_id)
		var breakdown: Dictionary = result.current_output_breakdown
		var crit_expectation: float = (
			1.0
			+ _combat_math.capped_crit_rate(float(stats["crit_rate"]))
			* (float(stats["crit_damage_multiplier"]) - 1.0)
		)
		var expected_basic: float = (
			float(stats["atk"])
			* _combat_math.capped_attacks_per_second(float(stats["aps"]))
			* crit_expectation
			* float(stats["basic_attack_damage_multiplier"])
		)
		var expected_direct: float = (
			float(stats["atk"])
			* float(skill["damage_coefficient"])
			* float(skill["hit_count"])
			* crit_expectation
			* float(stats["skill_damage_multiplier"])
			/ _combat_math.real_cooldown(
				float(skill["cooldown_seconds"]), float(stats["haste"])
			)
		)
		assert_equal(result.primary_skill_id, skill["id"], "%s primary skill comes from SkillRepository" % profession_id)
		assert_approx(float(breakdown["basic_per_second"]), expected_basic, "%s formal BasicPerSecond" % profession_id)
		assert_approx(float(breakdown["direct_skill_per_second"]), expected_direct, "%s configured coefficient × hit_count contribution" % profession_id)
		assert_approx(float(breakdown["direct_coefficient"]), float(skill["damage_coefficient"]) * float(skill["hit_count"]), "%s configured DirectCoefficient" % profession_id)
		assert_true(bool(result.build_traits["basic_attack_damage"]["relevant"]), "%s can consume basic-attack damage" % profession_id)
		assert_true(bool(result.build_traits["skill_damage"]["relevant"]), "%s can consume primary-skill damage" % profession_id)
		for trait_id in ["boss_damage", "full_hp_damage", "low_hp_damage"]:
			assert_true(bool(result.build_traits[trait_id]["relevant"]), "%s has player damage packets for %s" % [profession_id, trait_id])
		assert_true(bool(result.build_traits["crit_heal"]["relevant"]), "%s has CRIT and a crit-capable player packet" % profession_id)
		if profession_id == "mage":
			var burn: Dictionary = skill["status_on_hit"]
			var cooldown: float = _combat_math.real_cooldown(float(skill["cooldown_seconds"]), float(stats["haste"]))
			var frequency: float = minf(
				1.0 / float(burn["tick_interval_seconds"]),
				(float(burn["duration_seconds"]) / float(burn["tick_interval_seconds"])) / cooldown,
			)
			var expected_burn: float = (
				float(stats["atk"])
				* float(burn["damage_coefficient"])
				* frequency
				* float(stats["skill_damage_multiplier"])
				* float(stats["burn_damage_multiplier"])
			)
			assert_approx(float(breakdown["burn_tick_frequency"]), frequency, "Mage burn uses refresh-aware steady-state frequency")
			assert_approx(float(breakdown["burn_per_second"]), expected_burn, "Mage formal burn contributes to output")
			assert_true(bool(result.build_traits["burn_damage"]["relevant"]), "Mage burn trait is relevant through formal Fireball status")
		else:
			assert_approx(float(breakdown["burn_per_second"]), 0.0, "%s has no burn contribution" % profession_id)
			assert_false(bool(result.build_traits["burn_damage"]["relevant"]), "%s burn trait is irrelevant without a formal burn source" % profession_id)
		assert_approx(
			result.current_general_output_index,
			(
				float(breakdown["basic_per_second"])
				+ float(breakdown["direct_skill_per_second"])
				+ float(breakdown["burn_per_second"])
			) * float(breakdown["penetration_factor"]),
			"%s GeneralOutputIndex is the formal component sum" % profession_id,
		)


func _test_formal_caps_haste_and_penetration() -> void:
	var character = _new_character("warrior", 1)
	var capped_stats := _synthetic_stats()
	capped_stats["aps"] = 10.0
	capped_stats["crit_rate"] = 2.0
	capped_stats["haste"] = 2.0
	var capped = _stub_evaluation(character, capped_stats, capped_stats)
	assert_true(capped.is_success(), "synthetic capped evaluation succeeds")
	assert_approx(float(capped.current_output_breakdown["capped_aps"]), 5.0, "Evaluation reuses formal APS cap")
	assert_approx(float(capped.current_output_breakdown["capped_crit_rate"]), 0.75, "Evaluation reuses formal CRIT cap")
	assert_approx(float(capped.current_output_breakdown["crit_expectation"]), 1.375, "CritExpectation uses capped CRIT")
	assert_approx(float(capped.current_output_breakdown["real_cooldown_seconds"]), 2.0, "Evaluation reuses formal HASTE cap through real_cooldown")

	var no_haste := _synthetic_stats()
	var capped_haste := no_haste.duplicate(true)
	capped_haste["haste"] = 1.0
	var haste_result = _stub_evaluation(character, no_haste, capped_haste)
	assert_true(haste_result.is_success(), "HASTE comparison succeeds")
	assert_approx(
		float(haste_result.preview_output_breakdown["direct_skill_per_second"]),
		float(haste_result.current_output_breakdown["direct_skill_per_second"]) * 2.0,
		"100 percent HASTE doubles primary-skill per-second contribution",
	)
	assert_true(float(haste_result.output_delta_percent) > 0.0, "HASTE increases GeneralOutputIndex")

	var no_penetration := _synthetic_stats()
	var penetration := no_penetration.duplicate(true)
	penetration["penetration"] = 100.0
	var penetration_result = _stub_evaluation(character, no_penetration, penetration)
	assert_true(penetration_result.is_success(), "PEN comparison succeeds")
	assert_approx(float(penetration_result.current_output_breakdown["penetration_factor"]), 1.0, "zero PEN has neutral factor")
	assert_approx(float(penetration_result.preview_output_breakdown["penetration_factor"]), 2.0, "PEN reuses BattlePower penetration_scale")
	assert_approx(penetration_result.preview_general_output_index, penetration_result.current_general_output_index * 2.0, "PEN factor multiplies the formal component sum")


func _test_build_modifier_contributions() -> void:
	var warrior = _new_character("warrior", 1)
	var basic = _evaluate_affix(warrior, "basic_attack_damage", 0.05)
	assert_true(basic.is_success(), "basic-attack modifier evaluation succeeds")
	assert_approx(float(basic.preview_output_breakdown["basic_per_second"]), float(basic.current_output_breakdown["basic_per_second"]) * 1.05, "basic_attack_damage_multiplier affects only BasicPerSecond")
	assert_approx(float(basic.preview_output_breakdown["direct_skill_per_second"]), float(basic.current_output_breakdown["direct_skill_per_second"]), "basic attack modifier leaves direct skill contribution unchanged")
	_assert_multiplier_trait(basic, "basic_attack_damage", 1.0, 1.05, 0.05)

	var mage = _new_character("mage", 1)
	var skill = _evaluate_affix(mage, "skill_damage", 0.05)
	assert_true(skill.is_success(), "skill modifier evaluation succeeds")
	assert_approx(float(skill.preview_output_breakdown["direct_skill_per_second"]), float(skill.current_output_breakdown["direct_skill_per_second"]) * 1.05, "skill_damage_multiplier affects direct skill contribution")
	assert_approx(float(skill.preview_output_breakdown["burn_per_second"]), float(skill.current_output_breakdown["burn_per_second"]) * 1.05, "skill_damage_multiplier remains in burn source semantics")
	_assert_multiplier_trait(skill, "skill_damage", 1.15, 1.15 * 1.05, 0.05)

	var mage_burn = _evaluate_affix(mage, "burn_damage", 0.05)
	assert_true(mage_burn.is_success(), "Mage burn modifier evaluation succeeds")
	assert_approx(float(mage_burn.preview_output_breakdown["burn_per_second"]), float(mage_burn.current_output_breakdown["burn_per_second"]) * 1.05, "burn_damage_multiplier affects Mage burn")
	assert_approx(float(mage_burn.preview_output_breakdown["direct_skill_per_second"]), float(mage_burn.current_output_breakdown["direct_skill_per_second"]), "burn modifier leaves direct Fireball contribution unchanged")

	for profession_id in ["warrior", "ranger"]:
		var result = _evaluate_affix(_new_character(profession_id, 1), "burn_damage", 0.05)
		assert_true(result.is_success(), "%s burn-only candidate remains evaluable" % profession_id)
		assert_approx(result.preview_general_output_index, result.current_general_output_index, "%s burn modifier cannot change output without a burn source" % profession_id)
		assert_false(bool(result.build_traits["burn_damage"]["relevant"]), "%s burn modifier remains profession-irrelevant" % profession_id)


func _test_conditional_traits_stay_out_of_core_metrics() -> void:
	var character = _new_character("mage", 1)
	var loadout = EquipmentLoadoutScript.new()
	var candidate = EquipmentInstanceScript.new(
		"conditional-traits",
		"weapon",
		1,
		EquipmentRarityScript.LEGENDARY,
		{},
		[
			_affix("boss_damage", 0.05),
			_affix("full_hp_damage", 0.06),
			_affix("low_hp_damage", 0.07),
			_affix("crit_heal", 0.0015),
		],
		"boss_opening_damage",
		true,
	)
	var result = _new_service(character, loadout).evaluate(candidate)
	assert_true(result.is_success(), "conditional Build trait candidate evaluates: %s / %s" % [result.error, result.diagnostic])
	assert_equal(result.preview_battle_power, result.current_battle_power, "conditional Build traits stay out of BattlePower")
	assert_approx(result.preview_general_output_index, result.current_general_output_index, "Boss / Full HP / Low HP / Crit Heal stay out of GeneralOutputIndex")
	assert_approx(result.preview_ehp, result.current_ehp, "conditional traits stay out of formal EHP")
	for trait_id in ["boss_damage", "full_hp_damage", "low_hp_damage"]:
		assert_true(float(result.build_traits[trait_id]["absolute_delta"]) > 0.0, "%s trait data is preserved" % trait_id)
		assert_true(bool(result.build_traits[trait_id]["relevant"]), "%s relevance is driven by player damage packets" % trait_id)
	var crit_heal: Dictionary = result.build_traits["crit_heal"]
	assert_approx(float(crit_heal["current_value"]), 0.0, "Crit Heal current absolute ratio is retained")
	assert_approx(float(crit_heal["preview_value"]), 0.0015, "Crit Heal preview absolute ratio is retained")
	assert_approx(float(crit_heal["absolute_delta"]), 0.0015, "Crit Heal absolute delta is retained")
	assert_equal(crit_heal["relative_delta_percent"], null, "Crit Heal does not invent a multiplier relative delta")


func _test_battle_power_and_ehp_consistency() -> void:
	var character = _new_character("warrior", 20)
	var current_loadout = EquipmentLoadoutScript.new()
	var candidate = _common_item(
		"formal-core-metrics",
		"weapon",
		{"hp": 20.0, "atk": 7.0, "def": 4.0},
	)
	var result = _new_service(character, current_loadout).evaluate(candidate)
	assert_true(result.is_success(), "core metric consistency fixture evaluates")
	var preview_loadout = EquipmentLoadoutScript.new()
	assert_true(
		preview_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON, candidate
		),
		"core metric fixture builds only a detached expected Loadout",
	)
	var current_stats: Dictionary = _final_stats(character, current_loadout)
	var preview_stats: Dictionary = _final_stats(character, preview_loadout)
	var expected_current_battle_power: int = _combat_math.battle_power(current_stats)
	var expected_preview_battle_power: int = _combat_math.battle_power(preview_stats)
	var expected_current_ehp: float = _combat_math.effective_hp(
		float(current_stats["hp"]), float(current_stats["def"])
	)
	var expected_preview_ehp: float = _combat_math.effective_hp(
		float(preview_stats["hp"]), float(preview_stats["def"])
	)
	assert_true(result.current_slot_empty, "empty-slot metadata is preserved for M9-02")
	assert_equal(result.current_battle_power, expected_current_battle_power, "current BattlePower equals CombatMath")
	assert_equal(result.preview_battle_power, expected_preview_battle_power, "preview BattlePower equals CombatMath")
	assert_equal(result.battle_power_delta, expected_preview_battle_power - expected_current_battle_power, "BattlePower absolute delta uses formal values")
	assert_approx(float(result.battle_power_delta_percent), float(expected_preview_battle_power) / float(expected_current_battle_power) - 1.0, "BattlePower percent delta is safe current-to-preview ratio")
	assert_approx(result.current_ehp, expected_current_ehp, "current EHP equals CombatMath.effective_hp")
	assert_approx(result.preview_ehp, expected_preview_ehp, "preview EHP equals CombatMath.effective_hp")
	assert_approx(float(result.ehp_delta_percent), expected_preview_ehp / expected_current_ehp - 1.0, "EHP percent delta is safe current-to-preview ratio")


func _test_deterministic_read_only_and_zero_rng() -> void:
	var character = _new_character("ranger", 20)
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var equipped = _common_item("evaluation-equipped", "helmet", {"hp": 5.0})
	var candidate = EquipmentInstanceScript.new(
		"evaluation-candidate",
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{"atk": 4.0},
		[_affix("haste", 0.04)],
	)
	assert_true(loadout._set_item_for_transfer(EquipmentSlotScript.HELMET, equipped), "purity fixture equips an unrelated item")
	assert_true(inventory.add_item(candidate), "purity fixture stores candidate in Inventory")
	var session_rng = ScriptedSeedRNGScript.new([101])
	_evaluation_combat_rng = ScriptedRNGScript.new([0.25, 0.75, 0.50, 0.10], 101)
	var session = BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": _skill_repository,
			"session_rng": session_rng,
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(_configs),
			"combat_rng_factory": Callable(self, "_create_evaluation_combat_rng"),
			"equipment_loadout": loadout,
			"equipment_stat_aggregator": _aggregator,
			"slot_enhancement_state": _slot_enhancement_state,
		}
	)
	assert_true(session.start_auto_battle(), "purity fixture starts a real CombatState snapshot")
	var loot_rng = ScriptedSeedRNGScript.new([303])
	var character_before: Dictionary = character.to_dictionary()
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var enhancement_before: Dictionary = _slot_enhancement_state.levels_snapshot()
	var session_before: Dictionary = session.get_state()
	var combat_before: Dictionary = session.get_current_combat_state()
	var session_rng_before: int = session_rng.call_count
	var combat_rng_before: int = _evaluation_combat_rng.call_count
	var service = _new_service(character, loadout)
	var first = service.evaluate(candidate)
	var second = service.evaluate(candidate)
	assert_true(first.is_success(), "first deterministic evaluation succeeds")
	assert_equal(second.to_dictionary(), first.to_dictionary(), "same input produces a byte-equivalent structured EvaluationResult")
	assert_equal(character.to_dictionary(), character_before, "Evaluation does not mutate CharacterState")
	assert_equal(inventory.get_items(), inventory_before, "Evaluation does not mutate Inventory or order")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "Evaluation does not mutate Loadout ownership")
	assert_equal(_slot_enhancement_state.levels_snapshot(), enhancement_before, "Evaluation does not mutate SlotEnhancementState")
	assert_equal(session.get_state(), session_before, "Evaluation does not mutate gameplay Session state")
	assert_equal(session.get_current_combat_state(), combat_before, "Evaluation does not mutate existing CombatState")
	assert_equal(session_rng.call_count, session_rng_before, "Evaluation consumes no Session RNG")
	assert_equal(_evaluation_combat_rng.call_count, combat_rng_before, "Evaluation consumes no Combat RNG")
	assert_equal(loot_rng.call_count, 0, "Evaluation consumes no Loot RNG")
	var current_formal_stats: Dictionary = _final_stats(character, loadout)
	assert_equal(first.current_battle_power, _combat_math.battle_power(current_formal_stats), "current BattlePower matches formal CombatMath")
	assert_equal(first.preview_battle_power, int(first.current_battle_power + first.battle_power_delta), "preview BattlePower and delta are internally consistent")
	assert_approx(first.current_ehp, _combat_math.effective_hp(float(current_formal_stats["hp"]), float(current_formal_stats["def"])), "current EHP matches formal CombatMath")
	assert_true(_all_numbers_finite(first.to_dictionary()), "valid EvaluationResult contains no NaN or Inf")
	for forbidden_field in ["recommendation", "classification", "strong_recommendation", "build_candidate", "sidegrade", "clear_downgrade"]:
		assert_false(first.to_dictionary().has(forbidden_field), "M9-01 does not produce classification field '%s'" % forbidden_field)


func _test_undefined_percent_delta_is_explicit() -> void:
	var character = _new_character("warrior", 1)
	var current := _synthetic_stats()
	current["hp"] = 0.0
	current["atk"] = 0.0
	current["def"] = 0.0
	var preview := _synthetic_stats()
	var empty_slot_result = _stub_evaluation(character, current, preview, true)
	assert_true(
		empty_slot_result.is_success(),
		"empty-slot evaluation remains usable for M9-02 fill priority",
	)
	assert_true(
		empty_slot_result.current_slot_empty,
		"empty-slot zero baseline is explicitly identified",
	)
	assert_equal(
		empty_slot_result.output_delta_percent,
		null,
		"empty-slot undefined percent remains a null metric sentinel",
	)
	var result = _stub_evaluation(character, current, preview, false)
	assert_false(result.is_success(), "zero metric baseline makes evaluation unavailable")
	assert_equal(result.error, EquipmentEvaluationServiceScript.ERROR_UNDEFINED_PERCENT_DELTA, "zero baseline has a stable sentinel error")
	assert_true(result.unavailable_metrics.has("battle_power"), "zero BattlePower baseline is named")
	assert_true(result.unavailable_metrics.has("general_output_index"), "zero output baseline is named")
	assert_true(result.unavailable_metrics.has("ehp"), "zero EHP baseline is named")
	assert_equal(result.battle_power_delta_percent, null, "BattlePower percent sentinel is null")
	assert_equal(result.output_delta_percent, null, "output percent sentinel is null")
	assert_equal(result.ehp_delta_percent, null, "EHP percent sentinel is null")
	assert_false(result.diagnostic.contains("999"), "invalid percent does not fabricate +999 percent")
	assert_true(_all_numbers_finite(result.to_dictionary()), "invalid sentinel result still contains no NaN or Inf")


func _new_service(character, loadout):
	var comparison = EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": _equipment_repository,
			"affix_repository": _affix_repository,
			"equipment_stat_aggregator": _aggregator,
			"slot_enhancement_state": _slot_enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": _combat_math,
		}
	)
	return EquipmentEvaluationServiceScript.new(
		{
			"character_state": character,
			"equipment_comparison_service": comparison,
			"combat_math": _combat_math,
			"skill_repository": _skill_repository,
			"feature_unlock_resolver": FeatureUnlockResolverScript.new(
				_configs["progression"]
			),
			"equipment_loadout": loadout,
			"affix_repository": _affix_repository,
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	)


func _stub_evaluation(
	character,
	current_stats: Dictionary,
	preview_stats: Dictionary,
	current_slot_empty: bool = true
):
	var candidate = _common_item("stub-candidate", "weapon", {})
	var current_equipment: Variant = (
		null
		if current_slot_empty
		else _common_item("stub-current", "weapon", {})
	)
	var comparison = StubComparisonService.new(
		{
			"slot": EquipmentSlotScript.WEAPON,
			"current_equipment": current_equipment,
			"candidate_equipment": candidate,
			"current_final_stats": current_stats.duplicate(true),
			"preview_final_stats": preview_stats.duplicate(true),
			"current_battle_power": _combat_math.battle_power(current_stats),
			"preview_battle_power": _combat_math.battle_power(preview_stats),
			"battle_power_delta": _combat_math.battle_power(preview_stats) - _combat_math.battle_power(current_stats),
		}
	)
	return EquipmentEvaluationServiceScript.new(
		{
			"character_state": character,
			"equipment_comparison_service": comparison,
			"combat_math": _combat_math,
			"skill_repository": _skill_repository,
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	).evaluate(candidate)


func _evaluate_affix(character, affix_id: String, value: float):
	var candidate = EquipmentInstanceScript.new(
		"candidate-%s-%s" % [character.profession_id, affix_id],
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{},
		[_affix(affix_id, value)],
	)
	return _new_service(character, EquipmentLoadoutScript.new()).evaluate(candidate)


func _assert_multiplier_trait(
	result, trait_id: String, current_value: float, preview_value: float, delta: float
) -> void:
	var trait_data: Dictionary = result.build_traits[trait_id]
	assert_approx(float(trait_data["current_value"]), current_value, "%s current multiplier" % trait_id)
	assert_approx(float(trait_data["preview_value"]), preview_value, "%s preview multiplier" % trait_id)
	assert_approx(float(trait_data["absolute_delta"]), preview_value - current_value, "%s absolute delta" % trait_id)
	assert_approx(float(trait_data["relative_delta_percent"]), delta, "%s relative delta ratio" % trait_id)


func _new_character(profession_id: String, profession_level: int):
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id,
	)
	character.set_active_profession_progress(profession_level, 0)
	return character


func _final_stats(character, loadout) -> Dictionary:
	return StatCalculatorScript.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		_aggregator.aggregate(loadout),
	)


func _synthetic_stats() -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 10.0,
		"def": 10.0,
		"aps": 1.0,
		"crit_rate": 0.05,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"basic_attack_damage_multiplier": 1.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
		"boss_damage_multiplier": 1.0,
		"full_hp_damage_multiplier": 1.0,
		"low_hp_damage_multiplier": 1.0,
		"crit_heal_max_hp_ratio": 0.0,
	}


func _common_item(instance_id: String, template_id: String, main_stats: Dictionary):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		main_stats,
		[],
	)


func _affix(affix_id: String, value: float) -> Dictionary:
	var definition: Dictionary = _affix_repository.get_affix(affix_id)
	return {
		"affix_id": affix_id,
		"tier_id": "t1",
		"value_kind": String(definition["value_kind"]),
		"value": value,
	}


func _create_evaluation_combat_rng(_seed_value: int):
	return _evaluation_combat_rng


static func _all_numbers_finite(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			return is_finite(float(value))
		TYPE_DICTIONARY:
			for nested_value in (value as Dictionary).values():
				if not _all_numbers_finite(nested_value):
					return false
		TYPE_ARRAY:
			for nested_value in value as Array:
				if not _all_numbers_finite(nested_value):
					return false
	return true
