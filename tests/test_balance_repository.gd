extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	var stages_config: Dictionary = repository.get_config("stages")
	var progression_config: Dictionary = repository.get_config("progression")
	var resources_config: Dictionary = repository.get_config("resources")
	var slots_config: Dictionary = repository.get_config("equipment_slots")
	var equipment_config: Dictionary = repository.get_config("equipment")
	var professions_config: Dictionary = repository.get_config("professions")
	var affixes_config: Dictionary = repository.get_config("affixes")
	var loot_config: Dictionary = repository.get_config("loot")
	var reward_policy_config: Dictionary = repository.get_config("reward_policy")
	var combat_runtime_config: Dictionary = repository.get_config("combat_runtime")
	var skills_config: Dictionary = repository.get_config("skills")
	var session_runtime_config: Dictionary = repository.get_config("session_runtime")
	var offline_config: Dictionary = repository.get_config("offline")
	var evaluation_config: Dictionary = repository.get_config(
		"equipment_evaluation"
	)
	assert_equal(stages_config.get("runtime_source"), "stages", "stages array is runtime source")
	assert_equal(
		resources_config.get("balance_version"),
		"0.2.0",
		"resources keep the shared balance bundle version",
	)
	assert_equal(
		(resources_config.get("resources", []) as Array).size(),
		11,
		"loads all Save v3 stackable materials",
	)
	_assert_equipment_essence_resource_baseline(resources_config)
	_assert_progression_resource_baseline(resources_config)
	_assert_feature_unlock_baseline(progression_config)
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		assert_equal(
			repository.get_config(config_id).get("balance_version"),
			"0.2.0",
			"%s keeps the shared balance bundle version" % config_id,
		)
	assert_equal((stages_config.get("stages", []) as Array).size(), 50, "loads 50 stages")
	assert_equal((slots_config.get("slots", []) as Array).size(), 8, "loads 8 equipment slots")
	assert_equal(
		(professions_config.get("professions", []) as Array).size(), 3, "loads 3 professions"
	)
	assert_equal((affixes_config.get("affixes", []) as Array).size(), 15, "loads 15 affixes")
	assert_equal((affixes_config.get("tiers", []) as Array).size(), 5, "loads 5 affix tiers")
	assert_equal((equipment_config.get("qualities", []) as Array).size(), 4, "loads 4 qualities")
	assert_equal((skills_config.get("skills", []) as Array).size(), 6, "loads 3 primary and 3 secondary skills")
	assert_equal((skills_config.get("statuses", []) as Array).size(), 1, "loads the M1 burn status")
	assert_equal(
		(affixes_config.get("legendary_rules", []) as Array).size(),
		8,
		"loads 8 legendary rules"
	)
	assert_equal(repository.get_stage(1).get("hp"), 100, "stage 1 is available")
	assert_equal(repository.get_stage(50).get("hp"), 2662608, "stage 50 is available")
	assert_equal(repository.get_stage(9).get("item_level_min"), 8, "elite item level minimum")
	assert_equal(repository.get_stage(10).get("item_level_min"), 10, "boss item level minimum")
	assert_equal(repository.get_stage(1).get("profession_exp_reward"), 3, "stage 1 profession EXP")
	assert_equal(repository.get_stage(9).get("profession_exp_reward"), 4, "elite profession EXP has no type multiplier")
	assert_equal(repository.get_stage(10).get("profession_exp_reward"), 5, "Boss profession EXP has no type multiplier")
	assert_equal(repository.get_stage(50).get("profession_exp_reward"), 52, "stage 50 profession EXP")
	_assert_progression_material_baseline(repository)
	assert_equal(
		reward_policy_config.get("balance_version"),
		"0.2.0",
		"reward policy keeps the shared balance bundle version"
	)
	assert_approx(
		float(
			(reward_policy_config.get("boss_first_progression_clear", {}) as Dictionary).get(
				"character_exp_multiplier", 0.0
			)
		),
		2.0,
		"Boss first progression clear Character EXP multiplier baseline"
	)
	assert_equal(combat_runtime_config.get("balance_version"), "0.2.0", "combat runtime keeps the balance bundle version")
	assert_approx(float(combat_runtime_config.get("default_enemy_aps", 0.0)), 1.0, "M1 enemy APS baseline")
	assert_approx(float(combat_runtime_config.get("max_battle_duration_seconds", 0.0)), 600.0, "M1 timeout baseline")
	assert_equal(int(combat_runtime_config.get("max_processed_events", 0)), 100000, "M1 event safety limit")
	assert_equal(
		session_runtime_config.get("balance_version"),
		"0.2.0",
		"session runtime keeps the shared balance bundle version"
	)
	assert_approx(
		float(session_runtime_config.get("encounter_transition_seconds", 0.0)),
		0.5,
		"M2 encounter transition baseline"
	)
	assert_approx(
		float(session_runtime_config.get("revive_delay_seconds", 0.0)),
		5.0,
		"M2 revive delay baseline"
	)
	assert_equal(
		int(session_runtime_config.get("boss_failures_before_fallback", 0)),
		3,
		"M2 Boss fallback threshold"
	)
	assert_approx(
		float(session_runtime_config.get("boss_bottleneck_hint_seconds", 0.0)),
		180.0,
		"M2 Boss bottleneck hint baseline"
	)
	assert_equal(
		int(session_runtime_config.get("max_session_transitions_per_advance", 0)),
		10000,
		"M2 session transition safety limit"
	)
	assert_equal(
		int(offline_config.get("max_offline_seconds", 0)),
		604800,
		"M7 Offline settlement is capped to seven days",
	)
	assert_equal(
		int(offline_config.get("settlement_chunk_seconds", 0)),
		1800,
		"M7 Offline settlement uses thirty-minute chunks",
	)
	var evaluation_thresholds: Dictionary = evaluation_config.get(
		"thresholds", {}
	)
	assert_approx(
		float(evaluation_config.get("metric_epsilon", 0.0)),
		0.000001,
		"M9 evaluation metric epsilon is loaded",
	)
	assert_equal(
		evaluation_thresholds,
		{
			"noise_percent": 0.02,
			"meaningful_percent": 0.05,
			"downgrade_major_percent": 0.08,
			"strong_percent": 0.10,
			"conditional_build_percent": 0.15,
			"crit_heal_absolute": 0.0025,
		},
		"M9 classification thresholds have one repository-backed source",
	)
	var priority_ids: Array[String] = []
	for priority_value in combat_runtime_config.get("same_timestamp_priorities", []):
		priority_ids.append(String((priority_value as Dictionary).get("id", "")))
	assert_equal(
		priority_ids,
		[
			"boss_mechanic",
			"player_effect",
			"status_tick",
			"player_skill",
			"player_basic_attack",
			"enemy_basic_attack",
			"status_expire",
		],
		"same-timestamp priorities match the formal M11 order"
	)
	_assert_stage_baseline(stages_config, loot_config)
	_assert_generated_item_level_coverage(stages_config, affixes_config)
	_assert_equipment_baseline(slots_config, equipment_config, affixes_config, loot_config)
	var copied_core: Dictionary = repository.get_config("core_stats")
	copied_core["balance_version"] = "changed-by-test"
	assert_equal(
		repository.get_config("core_stats").get("balance_version"),
		"0.2.0",
		"repository returns isolated config copies"
	)
	var copied_resources: Dictionary = repository.get_config("resources")
	((copied_resources["resources"] as Array)[0] as Dictionary)["display_name_zh"] = "changed"
	assert_equal(
		(((repository.get_config("resources")["resources"] as Array)[0] as Dictionary)).get(
			"display_name_zh"
		),
		"装备精华",
		"repository returns an isolated resources deep copy",
	)
	var copied_session_runtime := repository.get_config("session_runtime")
	copied_session_runtime["encounter_transition_seconds"] = 99.0
	assert_approx(
		float(
			repository.get_config("session_runtime").get(
				"encounter_transition_seconds", 0.0
			)
		),
		0.5,
		"repository returns an isolated session runtime copy"
	)
	var copied_reward_policy := repository.get_config("reward_policy")
	(copied_reward_policy["boss_first_progression_clear"] as Dictionary)[
		"character_exp_multiplier"
	] = 99.0
	assert_approx(
		float(
			(
				repository.get_config("reward_policy").get(
					"boss_first_progression_clear", {}
				) as Dictionary
			).get("character_exp_multiplier", 0.0)
		),
		2.0,
		"repository returns an isolated reward policy copy"
	)
	var invalid_repository = BalanceRepositoryScript.new()
	assert_false(
		invalid_repository.load_from_directory("res://tests/fixtures/invalid_balance"),
		"invalid balance directory fails"
	)
	assert_contains(
		invalid_repository.get_error_report(),
		"core_stats.json:1: JSON parse error",
		"malformed JSON reports file and line"
	)


