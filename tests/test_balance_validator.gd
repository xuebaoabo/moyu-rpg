extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")

var _valid_configs: Dictionary = {}


func run() -> void:
	_valid_configs = _load_valid_configs()
	if _valid_configs.is_empty():
		return
	assert_true(
		BalanceValidatorScript.validate_all(_valid_configs).is_empty(),
		"checked-in balance bundle is valid"
	)
	_test_versions()
	_test_resource_contract()
	_test_realm_and_breakthrough_contract()
	_test_feature_unlock_contract()
	_test_stage_material_reward_contract()
	_test_content_counts_are_not_schema_constraints()
	_test_stage_references_and_ranges()
	_test_reward_policy()
	_test_equipment_progression_contract()
	_test_loot_quality_and_enemy_type_correspondence()
	_test_affix_tiers_and_ranges()
	_test_profession_modifiers_and_milestones()
	_test_caps_and_probabilities()
	_test_combat_runtime_and_skill_validation()
	_test_session_runtime_validation()
	_test_offline_validation()
	_test_equipment_evaluation_validation()
	_test_m11_config_contract()


func _test_m11_config_contract() -> void:
	var duplicate_technique := _copy_configs()
	var techniques: Array = (duplicate_technique["cultivation_domain"] as Dictionary)[
		"techniques"
	]
	(techniques[1] as Dictionary)["id"] = "body_tempering_art"
	_assert_invalid(
		duplicate_technique,
		"cultivation_domain.techniques[1].id: duplicate id 'body_tempering_art'",
		"M11 technique IDs must be unique",
	)

	var unknown_crop_root := _copy_configs()
	var crops: Array = (unknown_crop_root["alchemy"] as Dictionary)["crops"]
	(crops[0] as Dictionary)["root_affinity_id"] = "missing_root"
	_assert_invalid(
		unknown_crop_root,
		"alchemy.crops[0].root_affinity_id: unknown root 'missing_root'",
		"M11 crop roots must resolve",
	)

	var unknown_recipe_resource := _copy_configs()
	var recipes: Array = (unknown_recipe_resource["alchemy"] as Dictionary)[
		"recipes"
	]
	var ingredients: Array = (recipes[0] as Dictionary)["ingredients"]
	(ingredients[0] as Dictionary)["resource_id"] = "missing_material"
	_assert_invalid(
		unknown_recipe_resource,
		"alchemy.recipes[0].ingredients[0].resource_id: unknown resource 'missing_material'",
		"M11 recipe ingredients must resolve",
	)

	var invalid_feature_gate := _copy_configs()
	var plots: Array = (invalid_feature_gate["alchemy"] as Dictionary)[
		"garden_plots"
	]
	(plots[1] as Dictionary)["unlock_feature_id"] = "missing_feature"
	_assert_invalid(
		invalid_feature_gate,
		"alchemy.garden_plots[1].unlock_feature_id: unknown feature gate",
		"M11 garden plots must reference a configured feature gate",
	)


func _load_valid_configs() -> Dictionary:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return {}
	var configs: Dictionary = {}
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		configs[config_id] = repository.get_config(config_id)
	return configs


func _test_versions() -> void:
	var future_version := _copy_configs()
	for config_id in future_version:
		(future_version[config_id] as Dictionary)["balance_version"] = "future-balance"
	assert_true(
		BalanceValidatorScript.validate_all(future_version).is_empty(),
		"balance version is data-driven when every file agrees"
	)

	var mismatched_version := _copy_configs()
	(mismatched_version["loot"] as Dictionary)["balance_version"] = "mismatch"
	_assert_invalid(
		mismatched_version,
		"loot.balance_version: expected shared version",
		"balance files must share one balance version"
	)

	var unsupported_schema := _copy_configs()
	(unsupported_schema["core_stats"] as Dictionary)["schema_version"] = 2
	_assert_invalid(
		unsupported_schema,
		"core_stats.schema_version: unsupported version 2",
		"unsupported schema versions fail"
	)


func _test_resource_contract() -> void:
	var duplicate_id := _copy_configs()
	_resource(duplicate_id, 1)["id"] = "equipment_essence"
	_assert_invalid(
		duplicate_id,
		"resources.resources[1].id: duplicate id 'equipment_essence'",
		"resource IDs must be unique",
	)

	var empty_display_name := _copy_configs()
	_resource(empty_display_name, 0)["display_name_zh"] = ""
	_assert_invalid(
		empty_display_name,
		"resources.resources[0].display_name_zh: must not be empty",
		"resource display names are required",
	)

	var unsupported_kind := _copy_configs()
	_resource(unsupported_kind, 0)["kind"] = "currency"
	_assert_invalid(
		unsupported_kind,
		"resources.resources[0].kind: unsupported resource kind 'currency'",
		"Wallet materials use supported data-driven kinds",
	)


