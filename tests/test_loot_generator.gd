extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _stage_repository
var _equipment_repository
var _affix_repository
var _equipment_generator
var _loot_repository

var _loot_rngs_by_seed: Dictionary = {}
var _instance_id_prefix: String = "loot"
var _instance_id_mode: String = "normal"
var _instance_id_call_count: int = 0


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in ["equipment", "equipment_slots", "affixes", "loot", "stages"]:
		_configs[config_id] = balance.get_config(config_id)
	_stage_repository = StageRepositoryScript.new(_configs["stages"])
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_equipment_generator = EquipmentGeneratorScript.new(
		_equipment_repository, _affix_repository
	)
	_loot_repository = LootRepositoryScript.new(_configs["loot"])
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_affix_repository.is_valid(), _affix_repository.get_error_report())
	assert_true(_equipment_generator.is_valid(), "formal EquipmentGenerator is valid")
	assert_true(_loot_repository.is_valid(), _loot_repository.get_error_report())
	if (
		not _equipment_repository.is_valid()
		or not _affix_repository.is_valid()
		or not _loot_repository.is_valid()
	):
		return

	_test_formal_loot_repository()
	_test_quality_order_and_boundaries()
	_test_quality_config_validation()
	_test_non_victory_and_seed_allocation()
	_test_minimum_drop_counts()
	_test_item_level_ranges_and_fixed_range_rng()
	_test_template_pool_order_and_selection()
	_test_rarity_is_selected_by_loot_generator()
	_test_deferred_advanced_rules_are_ignored()
	_test_m4_m5_progression_metadata_is_loot_inert()
	_test_same_seed_determinism()
	_test_per_victory_seed_isolation()
	_test_preflight_failures_consume_no_seed()
	_test_instance_id_rng_isolation_and_failure()


func _test_formal_loot_repository() -> void:
	assert_approx(
		_loot_repository.get_normal_drop_chance(),
		0.2,
		"normal drop chance comes from formal loot config"
	)
	assert_equal(
		_loot_repository.get_guaranteed_equipment_count("elite"),
		2,
		"elite guaranteed count comes from formal loot config"
	)
	assert_equal(
		_loot_repository.get_guaranteed_equipment_count("boss"),
		4,
		"Boss guaranteed count comes from formal loot config"
	)
	for enemy_type_id in ["normal", "elite", "boss"]:
		assert_true(
			_loot_repository.is_supported_enemy_type(enemy_type_id),
			"%s is a formal Loot enemy type" % enemy_type_id
		)
	assert_false(
		_loot_repository.is_supported_enemy_type("technical_stop"),
		"technical stop is not a Loot enemy type"
	)
	var quality_ids: Array[String] = []
	for entry in _loot_repository.get_quality_entries():
		quality_ids.append(String(entry["id"]))
	assert_equal(
		quality_ids,
		["common", "rare", "epic", "legendary"],
		"quality entries expose the stable formal order"
	)


func _test_quality_order_and_boundaries() -> void:
	var boundary_cases := [
		{"roll": 0.0, "rarity": EquipmentRarityScript.COMMON},
		{"roll": 0.699999, "rarity": EquipmentRarityScript.COMMON},
		{"roll": 0.7, "rarity": EquipmentRarityScript.RARE},
		{"roll": 0.939999, "rarity": EquipmentRarityScript.RARE},
		{"roll": 0.94, "rarity": EquipmentRarityScript.EPIC},
		{"roll": 0.994999, "rarity": EquipmentRarityScript.EPIC},
		{"roll": 0.995, "rarity": EquipmentRarityScript.LEGENDARY},
		{"roll": 1.0, "rarity": EquipmentRarityScript.LEGENDARY},
	]
	for boundary in boundary_cases:
		assert_equal(
			_loot_repository.rarity_for_roll(float(boundary["roll"])),
			boundary["rarity"],
			"quality roll %s resolves at the formal cumulative boundary"
			% boundary["roll"]
		)
	var common_only_repository = LootRepositoryScript.new(_loot_config_with_common_only())
	assert_equal(
		common_only_repository.rarity_for_roll(1.0),
		EquipmentRarityScript.COMMON,
		"roll 1.0 falls back to the last positive quality bucket"
	)


