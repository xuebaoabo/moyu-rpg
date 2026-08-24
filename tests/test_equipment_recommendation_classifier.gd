extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CombatStateScript = preload("res://scripts/combat/combat_state.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationResultScript = preload(
	"res://scripts/equipment/equipment_evaluation_result.gd"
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
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

var _configs: Dictionary = {}
var _classifier


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	assert_true(_classifier.is_valid(), "formal equipment evaluation policy initializes classifier")

	_test_invalid_and_empty_slot()
	_test_strong_boundaries_and_precedence()
	_test_core_tradeoffs()
	_test_direct_build_traits_and_relevance()
	_test_conditional_build_traits()
	_test_crit_heal_preview_relevance()
	_test_clear_downgrade_and_sidegrade()
	_test_reason_order_noise_and_determinism()
	_test_policy_is_data_driven()
	_test_tolerance_aware_numeric_boundaries()
	_test_real_full_hp_exact_boundary()
	_test_real_evaluation_build_overrides_battle_power_decline()


func _test_invalid_and_empty_slot() -> void:
	var invalid = _evaluation(
		{
			"evaluation_valid": false,
			"error": "undefined_percent_delta",
			"diagnostic": "battle_power is unavailable",
			"unavailable_metrics": ["battle_power"],
		}
	)
	var invalid_result = _classifier.classify(invalid)
	assert_false(invalid_result.recommendation_valid, "invalid evaluation remains unavailable")
	assert_equal(invalid_result.classification, "", "invalid evaluation has no fabricated classification")
	assert_equal(invalid_result.reason_codes, ["evaluation_unavailable"], "invalid evaluation has explicit reason")
	assert_equal(invalid_result.upstream_evaluation_error, "undefined_percent_delta", "upstream error is preserved")
	assert_equal(invalid_result.upstream_evaluation_diagnostic, "battle_power is unavailable", "upstream diagnostic is preserved")
	assert_equal(invalid_result.upstream_unavailable_metrics, ["battle_power"], "upstream unavailable metrics are preserved")
	assert_equal(invalid_result.candidate_equipment_instance_id, "candidate", "candidate identity is preserved")
	assert_equal(invalid_result.current_equipment_instance_id, "current", "current identity is preserved")
	assert_equal(invalid_result.slot_id, "weapon", "slot identity is preserved")
	assert_equal(invalid_result.profession_id, "warrior", "profession identity is preserved")

	var empty = _evaluation(
		{
			"current_slot_empty": true,
			"current_equipment_instance_id": "",
			"battle_power_delta_percent": null,
			"output_delta_percent": null,
			"ehp_delta_percent": null,
		}
	)
	var empty_result = _classifier.classify(empty)
	_assert_classification(empty_result, "strong_recommendation", "empty slot is Strong")
	assert_equal(empty_result.reason_codes, ["fills_empty_slot"], "empty slot reason has first-rule priority")

	var malformed = _evaluation({"output_delta_percent": null})
	var malformed_result = _classifier.classify(malformed)
	assert_false(malformed_result.recommendation_valid, "non-empty valid evaluation with null core metric is rejected")
	assert_equal(malformed_result.reason_codes, ["evaluation_unavailable"], "malformed metrics never become zero deltas")


func _test_strong_boundaries_and_precedence() -> void:
	var two_meaningful = _classify_core(0.05, 0.05, 0.0)
	_assert_classification(two_meaningful, "strong_recommendation", "two exact +5% metrics are Strong")
	assert_equal(two_meaningful.reason_codes, ["battle_power_up", "output_up"], "equal Strong reasons use stable core order")

	var one_strong = _classify_core(0.02, 0.10, 0.01)
	_assert_classification(one_strong, "strong_recommendation", "one exact +10% metric is Strong")
	assert_equal(one_strong.reason_codes, ["output_up", "battle_power_up"], "Strong reasons place threshold trigger before non-noise support")

	var exact_decline = _classify_core(0.10, 0.01, -0.05)
	_assert_classification(exact_decline, "build_candidate", "exact -5% blocks Strong and forms tradeoff")

	var traits := _traits(
		{"skill_damage": _trait(0.10, true)}
	)
	var strong_with_build = _classifier.classify(
		_evaluation(
			{
				"battle_power_delta_percent": 0.05,
				"output_delta_percent": 0.05,
				"build_traits": traits,
			}
		)
	)
	_assert_classification(strong_with_build, "strong_recommendation", "Strong takes priority over Build trait")
	assert_equal(strong_with_build.reason_codes, ["battle_power_up", "output_up", "skill_build"], "Strong reasons precede related Build trait")


func _test_core_tradeoffs() -> void:
	var output = _classify_core(0.0, 0.10, -0.05)
	_assert_classification(output, "build_candidate", "Output +10 and EHP -5 is Build")
	assert_equal(output.reason_codes[0], "output_tradeoff", "Output tradeoff is primary")

	var survival = _classify_core(0.0, -0.05, 0.10)
	_assert_classification(survival, "build_candidate", "EHP +10 and Output -5 is Build")
	assert_equal(survival.reason_codes[0], "survivability_tradeoff", "survivability tradeoff is primary")

	var battle_power = _classify_core(0.10, -0.05, 0.0)
	_assert_classification(battle_power, "build_candidate", "BattlePower +10 tradeoff is Build")
	assert_equal(battle_power.reason_codes[0], "battle_power_up", "BattlePower is the formal core reason")

	var largest = _classify_core(0.11, 0.14, -0.05)
	assert_equal(largest.reason_codes[0], "output_tradeoff", "largest core uplift determines tradeoff reason")


func _test_direct_build_traits_and_relevance() -> void:
	for case in [
		["basic_attack_damage", "basic_attack_build"],
		["skill_damage", "skill_build"],
	]:
		var result = _classify_trait(String(case[0]), 0.10, true)
		_assert_classification(result, "build_candidate", "%s exact +10 is Build" % case[0])
		assert_equal(result.reason_codes[0], String(case[1]), "%s has formal reason" % case[0])

	var mage_burn = _classifier.classify(
		_evaluation(
			{
				"profession_id": "mage",
				"build_traits": _traits(
					{"burn_damage": _trait(0.10, true)}
				),
			}
		)
	)
	_assert_classification(mage_burn, "build_candidate", "Mage preview-relevant burn is Build")
	assert_equal(mage_burn.reason_codes[0], "burn_build", "Mage burn reason is formal")

	for profession_id in ["warrior", "ranger"]:
		var irrelevant = _classifier.classify(
			_evaluation(
				{
					"profession_id": profession_id,
					"build_traits": _traits(
						{"burn_damage": _trait(0.20, false, true)}
					),
				}
			)
		)
		_assert_classification(irrelevant, "sidegrade", "%s dead preview burn is not Build" % profession_id)
		assert_false(irrelevant.reason_codes.has("burn_build"), "%s receives no burn reason" % profession_id)


func _test_conditional_build_traits() -> void:
	for case in [
		["boss_damage", "boss_build"],
		["full_hp_damage", "full_hp_build"],
		["low_hp_damage", "low_hp_build"],
	]:
		var result = _classify_trait(String(case[0]), 0.15, true)
		_assert_classification(result, "build_candidate", "%s exact +15 is Build" % case[0])
		assert_equal(result.reason_codes[0], String(case[1]), "%s has formal reason" % case[0])
	var below = _classify_trait("boss_damage", 0.14999, true)
	_assert_classification(below, "sidegrade", "conditional trait below 15% stays Sidegrade")
	assert_false(below.reason_codes.has("boss_build"), "sub-threshold Boss trait has no Build reason")
	var preview_dead = _classify_trait("full_hp_damage", 0.20, false, true)
	_assert_classification(preview_dead, "sidegrade", "current-only relevance cannot promote dead preview trait")


func _test_crit_heal_preview_relevance() -> void:
	var exact = _classifier.classify(
		_evaluation(
			{
				"build_traits": _traits(
					{"crit_heal": _crit_heal_trait(0.0025, true)}
				),
			}
		)
	)
	_assert_classification(exact, "build_candidate", "exact Crit Heal absolute threshold is Build")
	assert_equal(exact.reason_codes[0], "crit_heal_build", "Crit Heal has formal reason")

	var below = _classifier.classify(
		_evaluation(
			{
				"build_traits": _traits(
					{"crit_heal": _crit_heal_trait(0.002499, true)}
				),
			}
		)
	)
	_assert_classification(below, "sidegrade", "Crit Heal below absolute threshold is not Build")

	var preview_crit_zero = _classifier.classify(
		_evaluation(
			{
				"build_traits": _traits(
					{"crit_heal": _crit_heal_trait(0.01, false, true)}
				),
			}
		)
	)
	_assert_classification(preview_crit_zero, "sidegrade", "Crit Heal cannot trigger when preview CRIT relevance is false")
	assert_false(preview_crit_zero.reason_codes.has("crit_heal_build"), "dead preview Crit Heal has no Build reason")


func _test_clear_downgrade_and_sidegrade() -> void:
	var downgrade = _classify_core(-0.08, -0.08, -0.02)
	_assert_classification(downgrade, "clear_downgrade", "two exact -8% metrics are clear downgrade")
	assert_equal(downgrade.reason_codes, ["multi_core_down"], "clear downgrade starts with formal aggregate reason")

	var compensated = _classify_core(-0.09, -0.12, 0.05)
	_assert_classification(compensated, "sidegrade", "exact +5% compensation blocks clear downgrade")
	assert_equal(compensated.reason_codes, ["survivability_up"], "compensating core improvement is retained")

	var sidegrade = _classify_core(0.03, -0.04, 0.01)
	_assert_classification(sidegrade, "sidegrade", "ordinary small tradeoff is Sidegrade")
	assert_equal(sidegrade.reason_codes, ["battle_power_up"], "Sidegrade exposes non-noise positive core change")


func _test_reason_order_noise_and_determinism() -> void:
	var ordered_evaluation = _evaluation(
		{
			"battle_power_delta_percent": 0.03,
			"output_delta_percent": 0.14,
			"ehp_delta_percent": -0.08,
			"build_traits": _traits(
				{
					"basic_attack_damage": _trait(0.10, true),
					"boss_damage": _trait(0.15, true),
				}
			),
		}
	)
	var before: Dictionary = ordered_evaluation.to_dictionary()
	var first = _classifier.classify(ordered_evaluation)
	var second = _classifier.classify(ordered_evaluation)
	assert_equal(first.to_dictionary(), second.to_dictionary(), "same input classification is byte-for-byte deterministic")
	assert_equal(
		first.reason_codes,
		["output_tradeoff", "basic_attack_build", "boss_build", "output_up", "battle_power_up"],
		"reason codes use trigger, Build trait, then descending core order",
	)
	assert_equal(first.reason_codes.size(), _unique_count(first.reason_codes), "reason codes contain no duplicates")
	assert_equal(ordered_evaluation.to_dictionary(), before, "classifier does not mutate EvaluationResult")

	var noise = _classify_core(0.01999, 0.0, 0.0)
	assert_equal(noise.reason_codes, [], "changes below 2% are omitted")
	var exact_noise = _classify_core(0.02, 0.0, 0.0)
	assert_equal(exact_noise.reason_codes, ["battle_power_up"], "exact 2% is outside noise")

	var result_dictionary: Dictionary = first.to_dictionary()
	for forbidden_field in ["auto_equip", "auto_salvage", "safe_to_salvage", "boss_score"]:
		assert_false(result_dictionary.has(forbidden_field), "RecommendationResult excludes %s" % forbidden_field)


func _test_policy_is_data_driven() -> void:
	var changed_policy: Dictionary = _configs["equipment_evaluation"].duplicate(true)
	changed_policy["thresholds"]["strong_percent"] = 0.20
	changed_policy["thresholds"]["conditional_build_percent"] = 0.25
	var changed_classifier = EquipmentRecommendationClassifierScript.new(changed_policy)
	assert_true(changed_classifier.is_valid(), "changed valid policy initializes")
	var result = changed_classifier.classify(
		_evaluation(
			{
				"output_delta_percent": 0.10,
				"build_traits": _traits(
					{"skill_damage": _trait(0.10, true)}
				),
			}
		)
	)
	_assert_classification(result, "sidegrade", "classifier consumes changed formal Strong threshold")

	var invalid_policy: Dictionary = _configs["equipment_evaluation"].duplicate(true)
	invalid_policy["thresholds"].erase("noise_percent")
	var invalid_classifier = EquipmentRecommendationClassifierScript.new(invalid_policy)
	assert_false(invalid_classifier.is_valid(), "missing formal threshold invalidates classifier")
	var invalid_result = invalid_classifier.classify(_evaluation())
	assert_false(invalid_result.recommendation_valid, "invalid policy cannot classify")
	assert_equal(invalid_result.reason_codes, ["evaluation_unavailable"], "invalid policy uses explicit unavailable sentinel")


func _test_tolerance_aware_numeric_boundaries() -> void:
	var representation_noise := 0.0000000005
	var conditional_near_boundary = _classify_trait(
		"full_hp_damage", 0.15 - representation_noise, true
	)
	_assert_classification(
		conditional_near_boundary,
		"build_candidate",
		"representation noise below 15% still meets the exact boundary",
	)
	assert_true(
		conditional_near_boundary.reason_codes.has("full_hp_build"),
		"tolerance-aware conditional boundary keeps full_hp_build",
	)
	var conditional_below = _classify_trait("full_hp_damage", 0.14999, true)
	_assert_classification(
		conditional_below,
		"sidegrade",
		"0.14999 remains materially below Conditional Build",
	)

	var strong_near_boundary = _classify_core(
		0.0, 0.10 - representation_noise, 0.0
	)
	_assert_classification(
		strong_near_boundary,
		"strong_recommendation",
		"representation noise below exact +10% still meets Strong",
	)
	var direct_near_boundary = _classify_trait(
		"skill_damage", 0.10 - representation_noise, true
	)
	_assert_classification(
		direct_near_boundary,
		"build_candidate",
		"representation noise below exact +10% still meets direct Build",
	)
	var meaningful_near_boundary = _classify_core(
		0.05 - representation_noise,
		0.05 - representation_noise,
		0.0,
	)
	_assert_classification(
		meaningful_near_boundary,
		"strong_recommendation",
		"representation noise below two exact +5% improvements still meets Strong",
	)

	var decline_near_boundary = _classify_core(
		0.10 - representation_noise,
		0.0,
		-0.05 + representation_noise,
	)
	_assert_classification(
		decline_near_boundary,
		"build_candidate",
		"representation noise above exact -5% still blocks Strong",
	)
	var downgrade_near_boundary = _classify_core(
		-0.08 + representation_noise,
		-0.08 + representation_noise,
		0.0,
	)
	_assert_classification(
		downgrade_near_boundary,
		"clear_downgrade",
		"representation noise above exact -8% still counts as major decline",
	)
	var compensation_near_boundary = _classify_core(
		-0.08,
		-0.08,
		0.05 - representation_noise,
	)
	_assert_classification(
		compensation_near_boundary,
		"sidegrade",
		"representation noise below exact +5% compensation blocks clear downgrade",
	)

	var noise_near_boundary = _classify_core(
		0.02 - representation_noise, 0.0, 0.0
	)
	assert_equal(
		noise_near_boundary.reason_codes,
		["battle_power_up"],
		"representation noise below exact 2% still emits a reason",
	)
	var noise_below = _classify_core(0.01999, 0.0, 0.0)
	assert_equal(noise_below.reason_codes, [], "0.01999 remains below Noise")

	var crit_heal_near_boundary = _classifier.classify(
		_evaluation(
			{
				"build_traits": _traits(
					{
						"crit_heal": _crit_heal_trait(
							0.0025 - representation_noise, true
						)
					}
				),
			}
		)
	)
	_assert_classification(
		crit_heal_near_boundary,
		"build_candidate",
		"representation noise below exact Crit Heal threshold still meets Build",
	)
	assert_true(
		crit_heal_near_boundary.reason_codes.has("crit_heal_build"),
		"tolerance-aware Crit Heal boundary keeps its reason",
	)


func _test_real_full_hp_exact_boundary() -> void:
	var current = EquipmentInstanceScript.new(
		"current-full-hp-control",
		"weapon",
		11,
		EquipmentRarityScript.COMMON,
		{"atk": 20.0},
		[],
	)
	var candidate = EquipmentInstanceScript.new(
		"candidate-full-hp-exact",
		"weapon",
		11,
		EquipmentRarityScript.RARE,
		{"atk": 20.0},
		[
			{
				"affix_id": "full_hp_damage",
				"tier_id": "t2",
				"value_kind": "ratio",
				"value": 0.15,
			}
		],
	)
	var evaluation = _real_replacement_evaluation(current, candidate)
	assert_true(evaluation.evaluation_valid, evaluation.diagnostic)
	assert_approx(float(evaluation.battle_power_delta_percent), 0.0, "full HP affix leaves real BattlePower unchanged")
	assert_approx(float(evaluation.output_delta_percent), 0.0, "full HP affix leaves real GeneralOutputIndex unchanged")
	assert_approx(float(evaluation.ehp_delta_percent), 0.0, "full HP affix leaves real EHP unchanged")
	var relative_delta := float(
		evaluation.build_traits["full_hp_damage"]["relative_delta_percent"]
	)
	assert_approx(relative_delta, 0.15, "M9-01 derives mathematical +15% full HP delta", 0.000000000001)
	assert_true(relative_delta < 0.15, "real preview/current division exposes the IEEE-754 underflow case")
	var recommendation = _classifier.classify(evaluation)
	_assert_classification(
		recommendation,
		"build_candidate",
		"real exact +15% full HP affix is Build Candidate",
	)
	assert_true(
		recommendation.reason_codes.has("full_hp_build"),
		"real exact +15% full HP affix keeps full_hp_build",
	)


func _test_real_evaluation_build_overrides_battle_power_decline() -> void:
	var equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var aggregator = EquipmentStatAggregatorScript.new(
		equipment_repository, affix_repository, enhancement_state
	)
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var skill_repository = SkillRepositoryScript.new(_configs["skills"])
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var loadout = EquipmentLoadoutScript.new()
	var current = EquipmentInstanceScript.new(
		"current-high-atk",
		"weapon",
		1,
		EquipmentRarityScript.COMMON,
		{"atk": 120.0},
		[],
	)
	var loadout_snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		loadout_snapshot[slot] = current if slot == EquipmentSlotScript.WEAPON else null
	assert_true(loadout.restore_snapshot(loadout_snapshot), loadout.get_last_error())
	var candidate = EquipmentInstanceScript.new(
		"candidate-build-low-bp",
		"weapon",
		11,
		EquipmentRarityScript.RARE,
		{"atk": 1.0},
		[
			{
				"affix_id": "basic_attack_damage",
				"tier_id": "t2",
				"value_kind": "ratio",
				"value": 0.13,
			}
		],
	)
	var inventory = EquipmentInventoryScript.new()
	assert_true(inventory.add_item(candidate), inventory.get_last_error())
	var comparison = EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": equipment_repository,
			"affix_repository": affix_repository,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": combat_math,
		}
	)
	var evaluation_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": character,
			"equipment_comparison_service": comparison,
			"combat_math": combat_math,
			"skill_repository": skill_repository,
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	)
	var evaluation = evaluation_service.evaluate(candidate)
	assert_true(evaluation.evaluation_valid, evaluation.diagnostic)
	assert_true(float(evaluation.battle_power_delta_percent) < 0.0, "real candidate BattlePower decreases")
	assert_true(float(evaluation.build_traits["basic_attack_damage"]["relative_delta_percent"]) >= 0.10, "real relevant Build trait reaches threshold")

	var combat_state = CombatStateScript.new()
	combat_state.simulation_time = 7.5
	combat_state.player = {"current_hp": 42.0}
	combat_state.enemy = {"current_hp": 18.0}
	combat_state.events = ["existing-event"]
	combat_state.battle_status = "running"
	var session_rng = ScriptedSeedRNGScript.new([101])
	var combat_rng = ScriptedRNGScript.new([0.25], 101)
	var loot_rng = ScriptedRNGScript.new([0.75], 202)
	var character_before: Dictionary = character.to_dictionary()
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var combat_before := _combat_snapshot(combat_state)
	var evaluation_before: Dictionary = evaluation.to_dictionary()
	var session_rng_before: int = session_rng.call_count
	var combat_rng_before: int = combat_rng.call_count
	var loot_rng_before: int = loot_rng.call_count

	var recommendation = _classifier.classify(evaluation)
	_assert_classification(recommendation, "build_candidate", "real lower-BP relevant Build is candidate")
	assert_true(recommendation.reason_codes.has("basic_attack_build"), "real lower-BP Build keeps its trait reason")
	assert_false(recommendation.classification == "clear_downgrade", "Build check precedes clear downgrade")
	assert_equal(evaluation.to_dictionary(), evaluation_before, "real EvaluationResult remains unchanged")
	assert_equal(character.to_dictionary(), character_before, "classifier does not mutate CharacterState")
	assert_equal(inventory.get_items(), inventory_before, "classifier does not mutate Inventory")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "classifier does not mutate Loadout")
	assert_equal(_combat_snapshot(combat_state), combat_before, "classifier does not mutate CombatState")
	assert_equal(session_rng.call_count, session_rng_before, "classifier consumes no Session RNG")
	assert_equal(combat_rng.call_count, combat_rng_before, "classifier consumes no Combat RNG")
	assert_equal(loot_rng.call_count, loot_rng_before, "classifier consumes no Loot RNG")