func _test_realm_and_breakthrough_contract() -> void:
	var duplicate_realm := _copy_configs()
	_major_realm(duplicate_realm, 1)["id"] = "mortal_body"
	_assert_invalid(
		duplicate_realm,
		"progression.major_realms[1].id: duplicate id 'mortal_body'",
		"major realm IDs must be unique",
	)

	var empty_realm_display := _copy_configs()
	_major_realm(empty_realm_display, 0)["display_name_zh"] = ""
	_assert_invalid(
		empty_realm_display,
		"progression.major_realms[0].display_name_zh: must not be empty",
		"major realm display names are required",
	)

	var invalid_default_layer := _copy_configs()
	var invalid_default_progression: Dictionary = invalid_default_layer["progression"]
	(invalid_default_progression["state_defaults"] as Dictionary)["minor_layer"] = 10
	_assert_invalid(
		invalid_default_layer,
		"progression.state_defaults.minor_layer: expected a value from 1 to 9",
		"default minor layer must be inside the configured realm",
	)

	var invalid_minor_source := _copy_configs()
	var invalid_minor_cultivation: Dictionary = (
		(invalid_minor_source["progression"] as Dictionary)["cultivation"]
	)
	(invalid_minor_cultivation["minor_breakthrough"] as Dictionary)[
		"maximum_source_layer"
	] = 9
	_assert_invalid(
		invalid_minor_source,
		"maximum_source_layer: source layer must be less than minor_layer_count 9",
		"minor breakthrough cannot point beyond the configured minor layers",
	)

	var unknown_resource := _copy_configs()
	(_required_material(unknown_resource, "mortal_body", 0))["resource_id"] = "missing_core"
	_assert_invalid(
		unknown_resource,
		"resource_id: unknown resource 'missing_core'",
		"major breakthrough materials must reference resources",
	)

	var non_positive_amount := _copy_configs()
	(_required_material(non_positive_amount, "mortal_body", 0))["amount"] = 0
	_assert_invalid(
		non_positive_amount,
		"amount: expected a value of at least 1",
		"major breakthrough material amounts must be positive integers",
	)

	var unknown_source := _copy_configs()
	_major_breakthroughs(unknown_source)["missing_realm"] = {
		"target_major_realm_id": "body_refinement",
		"cultivation_required": 1,
		"required_materials": [],
	}
	_assert_invalid(
		unknown_source,
		"major_breakthrough.missing_realm: unknown source major realm",
		"major breakthrough sources must be configured realms",
	)

	var unknown_target := _copy_configs()
	_major_requirement(unknown_target, "mortal_body")["target_major_realm_id"] = "missing_realm"
	_assert_invalid(
		unknown_target,
		"target_major_realm_id: unknown major realm 'missing_realm'",
		"major breakthrough targets must exist",
	)

	var skipped_target := _copy_configs()
	_major_requirement(skipped_target, "mortal_body")["target_major_realm_id"] = "qi_gathering"
	_assert_invalid(
		skipped_target,
		"target_major_realm_id: expected adjacent next major realm 'body_refinement'",
		"major breakthrough targets cannot skip realms",
	)

	var final_realm_requirement := _copy_configs()
	_major_breakthroughs(final_realm_requirement)["foundation_establishment"] = {
		"target_major_realm_id": "mortal_body",
		"cultivation_required": 1,
		"required_materials": [],
	}
	_assert_invalid(
		final_realm_requirement,
		"major_breakthrough.foundation_establishment: final major realm must not define a breakthrough",
		"the final configured realm cannot define a next breakthrough",
	)

	var duplicate_required_resource := _copy_configs()
	var required_materials: Array = _major_requirement(
		duplicate_required_resource, "mortal_body"
	)["required_materials"]
	required_materials.append(required_materials[0].duplicate(true))
	_assert_invalid(
		duplicate_required_resource,
		"resource_id: duplicate resource 'body_refinement_core'",
		"one requirement cannot repeat a resource",
	)

	var non_positive_cultivation := _copy_configs()
	_major_requirement(non_positive_cultivation, "mortal_body")["cultivation_required"] = 0
	_assert_invalid(
		non_positive_cultivation,
		"cultivation_required: expected a value of at least 1",
		"major breakthrough cultivation must be a positive integer",
	)


func _test_feature_unlock_contract() -> void:
	var missing_unlocks := _copy_configs()
	(missing_unlocks["progression"] as Dictionary).erase("feature_unlocks")
	_assert_invalid(
		missing_unlocks,
		"progression.feature_unlocks: expected an array",
		"feature unlock definitions are required",
	)

	var duplicate_id := _copy_configs()
	_feature_unlock(duplicate_id, 1)["id"] = "slot_enhancement"
	_assert_invalid(
		duplicate_id,
		"progression.feature_unlocks[1].id: duplicate id 'slot_enhancement'",
		"feature unlock IDs must be unique",
	)

	var below_bounds := _copy_configs()
	_feature_unlock(below_bounds, 0)["minimum_global_layer"] = 0
	_assert_invalid(
		below_bounds,
		"progression.feature_unlocks[0].minimum_global_layer: expected a value of at least 1",
		"feature unlocks cannot precede the configured realm range",
	)

	var above_bounds := _copy_configs()
	_feature_unlock(above_bounds, 0)["minimum_global_layer"] = 37
	_assert_invalid(
		above_bounds,
		"progression.feature_unlocks[0].minimum_global_layer: expected a value of at most 36",
		"feature unlocks must reference a configured global layer",
	)

	var future_feature := _copy_configs()
	var future_unlocks: Array = (future_feature["progression"] as Dictionary)[
		"feature_unlocks"
	]
	future_unlocks.append(
		{"id": "future_progression_feature", "minimum_global_layer": 19}
	)
	assert_true(
		BalanceValidatorScript.validate_all(future_feature).is_empty(),
		"feature unlock schema accepts future data-driven feature IDs",
	)