func _test_quality_config_validation() -> void:
	var missing_quality: Dictionary = _configs["loot"].duplicate(true)
	(missing_quality["quality_weights"] as Dictionary).erase("rare")
	var missing_repository = LootRepositoryScript.new(missing_quality)
	assert_false(missing_repository.is_valid(), "missing quality weight is rejected")
	assert_contains(
		missing_repository.get_error_report(),
		"missing rarity 'rare'",
		"missing quality error identifies the stable key"
	)

	var negative_weight: Dictionary = _configs["loot"].duplicate(true)
	(negative_weight["quality_weights"] as Dictionary)["common"] = -0.1
	var negative_repository = LootRepositoryScript.new(negative_weight)
	assert_false(negative_repository.is_valid(), "negative quality weight is rejected")

	var invalid_total: Dictionary = _configs["loot"].duplicate(true)
	(invalid_total["quality_weights"] as Dictionary)["common"] = 0.6
	var invalid_total_repository = LootRepositoryScript.new(invalid_total)
	assert_false(invalid_total_repository.is_valid(), "invalid quality weight total is rejected")
	assert_contains(
		invalid_total_repository.get_error_report(),
		"weights must add up to 1.0",
		"invalid quality total reports the formal probability rule"
	)

	var unknown_quality: Dictionary = _configs["loot"].duplicate(true)
	(unknown_quality["quality_weights"] as Dictionary)["mythic"] = 0.0
	var unknown_repository = LootRepositoryScript.new(unknown_quality)
	assert_false(unknown_repository.is_valid(), "unknown quality key is rejected")


func _test_non_victory_and_seed_allocation() -> void:
	_reset_factories()
	var root_rng = ScriptedSeedRNGScript.new([101, 102])
	var generator = _new_generator(root_rng)
	assert_true(
		generator.generate_for_battle_finished(_battle_event(1, 1, 1, "defeat")) == null,
		"defeat produces no LootResult"
	)
	assert_true(
		generator.generate_for_battle_finished(_battle_event(2, 2, 1, "timeout")) == null,
		"timeout produces no LootResult"
	)
	assert_equal(root_rng.call_count, 0, "defeat and timeout allocate no Loot seed")

	var miss_rng = _script_loot_rng(101, [0.9])
	var miss_result = generator.generate_for_battle_finished(
		_battle_event(3, 3, 1, "victory")
	)
	assert_true(miss_result != null and miss_result.is_success(), "valid victory produces a result")
	if miss_result != null:
		assert_equal(miss_result.loot_seed, 101, "victory records its allocated Loot seed")
		assert_equal(miss_result.drops.size(), 0, "normal miss records an empty drop list")
	assert_equal(root_rng.call_count, 1, "valid victory allocates exactly one root Loot seed")
	assert_equal(miss_rng.call_count, 1, "normal miss consumes only its drop-chance roll")


func _test_minimum_drop_counts() -> void:
	var cases := [
		{"label": "normal miss", "stage": 1, "rolls": [0.9], "count": 0},
		{"label": "normal hit", "stage": 1, "rolls": [0.0, 0.0, 0.0, 0.0], "count": 1},
		{"label": "elite", "stage": 9, "rolls": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "count": 2},
		{
			"label": "boss",
			"stage": 10,
			"rolls": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
			"count": 4,
		},
	]
	for case_index in range(cases.size()):
		_reset_factories()
		var loot_seed := 200 + case_index
		var root_rng = ScriptedSeedRNGScript.new([loot_seed])
		_script_loot_rng(loot_seed, cases[case_index]["rolls"])
		var result = _new_generator(root_rng).generate_for_battle_finished(
			_battle_event(10 + case_index, 10 + case_index, int(cases[case_index]["stage"]), "victory")
		)
		assert_true(result != null and result.is_success(), "%s generation succeeds" % cases[case_index]["label"])
		if result == null:
			continue
		assert_equal(
			result.drops.size(),
			cases[case_index]["count"],
			"%s uses the minimal M3 drop count" % cases[case_index]["label"]
		)
		assert_equal(root_rng.call_count, 1, "%s allocates one Loot seed" % cases[case_index]["label"])
		var ids: Dictionary = {}
		for drop in result.drops:
			assert_false(ids.has(drop.instance_id), "one result never repeats an instance_id")
			ids[drop.instance_id] = true