func _real_replacement_evaluation(current, candidate):
	var equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var aggregator = EquipmentStatAggregatorScript.new(
		equipment_repository, affix_repository, enhancement_state
	)
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var skill_repository = SkillRepositoryScript.new(_configs["skills"])
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var loadout = EquipmentLoadoutScript.new()
	var loadout_snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		loadout_snapshot[slot] = current if slot == EquipmentSlotScript.WEAPON else null
	assert_true(loadout.restore_snapshot(loadout_snapshot), loadout.get_last_error())
	var comparison = EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": equipment_repository,
			"affix_repository": affix_repository,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": combat_math,
		}
	)
	var evaluation_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": character,
			"equipment_comparison_service": comparison,
			"combat_math": combat_math,
			"skill_repository": skill_repository,
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	)
	return evaluation_service.evaluate(candidate)


func _classify_core(battle_power: float, output: float, ehp: float):
	return _classifier.classify(
		_evaluation(
			{
				"battle_power_delta_percent": battle_power,
				"output_delta_percent": output,
				"ehp_delta_percent": ehp,
			}
		)
	)


func _classify_trait(
	trait_id: String,
	delta: float,
	preview_relevant: bool,
	current_relevant: bool = false
):
	return _classifier.classify(
		_evaluation(
			{
				"build_traits": _traits(
					{
						trait_id: _trait(
							delta, preview_relevant, current_relevant
						)
					}
				),
			}
		)
	)