func _test_stage_material_reward_contract() -> void:
	var non_boss_reward := _copy_configs()
	_stage(non_boss_reward, 1)["first_progression_clear_material_rewards"] = [
		{"resource_id": "body_refinement_core", "amount": 1}
	]
	_assert_invalid(
		non_boss_reward,
		"first_progression_clear_material_rewards: only Boss stages may define progression material rewards",
		"only Boss stages can define first progression materials",
	)

	var unknown_resource := _copy_configs()
	_stage_material(unknown_resource, 10, 0)["resource_id"] = "missing_core"
	_assert_invalid(
		unknown_resource,
		"resource_id: unknown resource 'missing_core'",
		"Stage material rewards must reference resources",
	)

	var non_positive_amount := _copy_configs()
	_stage_material(non_positive_amount, 10, 0)["amount"] = 0
	_assert_invalid(
		non_positive_amount,
		"amount: expected a value of at least 1",
		"Stage material amounts must be positive integers",
	)

	var duplicate_resource := _copy_configs()
	var stage_rewards: Array = _stage(
		duplicate_resource, 10
	)["first_progression_clear_material_rewards"]
	stage_rewards.append(stage_rewards[0].duplicate(true))
	_assert_invalid(
		duplicate_resource,
		"resource_id: duplicate resource 'body_refinement_core'",
		"one Stage cannot repeat a progression material",
	)

	var missing_valid_source := _copy_configs()
	_stage(missing_valid_source, 10).erase("first_progression_clear_material_rewards")
	_assert_invalid(
		missing_valid_source,
		"resource 'body_refinement_core' has no valid Boss first progression clear source",
		"every required major material needs a valid Boss first-clear source",
	)

func _test_content_counts_are_not_schema_constraints() -> void:
	var configs := _copy_configs()
	var resources: Array = (configs["resources"] as Dictionary)["resources"]
	resources.append(
		{
			"id": "review_probe_material",
			"display_name_zh": "审查探针材料",
			"kind": "progression_material",
		}
	)
	var stages: Array = (configs["stages"] as Dictionary)["stages"]
	stages.append(
		{
			"number": 51,
			"region_id": "abyss_entrance",
			"enemy_type_id": "normal",
			"hp": 1,
			"atk": 1,
			"def": 1,
			"exp_reward": 0,
			"gold_reward": 0,
			"cultivation_reward": 0,
			"profession_exp_reward": 0,
			"item_level_min": 49,
			"item_level_max": 53,
		}
	)
	var slots: Array = (configs["equipment_slots"] as Dictionary)["slots"]
	slots.append(
		{
			"id": "review_probe_slot",
			"display_name_zh": "审查探针槽",
			"base_stats": {"hp": 0, "atk": 0, "def": 0},
		}
	)
	var professions: Array = (configs["professions"] as Dictionary)["professions"]
	professions.append(
		{
			"id": "review_probe_profession",
			"display_name_zh": "审查探针职业",
			"base_modifiers": [],
			"parameters": {},
			"milestones": [],
		}
	)
	var affixes: Array = (configs["affixes"] as Dictionary)["affixes"]
	affixes.append(
		{
			"id": "review_probe_affix",
			"display_name_zh": "审查探针词缀",
			"value_kind": "flat",
			"ranges": {
				"t1": {"minimum": 0, "maximum": 0},
				"t2": {"minimum": 0, "maximum": 0},
				"t3": {"minimum": 0, "maximum": 0},
				"t4": {"minimum": 0, "maximum": 0},
				"t5": {"minimum": 0, "maximum": 0},
			},
		}
	)
	assert_true(
		BalanceValidatorScript.validate_all(configs).is_empty(),
		"schema validator accepts valid content beyond v0.1.1 baseline counts"
	)


func _test_stage_references_and_ranges() -> void:
	var unknown_region := _copy_configs()
	_first_stage(unknown_region)["region_id"] = "missing_region"
	_assert_invalid(unknown_region, "region_id: unknown region", "stage region must exist")

	var unknown_enemy_type := _copy_configs()
	_first_stage(unknown_enemy_type)["enemy_type_id"] = "missing_enemy_type"
	_assert_invalid(
		unknown_enemy_type,
		"enemy_type_id: unknown enemy type",
		"stage enemy type must be declared"
	)

	for hp_value in [0, -1]:
		var invalid_hp := _copy_configs()
		_first_stage(invalid_hp)["hp"] = hp_value
		_assert_invalid(
			invalid_hp,
			".hp: must be greater than zero",
			"stage HP %d cannot form a living enemy" % hp_value
		)

	var missing_profession_exp := _copy_configs()
	_first_stage(missing_profession_exp).erase("profession_exp_reward")
	_assert_invalid(
		missing_profession_exp,
		".profession_exp_reward: expected a number",
		"stage profession EXP reward is required"
	)

	for field_id in [
		"atk", "def", "exp_reward", "gold_reward", "cultivation_reward", "profession_exp_reward"
	]:
		var negative_value := _copy_configs()
		_first_stage(negative_value)[field_id] = -1
		_assert_invalid(
			negative_value,
			".%s: must not be negative" % field_id,
			"stage %s cannot be negative" % field_id
		)

	for zero_allowed_field in ["atk", "def"]:
		var zero_value := _copy_configs()
		_first_stage(zero_value)[zero_allowed_field] = 0
		assert_true(
			BalanceValidatorScript.validate_all(zero_value).is_empty(),
			"stage %s remains legal at zero" % zero_allowed_field
		)

	for invalid_minimum in [-1, 1.5, "invalid"]:
		var invalid_profession_minimum := _copy_configs()
		var rewards: Dictionary = (
			(invalid_profession_minimum["stages"] as Dictionary)["baseline_generation"]
			as Dictionary
		)["rewards"]
		(rewards["profession_exp"] as Dictionary)["minimum"] = invalid_minimum
		_assert_invalid(
			invalid_profession_minimum,
			"stages.baseline_generation.rewards.profession_exp.minimum:",
			"profession EXP minimum must be a non-negative integer"
		)

	var reversed_item_level := _copy_configs()
	_first_stage(reversed_item_level)["item_level_min"] = 4
	_first_stage(reversed_item_level)["item_level_max"] = 3
	_assert_invalid(
		reversed_item_level,
		"item_level_min must not exceed item_level_max",
		"stage ItemLevel minimum cannot exceed maximum"
	)