func _assert_progression_material_baseline(repository) -> void:
	assert_equal(
		repository.get_stage(10).get("first_progression_clear_material_rewards", []),
		[{"resource_id": "body_refinement_core", "amount": 1.0}],
		"Stage 10 first progression clear material baseline",
	)
	assert_equal(
		repository.get_stage(20).get("first_progression_clear_material_rewards", []),
		[{"resource_id": "qi_gathering_core", "amount": 1.0}],
		"Stage 20 first progression clear material baseline",
	)
	assert_equal(
		repository.get_stage(30).get("first_progression_clear_material_rewards", []),
		[{"resource_id": "foundation_establishment_core", "amount": 1.0}],
		"Stage 30 first progression clear material baseline",
	)
	assert_equal(
		repository.get_stage(40).get("first_progression_clear_material_rewards", []),
		[],
		"Stage 40 has no M5 Core reward",
	)
	assert_equal(
		repository.get_stage(50).get("first_progression_clear_material_rewards", []),
		[],
		"Stage 50 has no M5 Core reward",
	)


func _assert_equipment_essence_resource_baseline(resources_config: Dictionary) -> void:
	var equipment_essence := _find_by_id(
		resources_config.get("resources", []), "equipment_essence"
	)
	assert_equal(
		equipment_essence.get("display_name_zh"),
		"装备精华",
		"Equipment Essence uses the formal display name",
	)
	assert_equal(
		equipment_essence.get("kind"),
		"equipment_material",
		"Equipment Essence is a stackable equipment material",
	)