func _evaluation(overrides: Dictionary = {}):
	var data := {
		"evaluation_valid": true,
		"error": "",
		"diagnostic": "",
		"unavailable_metrics": [],
		"slot": EquipmentSlotScript.WEAPON,
		"slot_id": "weapon",
		"current_slot_empty": false,
		"current_equipment_instance_id": "current",
		"candidate_equipment_instance_id": "candidate",
		"profession_id": "warrior",
		"primary_skill_id": "warrior_primary",
		"battle_power_delta_percent": 0.0,
		"output_delta_percent": 0.0,
		"ehp_delta_percent": 0.0,
		"build_traits": _traits(),
	}
	for key in overrides:
		data[key] = overrides[key]
	return EquipmentEvaluationResultScript.new(data)


func _traits(overrides: Dictionary = {}) -> Dictionary:
	var traits := {
		"basic_attack_damage": _trait(0.0, true),
		"skill_damage": _trait(0.0, true),
		"burn_damage": _trait(0.0, false),
		"boss_damage": _trait(0.0, true),
		"full_hp_damage": _trait(0.0, true),
		"low_hp_damage": _trait(0.0, true),
		"crit_heal": _crit_heal_trait(0.0, true),
	}
	for trait_id in overrides:
		traits[trait_id] = (overrides[trait_id] as Dictionary).duplicate(true)
	return traits