func _test_reward_policy() -> void:
	var missing_rule := _copy_configs()
	(missing_rule["reward_policy"] as Dictionary).erase("boss_first_progression_clear")
	_assert_invalid(
		missing_rule,
		"reward_policy.boss_first_progression_clear: expected an object",
		"reward policy requires the Boss first progression clear rule"
	)

	var non_numeric_multiplier := _copy_configs()
	(
		(non_numeric_multiplier["reward_policy"] as Dictionary)[
			"boss_first_progression_clear"
		] as Dictionary
	)["character_exp_multiplier"] = "double"
	_assert_invalid(
		non_numeric_multiplier,
		"character_exp_multiplier: expected a number",
		"Boss first progression clear multiplier must be numeric"
	)

	var too_small_multiplier := _copy_configs()
	(
		(too_small_multiplier["reward_policy"] as Dictionary)[
			"boss_first_progression_clear"
		] as Dictionary
	)["character_exp_multiplier"] = 0.99
	_assert_invalid(
		too_small_multiplier,
		"character_exp_multiplier: must be at least 1",
		"Boss first progression clear multiplier cannot reduce Character EXP"
	)


func _test_equipment_progression_contract() -> void:
	var missing_salvage_yield := _copy_configs()
	_quality(missing_salvage_yield, 0).erase("salvage_essence")
	_assert_invalid(
		missing_salvage_yield,
		"equipment.qualities[0].salvage_essence: expected an integer",
		"every rarity requires a salvage yield",
	)

	var fractional_salvage_yield := _copy_configs()
	_quality(fractional_salvage_yield, 1)["salvage_essence"] = 1.5
	_assert_invalid(
		fractional_salvage_yield,
		"equipment.qualities[1].salvage_essence: expected an integer",
		"salvage yields must be integral",
	)

	var negative_salvage_yield := _copy_configs()
	_quality(negative_salvage_yield, 2)["salvage_essence"] = -1
	_assert_invalid(
		negative_salvage_yield,
		"equipment.qualities[2].salvage_essence: expected a value of at least 0",
		"salvage yields cannot be negative",
	)

	var missing_display_color := _copy_configs()
	_quality(missing_display_color, 0).erase("display_color")
	_assert_invalid(
		missing_display_color,
		"equipment.qualities[0].display_color: expected a string",
		"every rarity requires a display color",
	)

	var empty_display_color := _copy_configs()
	_quality(empty_display_color, 0)["display_color"] = ""
	_assert_invalid(
		empty_display_color,
		"equipment.qualities[0].display_color: must not be empty",
		"rarity display color cannot be empty",
	)

	for invalid_color in ["C8C8C8", "#FFF", "#C8C8C8FF", "#GGGGGG"]:
		var invalid_display_color := _copy_configs()
		_quality(invalid_display_color, 0)["display_color"] = invalid_color
		_assert_invalid(
			invalid_display_color,
			"equipment.qualities[0].display_color: expected a #RRGGBB hex string",
			"rarity display color '%s' is rejected" % invalid_color,
		)

	var lowercase_display_color := _copy_configs()
	_quality(lowercase_display_color, 0)["display_color"] = "#c8c8c8"
	assert_true(
		BalanceValidatorScript.validate_all(lowercase_display_color).is_empty(),
		"hex display color validation is case-insensitive",
	)

	var reversed_level_range := _copy_configs()
	_enhancement(reversed_level_range)["minimum_level"] = 51
	_assert_invalid(
		reversed_level_range,
		"equipment_slots.enhancement: minimum_level must not exceed maximum_level",
		"enhancement minimum cannot exceed maximum",
	)
	for level_key in ["minimum_level", "maximum_level"]:
		for invalid_level in [-1, 1.5]:
			var invalid_level_config := _copy_configs()
			_enhancement(invalid_level_config)[level_key] = invalid_level
			_assert_invalid(
				invalid_level_config,
				"equipment_slots.enhancement.%s:" % level_key,
				"enhancement %s rejects invalid level %s" % [level_key, invalid_level],
			)

	var zero_bonus_interval := _copy_configs()
	_enhancement(zero_bonus_interval)["bonus_interval"] = 0
	_assert_invalid(
		zero_bonus_interval,
		"equipment_slots.enhancement.bonus_interval: expected a value of at least 1",
		"enhancement bonus interval must permit deterministic division",
	)

	for parameter_id in ["main_stat_per_level", "bonus_per_interval"]:
		var negative_parameter := _copy_configs()
		_enhancement(negative_parameter)[parameter_id] = -0.01
		_assert_invalid(
			negative_parameter,
			"equipment_slots.enhancement.%s: must not be negative" % parameter_id,
			"enhancement %s cannot be negative" % parameter_id,
		)

	for cost_id in ["gold_cost", "essence_cost"]:
		var invalid_base := _copy_configs()
		(_enhancement(invalid_base)[cost_id] as Dictionary)["base"] = -1
		_assert_invalid(
			invalid_base,
			"equipment_slots.enhancement.%s.base: must not be negative" % cost_id,
			"%s base cannot be negative" % cost_id,
		)

		var missing_rounding := _copy_configs()
		(_enhancement(missing_rounding)[cost_id] as Dictionary).erase("rounding")
		_assert_invalid(
			missing_rounding,
			"equipment_slots.enhancement.%s.rounding: expected a string" % cost_id,
			"%s requires a rounding contract" % cost_id,
		)

		var unsupported_rounding := _copy_configs()
		(_enhancement(unsupported_rounding)[cost_id] as Dictionary)["rounding"] = "truncate"
		_assert_invalid(
			unsupported_rounding,
			"equipment_slots.enhancement.%s.rounding: unsupported rounding mode 'truncate'"
			% cost_id,
			"%s rejects unknown rounding modes" % cost_id,
		)

		var invalid_growth := _copy_configs()
		(_enhancement(invalid_growth)[cost_id] as Dictionary)["growth"] = 0
		_assert_invalid(
			invalid_growth,
			"equipment_slots.enhancement.%s.growth: must be greater than zero" % cost_id,
			"%s growth must be positive" % cost_id,
		)