func _assert_feature_unlock_baseline(progression_config: Dictionary) -> void:
	var feature_unlocks: Array = progression_config.get("feature_unlocks", [])
	assert_equal(feature_unlocks.size(), 6, "M11 defines the six formal feature unlocks")
	for feature_id in ["slot_enhancement", "auto_salvage"]:
		var feature := _find_by_id(feature_unlocks, feature_id)
		assert_equal(
			feature.get("minimum_global_layer"),
			10,
			"%s unlocks at Body Refinement layer one" % feature_id,
		)
	for expected in [
		{"id": "garden_plot_2", "minimum_global_layer": 10},
		{"id": "garden_plot_3", "minimum_global_layer": 19},
		{"id": "secondary_skill", "minimum_global_layer": 19},
		{"id": "legendary_rule", "minimum_global_layer": 28},
	]:
		var feature := _find_by_id(feature_unlocks, String(expected["id"]))
		assert_equal(
			feature.get("minimum_global_layer"),
			expected["minimum_global_layer"],
			"%s uses the formal M11 feature gate" % expected["id"],
		)


func _assert_progression_resource_baseline(resources_config: Dictionary) -> void:
	for expected_resource in [
		{"id": "body_refinement_core", "display_name_zh": "炼体核心"},
		{"id": "qi_gathering_core", "display_name_zh": "聚气核心"},
		{"id": "foundation_establishment_core", "display_name_zh": "筑基核心"},
	]:
		var resource := _find_by_id(
			resources_config.get("resources", []), String(expected_resource["id"])
		)
		assert_equal(
			resource.get("display_name_zh"),
			expected_resource["display_name_zh"],
			"progression material uses the formal display name",
		)
		assert_equal(
			resource.get("kind"),
			"progression_material",
			"Boss Core is a progression material",
		)