func _test_item_level_ranges_and_fixed_range_rng() -> void:
	for stage_number in [1, 9, 10, 49, 50]:
		var stage: Dictionary = _stage_repository.get_stage(stage_number)
		for boundary_roll in [0.0, 1.0]:
			_reset_factories()
			var loot_seed: int = stage_number * 10 + int(boundary_roll)
			var root_rng = ScriptedSeedRNGScript.new([loot_seed])
			var scripted_values: Array = []
			if String(stage["enemy_type_id"]) == "normal":
				scripted_values.append(0.0)
			var drop_count := 1
			if String(stage["enemy_type_id"]) != "normal":
				drop_count = _loot_repository.get_guaranteed_equipment_count(
					String(stage["enemy_type_id"])
				)
			for _drop_index in range(drop_count):
				scripted_values.append(0.0)
				scripted_values.append(boundary_roll)
				scripted_values.append(0.0)
			_script_loot_rng(loot_seed, scripted_values)
			var result = _new_generator(root_rng).generate_for_battle_finished(
				_battle_event(stage_number, stage_number, stage_number, "victory")
			)
			assert_true(result != null and result.is_success(), "Stage %d boundary Loot generates" % stage_number)
			if result == null:
				continue
			for drop in result.drops:
				assert_true(
					drop.item_level >= int(stage["item_level_min"])
					and drop.item_level <= int(stage["item_level_max"]),
					"Stage %d ItemLevel stays in its configured closed interval" % stage_number
				)

	var fixed_stage: Dictionary = _stage_repository.get_stage(9)
	fixed_stage["item_level_min"] = 10
	fixed_stage["item_level_max"] = 10
	var fixed_stage_repository = StageRepositoryScript.new({"stages": [fixed_stage]})
	var common_loot_config := _loot_config_with_common_only()
	var common_loot_repository = LootRepositoryScript.new(common_loot_config)
	_reset_factories()
	var fixed_root = ScriptedSeedRNGScript.new([9010])
	var fixed_rng = _script_loot_rng(9010, [0.0, 0.0, 0.0, 0.0])
	var fixed_generator = _new_generator(
		fixed_root,
		{
			"stage_repository": fixed_stage_repository,
			"loot_repository": common_loot_repository,
		}
	)
	var fixed_result = fixed_generator.generate_for_battle_finished(
		_battle_event(90, 90, 9, "victory")
	)
	assert_true(fixed_result != null and fixed_result.is_success(), "fixed ItemLevel range generates")
	if fixed_result != null:
		for drop in fixed_result.drops:
			assert_equal(drop.item_level, 10, "fixed ItemLevel range preserves its only value")
	assert_equal(
		fixed_rng.call_count,
		4,
		"two fixed-level Elite drops consume only Template and quality rolls"
	)


func _test_template_pool_order_and_selection() -> void:
	var expected_ids: Array[String] = [
		"weapon", "helmet", "chest", "gloves", "boots", "necklace", "ring", "talisman"
	]
	assert_equal(
		_equipment_repository.get_template_ids(),
		expected_ids,
		"formal EquipmentRepository exposes stable slot order"
	)
	var reversed_slots: Dictionary = _configs["equipment_slots"].duplicate(true)
	var reversed_values: Array = (reversed_slots["slots"] as Array).duplicate(true)
	reversed_values.reverse()
	reversed_slots["slots"] = reversed_values
	var reversed_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], reversed_slots
	)
	assert_true(reversed_repository.is_valid(), reversed_repository.get_error_report())
	assert_equal(
		reversed_repository.get_template_ids(),
		expected_ids,
		"Template order is formal even when config entries arrive reversed"
	)

	var fixed_normal_stage: Dictionary = _stage_repository.get_stage(1)
	fixed_normal_stage["item_level_min"] = 1
	fixed_normal_stage["item_level_max"] = 1
	var fixed_stage_repository = StageRepositoryScript.new({"stages": [fixed_normal_stage]})
	var common_loot_repository = LootRepositoryScript.new(_loot_config_with_common_only(true))
	for template_index in range(expected_ids.size()):
		_reset_factories()
		var loot_seed := 1000 + template_index
		var root_rng = ScriptedSeedRNGScript.new([loot_seed])
		var template_roll := (float(template_index) + 0.25) / float(expected_ids.size())
		_script_loot_rng(loot_seed, [template_roll, 0.0])
		var generator = _new_generator(
			root_rng,
			{
				"stage_repository": fixed_stage_repository,
				"loot_repository": common_loot_repository,
			}
		)
		var result = generator.generate_for_battle_finished(
			_battle_event(100 + template_index, 100 + template_index, 1, "victory")
		)
		assert_true(result != null and result.is_success(), "Template boundary %d generates" % template_index)
		if result != null and not result.drops.is_empty():
			assert_equal(
				result.drops[0].template_id,
				expected_ids[template_index],
				"equal slot selection maps index %d to stable Template" % template_index
			)