static func _trait(
	delta: float, preview_relevant: bool, current_relevant: bool = true
) -> Dictionary:
	return {
		"current_value": 1.0,
		"preview_value": 1.0 + delta,
		"absolute_delta": delta,
		"relative_delta_percent": delta,
		"current_relevant": current_relevant,
		"preview_relevant": preview_relevant,
		"relevant": current_relevant or preview_relevant,
	}


static func _crit_heal_trait(
	absolute_delta: float,
	preview_relevant: bool,
	current_relevant: bool = true
) -> Dictionary:
	return {
		"current_value": 0.0,
		"preview_value": absolute_delta,
		"absolute_delta": absolute_delta,
		"relative_delta_percent": null,
		"current_relevant": current_relevant,
		"preview_relevant": preview_relevant,
		"relevant": current_relevant or preview_relevant,
	}


static func _combat_snapshot(combat_state) -> Dictionary:
	return {
		"simulation_time": combat_state.simulation_time,
		"player": combat_state.player.duplicate(true),
		"enemy": combat_state.enemy.duplicate(true),
		"events": combat_state.events.duplicate(true),
		"battle_status": combat_state.battle_status,
	}


func _assert_classification(result, expected: String, message: String) -> void:
	assert_true(result.recommendation_valid, "%s: recommendation is valid" % message)
	assert_equal(result.classification, expected, message)


static func _unique_count(values: Array[String]) -> int:
	var unique: Dictionary = {}
	for value in values:
		unique[value] = true
	return unique.size()