func _test_loot_quality_and_enemy_type_correspondence() -> void:
	var out_of_range_weight := _copy_configs()
	var weights: Dictionary = (out_of_range_weight["loot"] as Dictionary)["quality_weights"]
	weights["common"] = 1.1
	_assert_invalid(
		out_of_range_weight,
		"loot.quality_weights.common: expected a value in [0, 1]",
		"quality weight must be a probability"
	)

	var invalid_weight_sum := _copy_configs()
	var invalid_weights: Dictionary = (invalid_weight_sum["loot"] as Dictionary)["quality_weights"]
	invalid_weights["common"] = 0.69
	_assert_invalid(
		invalid_weight_sum,
		"loot.quality_weights: weights must add up to 1.0",
		"quality weights must total one"
	)

	var unknown_quality := _copy_configs()
	var unknown_weights: Dictionary = (unknown_quality["loot"] as Dictionary)["quality_weights"]
	unknown_weights["mythic"] = unknown_weights["common"]
	unknown_weights.erase("common")
	_assert_invalid(
		unknown_quality,
		"loot.quality_weights: missing equipment quality 'common'",
		"loot weights must include every equipment quality"
	)
	_assert_invalid(
		unknown_quality,
		"loot.quality_weights.mythic: unknown equipment quality",
		"loot weights cannot introduce unknown qualities"
	)

	var missing_enemy_drop := _copy_configs()
	var drops: Dictionary = (missing_enemy_drop["loot"] as Dictionary)["drops"]
	drops.erase("elite")
	_assert_invalid(
		missing_enemy_drop,
		"loot.drops: missing stage enemy type 'elite'",
		"every stage enemy type must have loot rules"
	)

	var unknown_enemy_offset := _copy_configs()
	var offsets: Dictionary = (unknown_enemy_offset["loot"] as Dictionary)["item_level_offsets"]
	offsets["phantom"] = {"minimum": 0, "maximum": 0}
	_assert_invalid(
		unknown_enemy_offset,
		"loot.item_level_offsets.phantom: unknown stage enemy type",
		"loot cannot declare an enemy type absent from stages"
	)


func _test_affix_tiers_and_ranges() -> void:
	var overlap := _copy_configs()
	_tier(overlap, 1)["item_level_min"] = 10
	_assert_invalid(overlap, "affixes.tiers: ranges 't1' and 't2' overlap", "tiers cannot overlap")

	var gap := _copy_configs()
	_tier(gap, 1)["item_level_min"] = 12
	_assert_invalid(gap, "affixes.tiers: gap between ItemLevel 10 and 12", "tiers cannot have gaps")

	var uncovered_generated_level := _copy_configs()
	_tier(uncovered_generated_level, 4)["item_level_max"] = 50
	_assert_invalid(
		uncovered_generated_level,
		"generated ItemLevel 51 must be covered by exactly one tier; got 0",
		"every ItemLevel generated by stages must have exactly one tier"
	)

	var reversed_affix_range := _copy_configs()
	var affix: Dictionary = ((reversed_affix_range["affixes"] as Dictionary)["affixes"] as Array)[0]
	var t1_range: Dictionary = (affix["ranges"] as Dictionary)["t1"]
	t1_range["minimum"] = 0.06
	t1_range["maximum"] = 0.05
	_assert_invalid(
		reversed_affix_range,
		"minimum must not exceed maximum",
		"affix range minimum cannot exceed maximum"
	)


func _test_profession_modifiers_and_milestones() -> void:
	var unknown_stat := _copy_configs()
	_base_modifier(unknown_stat)["stat"] = "unknown_stat"
	_assert_invalid(unknown_stat, ".stat: unsupported stat 'unknown_stat'", "modifier stat must be supported")

	var unknown_operation := _copy_configs()
	_base_modifier(unknown_operation)["operation"] = "divide"
	_assert_invalid(
		unknown_operation,
		".operation: expected 'add' or 'multiply'",
		"modifier operation must be supported"
	)

	var invalid_level := _copy_configs()
	_milestone(invalid_level, 0)["level"] = 31
	_assert_invalid(invalid_level, ".level: expected a value from 1 to 30", "milestone level must be legal")

	var non_increasing := _copy_configs()
	_milestone(non_increasing, 1)["level"] = 10
	_assert_invalid(
		non_increasing,
		"milestone levels must be strictly increasing",
		"milestone levels must be strictly increasing"
	)

	var invalid_milestone_modifier := _copy_configs()
	var milestone_modifiers: Array = _milestone(invalid_milestone_modifier, 0)["modifiers"]
	(milestone_modifiers[0] as Dictionary)["operation"] = "replace"
	_assert_invalid(
		invalid_milestone_modifier,
		".operation: expected 'add' or 'multiply'",
		"milestone modifiers use the same operation schema"
	)