func _test_rarity_is_selected_by_loot_generator() -> void:
	var fixed_stage: Dictionary = _stage_repository.get_stage(1)
	fixed_stage["item_level_min"] = 1
	fixed_stage["item_level_max"] = 1
	var fixed_stage_repository = StageRepositoryScript.new({"stages": [fixed_stage]})
	var guaranteed_normal_repository = LootRepositoryScript.new(
		_loot_config_with_guaranteed_normal()
	)
	var rarity_cases := [
		{"roll": 0.1, "rarity": EquipmentRarityScript.COMMON},
		{"roll": 0.7, "rarity": EquipmentRarityScript.RARE},
		{"roll": 0.94, "rarity": EquipmentRarityScript.EPIC},
		{"roll": 0.995, "rarity": EquipmentRarityScript.LEGENDARY},
	]
	for case_index in range(rarity_cases.size()):
		_reset_factories()
		var loot_seed := 1200 + case_index
		var root_rng = ScriptedSeedRNGScript.new([loot_seed])
		_script_loot_rng(loot_seed, [0.0, rarity_cases[case_index]["roll"]])
		var generator = _new_generator(
			root_rng,
			{
				"stage_repository": fixed_stage_repository,
				"loot_repository": guaranteed_normal_repository,
			}
		)
		var result = generator.generate_for_battle_finished(
			_battle_event(120 + case_index, 120 + case_index, 1, "victory")
		)
		assert_true(result != null and result.is_success(), "quality case %d generates" % case_index)
		if result != null and not result.drops.is_empty():
			assert_equal(
				result.drops[0].rarity,
				rarity_cases[case_index]["rarity"],
				"LootGenerator passes its selected rarity into EquipmentGenerator"
			)