func _assert_equipment_baseline(
	slots_config: Dictionary,
	equipment_config: Dictionary,
	affixes_config: Dictionary,
	loot_config: Dictionary
) -> void:
	var weapon := _find_by_id(slots_config.get("slots", []), "weapon")
	assert_approx((weapon.get("base_stats", {}) as Dictionary).get("atk", 0.0), 6.0, "weapon ATK base")
	var legendary := _find_by_id(equipment_config.get("qualities", []), "legendary")
	assert_approx(legendary.get("main_stat_multiplier", 0.0), 1.3, "legendary main stat multiplier")
	var expected_quality_metadata := {
		"common": {"salvage_essence": 1, "display_color": "#C8C8C8"},
		"rare": {"salvage_essence": 3, "display_color": "#4DA3FF"},
		"epic": {"salvage_essence": 12, "display_color": "#B56CFF"},
		"legendary": {"salvage_essence": 50, "display_color": "#FFB347"},
	}
	for quality_id in expected_quality_metadata:
		var quality := _find_by_id(equipment_config.get("qualities", []), quality_id)
		var expected: Dictionary = expected_quality_metadata[quality_id]
		assert_equal(
			quality.get("salvage_essence"),
			expected["salvage_essence"],
			"%s salvage yield matches the M6 contract" % quality_id,
		)
		assert_equal(
			quality.get("display_color"),
			expected["display_color"],
			"%s display color matches the M6 visual contract" % quality_id,
		)
	var crit_heal := _find_by_id(affixes_config.get("affixes", []), "crit_heal")
	assert_approx(crit_heal.get("internal_cooldown_seconds", 0.0), 0.5, "crit-heal internal cooldown")
	assert_equal(loot_config.get("legendary_pity_drop_count"), 200, "legendary pity count")
	var enhancement: Dictionary = slots_config["enhancement"]
	var maximum_level := int(enhancement["maximum_level"])
	var gold_rules: Dictionary = enhancement["gold_cost"]
	var essence_rules: Dictionary = enhancement["essence_cost"]
	assert_equal(int(enhancement.get("minimum_level", -1)), 0, "enhancement minimum is +0")
	assert_equal(maximum_level, 50, "enhancement maximum is +50")
	assert_approx(
		float(enhancement.get("main_stat_per_level", 0.0)),
		0.02,
		"each enhancement level adds two percent main stat",
	)
	assert_equal(int(enhancement.get("bonus_interval", 0)), 10, "enhancement bonus interval")
	assert_approx(
		float(enhancement.get("bonus_per_interval", 0.0)),
		0.05,
		"each enhancement interval adds five percent main stat",
	)
	assert_approx(float(gold_rules.get("base", 0.0)), 100.0, "Gold cost base")
	assert_approx(float(gold_rules.get("growth", 0.0)), 1.18, "Gold cost growth")
	assert_equal(gold_rules.get("rounding"), "floor", "Gold enhancement cost rounds down")
	assert_approx(float(essence_rules.get("base", 0.0)), 2.0, "Essence cost base")
	assert_approx(float(essence_rules.get("growth", 0.0)), 1.12, "Essence cost growth")
	assert_equal(essence_rules.get("rounding"), "ceil", "Essence enhancement cost rounds up")
	var total_gold := 0
	var total_essence := 0
	for level in range(int(enhancement["minimum_level"]), maximum_level):
		total_gold += floori(float(gold_rules["base"]) * pow(float(gold_rules["growth"]), level))
		total_essence += ceili(
			float(essence_rules["base"]) * pow(float(essence_rules["growth"]), level)
		)
	assert_equal(total_gold, 2181282, "single slot +0 to +50 cumulative gold")
	assert_equal(total_essence, 4826, "single slot +0 to +50 cumulative essence")
	var slot_multiplier := (
		1.0
		+ float(enhancement["main_stat_per_level"]) * maximum_level
		+ float(enhancement["bonus_per_interval"])
		* floori(float(maximum_level) / float(enhancement["bonus_interval"]))
	)
	assert_approx(slot_multiplier, 2.25, "slot enhancement multiplier at +50")