func _test_caps_and_probabilities() -> void:
	var invalid_damage_cap := _copy_configs()
	var combat: Dictionary = (invalid_damage_cap["core_stats"] as Dictionary)["combat"]
	(combat["caps"] as Dictionary)["damage_reduction"] = 1.0
	_assert_invalid(
		invalid_damage_cap,
		"damage_reduction: must be less than 1",
		"damage reduction cap must keep EffectiveHP finite"
	)

	var invalid_crit_cap := _copy_configs()
	var invalid_crit_combat: Dictionary = (invalid_crit_cap["core_stats"] as Dictionary)["combat"]
	(invalid_crit_combat["caps"] as Dictionary)["crit_rate"] = 1.1
	_assert_invalid(
		invalid_crit_cap,
		"crit_rate: expected a value in [0, 1]",
		"critical chance cap must be a valid ratio"
	)

	var invalid_drop_chance := _copy_configs()
	var drops: Dictionary = (invalid_drop_chance["loot"] as Dictionary)["drops"]
	(drops["normal"] as Dictionary)["equipment_drop_chance"] = -0.01
	_assert_invalid(
		invalid_drop_chance,
		"equipment_drop_chance: expected a value in [0, 1]",
		"equipment drop chance must be a probability"
	)

	var invalid_first_kill_chance := _copy_configs()
	var first_kill: Dictionary = (invalid_first_kill_chance["loot"] as Dictionary)["boss_first_kill"]
	first_kill["legendary_chance"] = 1.01
	_assert_invalid(
		invalid_first_kill_chance,
		"legendary_chance: expected a value in [0, 1]",
		"first-kill legendary chance must be a probability"
	)

	var invalid_conversion_rate := _copy_configs()
	var character_level: Dictionary = (invalid_conversion_rate["progression"] as Dictionary)["character_level"]
	character_level["overflow_exp_to_cultivation_rate"] = 1.01
	_assert_invalid(
		invalid_conversion_rate,
		"overflow_exp_to_cultivation_rate: expected a value in [0, 1]",
		"experience conversion rate must be a valid ratio"
	)


func _test_combat_runtime_and_skill_validation() -> void:
	for numeric_key in ["default_enemy_aps", "max_battle_duration_seconds", "time_epsilon"]:
		var invalid_runtime := _copy_configs()
		(invalid_runtime["combat_runtime"] as Dictionary)[numeric_key] = 0.0
		_assert_invalid(
			invalid_runtime,
			"combat_runtime.%s: must be greater than zero" % numeric_key,
			"combat runtime %s must be positive" % numeric_key
		)

	var invalid_event_limit := _copy_configs()
	(invalid_event_limit["combat_runtime"] as Dictionary)["max_processed_events"] = 0
	_assert_invalid(
		invalid_event_limit,
		"combat_runtime.max_processed_events: expected a value of at least 1",
		"combat internal event safety limit must be positive"
	)

	var duplicate_priority_id := _copy_configs()
	_priority(duplicate_priority_id, 3)["id"] = "status_tick"
	_assert_invalid(
		duplicate_priority_id,
		"duplicate id 'status_tick'",
		"combat priority IDs must be unique"
	)

	var duplicate_priority_order := _copy_configs()
	_priority(duplicate_priority_order, 1)["order"] = 10
	_assert_invalid(
		duplicate_priority_order,
		"duplicate priority order 10",
		"combat priority order values must be unique"
	)

	var unsupported_priority := _copy_configs()
	_priority(unsupported_priority, 0)["id"] = "animation_frame"
	_assert_invalid(
		unsupported_priority,
		"unsupported priority 'animation_frame'",
		"combat runtime rejects unsupported event priorities"
	)

	var unknown_profession := _copy_configs()
	_first_skill(unknown_profession)["profession_id"] = "unknown_profession"
	_assert_invalid(
		unknown_profession,
		"profession_id: unknown profession 'unknown_profession'",
		"skills must reference an existing profession"
	)

	var duplicate_profession_slot := _copy_configs()
	var duplicate_skills: Array = (
		(duplicate_profession_slot["skills"] as Dictionary)["skills"] as Array
	)
	var second_skill: Dictionary = duplicate_skills[1]
	second_skill["profession_id"] = "warrior"
	_assert_invalid(
		duplicate_profession_slot,
		"duplicate profession/slot 'warrior:primary'",
		"a profession cannot declare two M1 primary skills"
	)

	var unsupported_slot := _copy_configs()
	_first_skill(unsupported_slot)["slot_id"] = "tertiary"
	_assert_invalid(
		unsupported_slot,
		"slot_id: unsupported slot 'tertiary'",
		"skills reject unsupported active skill slots"
	)

	var invalid_behavior := _copy_configs()
	_first_skill(invalid_behavior)["behavior_type"] = "universal_effect"
	_assert_invalid(
		invalid_behavior,
		"behavior_type: unsupported behavior 'universal_effect'",
		"skills reject behavior types outside the formal Batch C registry"
	)

	var invalid_cast_priority := _copy_configs()
	_first_skill(invalid_cast_priority)["cast_priority"] = -1
	_assert_invalid(
		invalid_cast_priority,
		"cast_priority: expected a value of at least 0",
		"skill cast priority must be a non-negative integer"
	)

	var invalid_secondary_effect := _copy_configs()
	var secondary: Dictionary = (
		(invalid_secondary_effect["skills"] as Dictionary)["skills"] as Array
	)[3]
	secondary["effect_stat_id"] = "universal_stat"
	_assert_invalid(
		invalid_secondary_effect,
		"effect_stat_id: unsupported effect stat 'universal_stat'",
		"secondary skill effects are limited to the formal typed fields"
	)

	var invalid_cooldown := _copy_configs()
	_first_skill(invalid_cooldown)["cooldown_seconds"] = 0.0
	_assert_invalid(invalid_cooldown, "cooldown_seconds: must be greater than zero", "skill cooldown must be positive")

	var negative_coefficient := _copy_configs()
	_first_skill(negative_coefficient)["damage_coefficient"] = -0.01
	_assert_invalid(
		negative_coefficient,
		"damage_coefficient: must not be negative",
		"skill coefficient cannot be negative"
	)

	var invalid_hit_count := _copy_configs()
	_first_skill(invalid_hit_count)["hit_count"] = 0
	_assert_invalid(invalid_hit_count, "hit_count: expected a value of at least 1", "skill needs at least one hit")

	var invalid_crit_flag := _copy_configs()
	_first_skill(invalid_crit_flag)["can_crit"] = 1
	_assert_invalid(invalid_crit_flag, "can_crit: expected a boolean", "skill crit flag must be boolean")

	var unknown_status := _copy_configs()
	_first_skill(unknown_status)["status_on_hit_id"] = "unknown_status"
	_assert_invalid(
		unknown_status,
		"status_on_hit_id: unknown status 'unknown_status'",
		"skill status reference must exist"
	)

	var invalid_duration := _copy_configs()
	_first_status(invalid_duration)["duration_seconds"] = 0.0
	_assert_invalid(invalid_duration, "duration_seconds: must be greater than zero", "DOT duration must be positive")

	var invalid_interval := _copy_configs()
	_first_status(invalid_interval)["tick_interval_seconds"] = 0.0
	_assert_invalid(invalid_interval, "tick_interval_seconds: must be greater than zero", "DOT interval must be positive")

	var short_duration := _copy_configs()
	_first_status(short_duration)["duration_seconds"] = 0.5
	_assert_invalid(
		short_duration,
		"duration_seconds must be at least tick_interval_seconds",
		"DOT duration must cover a tick"
	)

	var invalid_status_crit_flag := _copy_configs()
	_first_status(invalid_status_crit_flag)["can_crit"] = 0
	_assert_invalid(
		invalid_status_crit_flag,
		"can_crit: expected a boolean",
		"DOT crit flag must be boolean"
	)

	var negative_status_coefficient := _copy_configs()
	_first_status(negative_status_coefficient)["damage_coefficient"] = -0.01
	_assert_invalid(
		negative_status_coefficient,
		"damage_coefficient: must not be negative",
		"DOT damage coefficient cannot be negative"
	)

	var invalid_status_stat := _copy_configs()
	_first_status(invalid_status_stat)["source_stat_id"] = "unknown_stat"
	_assert_invalid(
		invalid_status_stat,
		"source_stat_id: unsupported stat 'unknown_stat'",
		"DOT source stat must be supported"
	)

	var invalid_multiplier_stat := _copy_configs()
	(_first_status(invalid_multiplier_stat)["multiplier_stat_ids"] as Array)[0] = "unknown_stat"
	_assert_invalid(invalid_multiplier_stat, "unsupported stat 'unknown_stat'", "DOT multiplier stat must be supported")

	var invalid_stacking := _copy_configs()
	_first_status(invalid_stacking)["stacking_rule"] = "stack"
	_assert_invalid(invalid_stacking, "stacking_rule: M1 only supports 'refresh'", "M1 DOT only supports refresh")

	var invalid_refresh_flag := _copy_configs()
	_first_status(invalid_refresh_flag)["refresh_resets_next_tick"] = "false"
	_assert_invalid(
		invalid_refresh_flag,
		"refresh_resets_next_tick: expected a boolean",
		"refresh cadence flag must be boolean"
	)