func _test_deferred_advanced_rules_are_ignored() -> void:
	var common_config := _loot_config_with_common_only()
	var advanced_config := common_config.duplicate(true)
	((advanced_config["drops"] as Dictionary)["elite"] as Dictionary)[
		"quality_upward_rerolls"
	] = 999
	advanced_config["boss_first_kill"] = {
		"minimum_quality": "legendary",
		"minimum_quality_count": 99,
		"legendary_chance": 1.0,
	}
	advanced_config["legendary_pity_drop_count"] = 1
	advanced_config["item_level_offsets"] = {
		"normal": {"minimum": 999, "maximum": 999},
		"elite": {"minimum": 999, "maximum": 999},
		"boss": {"minimum": 999, "maximum": 999},
	}
	advanced_config["salvage_essence"] = {
		"common": 999, "rare": 999, "epic": 999, "legendary": 999
	}
	for stage_number in [9, 10]:
		var baseline := _generate_with_config_and_seed(common_config, stage_number, 5500)
		var advanced := _generate_with_config_and_seed(advanced_config, stage_number, 5500)
		assert_equal(
			advanced,
			baseline,
			"Stage %d ignores upward reroll, first-kill, pity, offsets, and salvage fields"
			% stage_number
		)

	_reset_factories()
	var root_rng = ScriptedSeedRNGScript.new([5600])
	var elite_rng = _script_loot_rng(5600, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var generator = _new_generator(
		root_rng,
		{"loot_repository": LootRepositoryScript.new(advanced_config)}
	)
	var result = generator.generate_for_battle_finished(
		_battle_event(560, 560, 9, "victory")
	)
	assert_true(result != null and result.is_success(), "advanced-field Elite fixture generates")
	assert_equal(
		elite_rng.call_count,
		6,
		"Elite consumes no quality upward reroll beyond two base quality rolls"
	)


func _test_m4_m5_progression_metadata_is_loot_inert() -> void:
	var battle_finished := _battle_event(570, 570, 10, "victory")
	var baseline := _generate_event_with_root_seed(battle_finished, 5700)
	var with_growth := battle_finished.duplicate(true)
	var growth_payload: Dictionary = with_growth["payload"]
	growth_payload["first_progression_clear"] = true
	growth_payload["boss_first_clear_exp_bonus"] = 600
	growth_payload["reward_settlement"] = {
		"character_exp_gained": 1200,
		"cultivation_gained": 20,
		"gold_gained": 170,
		"profession_exp_gained": 5,
		"materials_before": {"body_refinement_core": 0},
		"materials_after": {"body_refinement_core": 1},
		"materials_gained": {"body_refinement_core": 1},
		"grant": {"materials": {"body_refinement_core": 1}},
	}
	var growth_inert := _generate_event_with_root_seed(with_growth, 5700)
	assert_equal(
		growth_inert["loot_seed"],
		baseline["loot_seed"],
		"Boss first-clear Growth metadata cannot change the Loot seed",
	)
	assert_equal(
		growth_inert["_observed_root_seed_calls"],
		1,
		"Boss first-clear Growth metadata still consumes exactly one root Loot seed",
	)
	assert_equal(
		(growth_inert["drops"] as Array).size(),
		(baseline["drops"] as Array).size(),
		"Boss first-clear Growth metadata cannot change the Loot drop count",
	)
	assert_equal(
		growth_inert,
		baseline,
		"same seed and victory fact keep every Loot roll unchanged with M4/M5 progression metadata",
	)


func _test_same_seed_determinism() -> void:
	var first := _generate_event_stream(777777)
	var replay := _generate_event_stream(777777)
	assert_equal(replay, first, "same root Loot seed and Session events reproduce all LootResults")


func _test_per_victory_seed_isolation() -> void:
	_reset_factories()
	var first_root = ScriptedSeedRNGScript.new([111, 222])
	var first_generator = _new_generator(first_root)
	_script_loot_rng(111, [0.9])
	var first_result = first_generator.generate_for_battle_finished(
		_battle_event(1, 1, 1, "victory")
	)
	assert_true(first_result != null, "short first-victory Loot path completes")
	var first_second = first_generator.generate_for_battle_finished(
		_battle_event(2, 2, 9, "victory")
	)

	_reset_factories()
	var second_root = ScriptedSeedRNGScript.new([111, 222])
	var second_generator = _new_generator(second_root)
	var long_first = second_generator.generate_for_battle_finished(
		_battle_event(1, 1, 10, "victory")
	)
	assert_true(long_first != null, "long first-victory Loot path completes")
	var second_second = second_generator.generate_for_battle_finished(
		_battle_event(2, 2, 9, "victory")
	)
	assert_true(first_second != null and second_second != null, "second victories generate")
	if first_second != null and second_second != null:
		assert_equal(first_second.loot_seed, 222, "short path second victory receives seed 222")
		assert_equal(second_second.loot_seed, 222, "long path second victory receives seed 222")
		assert_equal(
			second_second.to_dictionary(),
			first_second.to_dictionary(),
			"different first-victory roll counts cannot alter later victory Loot"
		)
	assert_equal(first_root.call_count, 2, "short path allocates one root seed per victory")
	assert_equal(second_root.call_count, 2, "long path allocates one root seed per victory")


func _test_preflight_failures_consume_no_seed() -> void:
	var cases: Array[Dictionary] = []
	cases.append(
		{
			"label": "missing Stage",
			"event": _battle_event(1, 1, 999, "victory"),
			"overrides": {},
			"error": "Stage 999",
		}
	)
	var reversed_stage: Dictionary = _stage_repository.get_stage(1)
	reversed_stage["item_level_min"] = 5
	reversed_stage["item_level_max"] = 4
	cases.append(
		{
			"label": "reversed ItemLevel range",
			"event": _battle_event(1, 1, 1, "victory"),
			"overrides": {
				"stage_repository": StageRepositoryScript.new({"stages": [reversed_stage]})
			},
			"error": "invalid ItemLevel range",
		}
	)
	var uncovered_stage: Dictionary = _stage_repository.get_stage(1)
	uncovered_stage["item_level_min"] = 55
	uncovered_stage["item_level_max"] = 55
	cases.append(
		{
			"label": "uncovered ItemLevel range",
			"event": _battle_event(1, 1, 1, "victory"),
			"overrides": {
				"stage_repository": StageRepositoryScript.new({"stages": [uncovered_stage]})
			},
			"error": "not covered",
		}
	)
	var invalid_enemy_stage: Dictionary = _stage_repository.get_stage(1)
	invalid_enemy_stage["enemy_type_id"] = "phantom"
	cases.append(
		{
			"label": "unsupported enemy type",
			"event": _battle_event(1, 1, 1, "victory"),
			"overrides": {
				"stage_repository": StageRepositoryScript.new({"stages": [invalid_enemy_stage]})
			},
			"error": "unsupported enemy type",
		}
	)
	var invalid_loot: Dictionary = _configs["loot"].duplicate(true)
	(invalid_loot["quality_weights"] as Dictionary).erase("epic")
	cases.append(
		{
			"label": "invalid quality weights",
			"event": _battle_event(1, 1, 1, "victory"),
			"overrides": {"loot_repository": LootRepositoryScript.new(invalid_loot)},
			"error": "LootRepository",
		}
	)
	cases.append(
		{
			"label": "invalid instance ID factory",
			"event": _battle_event(1, 1, 1, "victory"),
			"overrides": {"instance_id_factory": Callable()},
			"error": "instance_id factory",
		}
	)
	for case in cases:
		_reset_factories()
		var root_rng = ScriptedSeedRNGScript.new([9900])
		var generator = _new_generator(root_rng, case["overrides"])
		var result = generator.generate_for_battle_finished(case["event"])
		assert_true(result == null, "%s fails during preflight" % case["label"])
		assert_contains(
			generator.get_last_error(),
			String(case["error"]),
			"%s reports its preflight reason" % case["label"]
		)
		assert_equal(root_rng.call_count, 0, "%s consumes no root Loot seed" % case["label"])


func _test_instance_id_rng_isolation_and_failure() -> void:
	_reset_factories()
	_instance_id_prefix = "identity-a"
	var first_root = ScriptedSeedRNGScript.new([8800])
	var first = _new_generator(first_root).generate_for_battle_finished(
		_battle_event(88, 88, 10, "victory")
	)
	_reset_factories()
	_instance_id_prefix = "identity-b"
	var second_root = ScriptedSeedRNGScript.new([8800])
	var second = _new_generator(second_root).generate_for_battle_finished(
		_battle_event(88, 88, 10, "victory")
	)
	assert_true(first != null and second != null, "instance identity fixtures generate")
	if first != null and second != null:
		assert_equal(
			_without_instance_ids(second.to_dictionary()),
			_without_instance_ids(first.to_dictionary()),
			"changing instance IDs cannot change any Loot attribute roll"
		)

	_reset_factories()
	_instance_id_mode = "empty"
	var failing_root = ScriptedSeedRNGScript.new([8810])
	var failing_result = _new_generator(failing_root).generate_for_battle_finished(
		_battle_event(89, 89, 10, "victory")
	)
	assert_true(failing_result != null, "post-seed ID failure still returns a LootResult")
	if failing_result != null:
		assert_false(failing_result.is_success(), "invalid ID marks LootResult failed")
		assert_equal(failing_result.loot_seed, 8810, "failed result preserves consumed Loot seed")
		assert_true(failing_result.drops.is_empty(), "failed result exposes no partial equipment")
	assert_equal(failing_root.call_count, 1, "post-seed failure does not roll back the root seed")


func _new_generator(root_rng, overrides: Dictionary = {}):
	var dependencies := {
		"loot_repository": _loot_repository,
		"equipment_repository": _equipment_repository,
		"equipment_generator": _equipment_generator,
		"stage_repository": _stage_repository,
		"root_loot_seed_stream": root_rng,
		"loot_rng_factory": Callable(self, "_create_loot_rng"),
		"instance_id_factory": Callable(self, "_create_instance_id"),
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	return LootGeneratorScript.new(dependencies)


func _create_loot_rng(seed_value: int):
	if _loot_rngs_by_seed.has(seed_value):
		return _loot_rngs_by_seed[seed_value]
	return GameRNGScript.new(seed_value)


func _script_loot_rng(seed_value: int, values: Array):
	var rng = ScriptedRNGScript.new(values, seed_value)
	_loot_rngs_by_seed[seed_value] = rng
	return rng


func _create_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	_instance_id_call_count += 1
	if _instance_id_mode == "empty":
		return ""
	if _instance_id_mode == "duplicate":
		return "%s-duplicate" % _instance_id_prefix
	return "%s-%d-%d-%d-%d" % [
		_instance_id_prefix,
		source_sequence,
		battle_serial,
		stage_number,
		drop_index,
	]


func _reset_factories() -> void:
	_loot_rngs_by_seed.clear()
	_instance_id_prefix = "loot"
	_instance_id_mode = "normal"
	_instance_id_call_count = 0


func _battle_event(
	sequence: int, battle_serial: int, stage_number: int, outcome: String
) -> Dictionary:
	return {
		"sequence": sequence,
		"session_time": float(sequence),
		"type": "battle_finished",
		"payload": {
			"stage_number": stage_number,
			"battle_serial": battle_serial,
			"battle_seed": 100000 + battle_serial,
			"outcome": outcome,
			"termination_reason": "unit_died",
			"duration_seconds": 1.0,
		},
	}


func _loot_config_with_common_only(normal_guaranteed: bool = false) -> Dictionary:
	var config: Dictionary = _configs["loot"].duplicate(true)
	config["quality_weights"] = {
		"common": 1.0,
		"rare": 0.0,
		"epic": 0.0,
		"legendary": 0.0,
	}
	if normal_guaranteed:
		((config["drops"] as Dictionary)["normal"] as Dictionary)[
			"equipment_drop_chance"
		] = 1.0
	return config


func _loot_config_with_guaranteed_normal() -> Dictionary:
	var config: Dictionary = _configs["loot"].duplicate(true)
	((config["drops"] as Dictionary)["normal"] as Dictionary)[
		"equipment_drop_chance"
	] = 1.0
	return config


func _generate_with_config_and_seed(
	loot_config: Dictionary, stage_number: int, root_seed: int
) -> Dictionary:
	_reset_factories()
	var root_rng = ScriptedSeedRNGScript.new([root_seed])
	var generator = _new_generator(
		root_rng,
		{"loot_repository": LootRepositoryScript.new(loot_config)}
	)
	var result = generator.generate_for_battle_finished(
		_battle_event(500, 500, stage_number, "victory")
	)
	if result == null:
		return {"error": generator.get_last_error()}
	return result.to_dictionary()


func _generate_event_with_root_seed(
	battle_finished: Dictionary, root_seed: int
) -> Dictionary:
	_reset_factories()
	var root_rng = ScriptedSeedRNGScript.new([root_seed])
	var generator = _new_generator(root_rng)
	var result = generator.generate_for_battle_finished(battle_finished)
	if result == null:
		return {"error": generator.get_last_error()}
	var snapshot: Dictionary = result.to_dictionary()
	snapshot["_observed_root_seed_calls"] = root_rng.call_count
	return snapshot


func _generate_event_stream(root_seed: int) -> Array[Dictionary]:
	_reset_factories()
	var generator = _new_generator(GameRNGScript.new(root_seed))
	var results: Array[Dictionary] = []
	var stages := [1, 9, 10, 1]
	for index in range(stages.size()):
		var result = generator.generate_for_battle_finished(
			_battle_event(index + 1, index + 1, stages[index], "victory")
		)
		if result != null:
			results.append(result.to_dictionary())
	return results


func _without_instance_ids(result_dictionary: Dictionary) -> Dictionary:
	var normalized := result_dictionary.duplicate(true)
	for drop_value in normalized.get("drops", []):
		if typeof(drop_value) == TYPE_DICTIONARY:
			(drop_value as Dictionary).erase("instance_id")
	return normalized