func _find_by_id(entries: Array, entry_id: String) -> Dictionary:
	for entry_value in entries:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		if String(entry.get("id", "")) == entry_id:
			return entry
	return {}


func _assert_stage_baseline(stages_config: Dictionary, loot_config: Dictionary) -> void:
	var generation: Dictionary = stages_config.get("baseline_generation", {})
	var stat_rules: Dictionary = generation.get("enemy_stats", {})
	var reward_rules: Dictionary = generation.get("rewards", {})
	var type_multipliers: Dictionary = generation.get("enemy_type_multipliers", {})
	var item_offsets: Dictionary = loot_config.get("item_level_offsets", {})
	for stage_value in stages_config.get("stages", []):
		var stage: Dictionary = stage_value
		var number := int(stage["number"])
		assert_true(
			stage.has("profession_exp_reward"),
			"stage %d materializes profession EXP reward" % number
		)
		var type_id := String(stage["enemy_type_id"])
		var multipliers: Dictionary = type_multipliers[type_id]
		for stat_id in ["hp", "atk", "def"]:
			var rule: Dictionary = stat_rules[stat_id]
			var base_value := floori(
				float(rule["base"]) * pow(float(rule["growth"]), float(number - 1))
			)
			var expected := floori(float(base_value) * float(multipliers[stat_id]))
			assert_equal(
				stage[stat_id], expected, "stage %d %s matches baseline formula" % [number, stat_id]
			)
		for reward_id in ["exp", "gold"]:
			var rule: Dictionary = reward_rules[reward_id]
			var base_value := floori(
				float(rule["base"]) * pow(float(rule["growth"]), float(number - 1))
			)
			var expected := base_value * int(multipliers[reward_id])
			assert_equal(
				stage[reward_id + "_reward"],
				expected,
				"stage %d %s reward matches baseline formula" % [number, reward_id]
			)
		var cultivation_rule: Dictionary = reward_rules["cultivation"]
		var base_cultivation := int(cultivation_rule["base"]) + floori(
			float(number - 1) / float(cultivation_rule["stage_interval"])
		)
		assert_equal(
			stage["cultivation_reward"],
			base_cultivation * int(multipliers["cultivation"]),
			"stage %d cultivation matches baseline formula" % number
		)
		var profession_exp_rule: Dictionary = reward_rules["profession_exp"]
		var expected_profession_exp := maxi(
			int(profession_exp_rule["minimum"]),
			floori(
				float(profession_exp_rule["base"])
				* pow(float(profession_exp_rule["growth"]), float(number - 1))
			)
		)
		assert_equal(
			stage["profession_exp_reward"],
			expected_profession_exp,
			"stage %d profession EXP matches the unmultiplied baseline formula" % number
		)
		var offsets: Dictionary = item_offsets[type_id]
		assert_equal(
			stage["item_level_min"],
			maxi(1, number + int(offsets["minimum"])),
			"stage %d item minimum matches type rule" % number
		)
		assert_equal(
			stage["item_level_max"],
			number + int(offsets["maximum"]),
			"stage %d item maximum matches type rule" % number
		)


func _assert_generated_item_level_coverage(
	stages_config: Dictionary, affixes_config: Dictionary
) -> void:
	var generated_levels: Dictionary = {}
	for stage_value in stages_config.get("stages", []):
		var stage: Dictionary = stage_value
		for item_level in range(int(stage["item_level_min"]), int(stage["item_level_max"]) + 1):
			generated_levels[item_level] = true
	for item_level_value in generated_levels:
		var item_level := int(item_level_value)
		var coverage_count := 0
		for tier_value in affixes_config.get("tiers", []):
			var tier: Dictionary = tier_value
			if item_level >= int(tier["item_level_min"]) and item_level <= int(tier["item_level_max"]):
				coverage_count += 1
		assert_equal(
			coverage_count,
			1,
			"generated ItemLevel %d is covered by exactly one affix tier" % item_level
		)