func _test_session_runtime_validation() -> void:
	var required_fields := [
		"encounter_transition_seconds",
		"revive_delay_seconds",
		"boss_failures_before_fallback",
		"boss_bottleneck_hint_seconds",
		"max_session_transitions_per_advance",
	]
	for field_id in required_fields:
		var missing_field := _copy_configs()
		(missing_field["session_runtime"] as Dictionary).erase(field_id)
		_assert_invalid(
			missing_field,
			"session_runtime.%s:" % field_id,
			"session runtime requires %s" % field_id
		)

	for numeric_key in [
		"encounter_transition_seconds",
		"revive_delay_seconds",
		"boss_bottleneck_hint_seconds",
	]:
		for invalid_value in [0.0, -1.0]:
			var non_positive := _copy_configs()
			(non_positive["session_runtime"] as Dictionary)[numeric_key] = invalid_value
			_assert_invalid(
				non_positive,
				"session_runtime.%s: must be greater than zero" % numeric_key,
				"session runtime %s must be positive" % numeric_key
			)
		var wrong_type := _copy_configs()
		(wrong_type["session_runtime"] as Dictionary)[numeric_key] = "invalid"
		_assert_invalid(
			wrong_type,
			"session_runtime.%s: expected a number" % numeric_key,
			"session runtime %s must be numeric" % numeric_key
		)

	for integer_key in [
		"boss_failures_before_fallback",
		"max_session_transitions_per_advance",
	]:
		for invalid_value in [0, -1]:
			var non_positive := _copy_configs()
			(non_positive["session_runtime"] as Dictionary)[integer_key] = invalid_value
			_assert_invalid(
				non_positive,
				"session_runtime.%s: expected a value of at least 1" % integer_key,
				"session runtime %s must be positive" % integer_key
			)
		for invalid_value in [1.5, "invalid"]:
			var non_integer := _copy_configs()
			(non_integer["session_runtime"] as Dictionary)[integer_key] = invalid_value
			_assert_invalid(
				non_integer,
				"session_runtime.%s: expected an integer" % integer_key,
				"session runtime %s must be an integer" % integer_key
			)


func _test_offline_validation() -> void:
	for field_id in ["max_offline_seconds", "settlement_chunk_seconds"]:
		for invalid_value in [0, -1]:
			var non_positive := _copy_configs()
			(non_positive["offline"] as Dictionary)[field_id] = invalid_value
			_assert_invalid(
				non_positive,
				"offline.%s: expected a value of at least 1" % field_id,
				"Offline %s must be positive" % field_id,
			)
		for invalid_value in [1.5, "invalid"]:
			var non_integer := _copy_configs()
			(non_integer["offline"] as Dictionary)[field_id] = invalid_value
			_assert_invalid(
				non_integer,
				"offline.%s: expected an integer" % field_id,
				"Offline %s must be an integer" % field_id,
			)
	var chunk_above_maximum := _copy_configs()
	(chunk_above_maximum["offline"] as Dictionary)["settlement_chunk_seconds"] = 604801
	_assert_invalid(
		chunk_above_maximum,
		"offline.settlement_chunk_seconds: must not exceed max_offline_seconds",
		"Offline chunk duration cannot exceed the maximum interval",
	)


func _test_equipment_evaluation_validation() -> void:
	var invalid_epsilon := _copy_configs()
	(invalid_epsilon["equipment_evaluation"] as Dictionary)[
		"metric_epsilon"
	] = 0.0
	_assert_invalid(
		invalid_epsilon,
		"equipment_evaluation.metric_epsilon: must be greater than zero",
		"M9 metric epsilon must be positive",
	)

	for threshold_id in [
		"noise_percent",
		"meaningful_percent",
		"downgrade_major_percent",
		"strong_percent",
		"conditional_build_percent",
		"crit_heal_absolute",
	]:
		var missing_threshold := _copy_configs()
		var missing_values: Dictionary = (
			missing_threshold["equipment_evaluation"]["thresholds"]
		)
		missing_values.erase(threshold_id)
		_assert_invalid(
			missing_threshold,
			"equipment_evaluation.thresholds.%s: expected a number"
			% threshold_id,
			"M9 policy requires %s" % threshold_id,
		)
		var zero_threshold := _copy_configs()
		var zero_values: Dictionary = (
			zero_threshold["equipment_evaluation"]["thresholds"]
		)
		zero_values[threshold_id] = 0.0
		_assert_invalid(
			zero_threshold,
			"equipment_evaluation.thresholds.%s: must be greater than 0"
			% threshold_id,
			"M9 policy threshold %s must be positive" % threshold_id,
		)

	var invalid_ratio := _copy_configs()
	var invalid_values: Dictionary = (
		invalid_ratio["equipment_evaluation"]["thresholds"]
	)
	invalid_values["conditional_build_percent"] = 1.01
	_assert_invalid(
		invalid_ratio,
		"equipment_evaluation.thresholds.conditional_build_percent: expected a value in [0, 1]",
		"M9 percent thresholds use fractional ratios",
	)

	var invalid_order := _copy_configs()
	var ordered_values: Dictionary = (
		invalid_order["equipment_evaluation"]["thresholds"]
	)
	ordered_values["strong_percent"] = 0.07
	_assert_invalid(
		invalid_order,
		"equipment_evaluation.thresholds.strong_percent: must be at least downgrade_major_percent",
		"M9 thresholds preserve their formal ordering",
	)


func _copy_configs() -> Dictionary:
	return _valid_configs.duplicate(true)


func _first_stage(configs: Dictionary) -> Dictionary:
	return (((configs["stages"] as Dictionary)["stages"] as Array)[0] as Dictionary)


func _resource(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["resources"] as Dictionary)["resources"] as Array)[index] as Dictionary)


func _feature_unlock(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["progression"] as Dictionary)["feature_unlocks"] as Array)[index] as Dictionary)


func _major_realm(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["progression"] as Dictionary)["major_realms"] as Array)[index] as Dictionary)


func _major_breakthroughs(configs: Dictionary) -> Dictionary:
	var cultivation: Dictionary = (configs["progression"] as Dictionary)["cultivation"]
	return cultivation["major_breakthrough"]


func _major_requirement(configs: Dictionary, source_realm_id: String) -> Dictionary:
	return _major_breakthroughs(configs)[source_realm_id]


func _required_material(
	configs: Dictionary, source_realm_id: String, index: int
) -> Dictionary:
	var materials: Array = _major_requirement(configs, source_realm_id)["required_materials"]
	return materials[index]


func _stage(configs: Dictionary, stage_number: int) -> Dictionary:
	var stages: Array = (configs["stages"] as Dictionary)["stages"]
	return stages[stage_number - 1]


func _stage_material(configs: Dictionary, stage_number: int, index: int) -> Dictionary:
	var materials: Array = _stage(
		configs, stage_number
	)["first_progression_clear_material_rewards"]
	return materials[index]


func _tier(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["affixes"] as Dictionary)["tiers"] as Array)[index] as Dictionary)


func _quality(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["equipment"] as Dictionary)["qualities"] as Array)[index] as Dictionary)


func _enhancement(configs: Dictionary) -> Dictionary:
	return ((configs["equipment_slots"] as Dictionary)["enhancement"] as Dictionary)


func _base_modifier(configs: Dictionary) -> Dictionary:
	var profession: Dictionary = (((configs["professions"] as Dictionary)["professions"] as Array)[0] as Dictionary)
	return ((profession["base_modifiers"] as Array)[0] as Dictionary)


func _milestone(configs: Dictionary, index: int) -> Dictionary:
	var profession: Dictionary = (((configs["professions"] as Dictionary)["professions"] as Array)[0] as Dictionary)
	return ((profession["milestones"] as Array)[index] as Dictionary)


func _priority(configs: Dictionary, index: int) -> Dictionary:
	return (((configs["combat_runtime"] as Dictionary)["same_timestamp_priorities"] as Array)[index] as Dictionary)


func _first_skill(configs: Dictionary) -> Dictionary:
	return (((configs["skills"] as Dictionary)["skills"] as Array)[0] as Dictionary)


func _first_status(configs: Dictionary) -> Dictionary:
	return (((configs["skills"] as Dictionary)["statuses"] as Array)[0] as Dictionary)


func _assert_invalid(configs: Dictionary, needle: String, message: String) -> void:
	var errors: Array[String] = BalanceValidatorScript.validate_all(configs)
	assert_contains("\n".join(errors), needle, message)
