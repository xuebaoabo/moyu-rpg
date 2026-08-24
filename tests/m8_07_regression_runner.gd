extends SceneTree

const SUITE_SCRIPTS: Array[Script] = [
	preload("res://tests/test_reward_models.gd"),
	preload("res://tests/test_battle_reward_resolver.gd"),
	preload("res://tests/test_character_progression_service.gd"),
	preload("res://tests/test_profession_progression_service.gd"),
	preload("res://tests/test_resource_wallet.gd"),
	preload("res://tests/test_battle_reward_settlement_service.gd"),
	preload("res://tests/test_character_state.gd"),
	preload("res://tests/test_stat_calculator.gd"),
	preload("res://tests/test_progression_math.gd"),
	preload("res://tests/test_realm_layer_resolver.gd"),
	preload("res://tests/test_feature_unlock_resolver.gd"),
	preload("res://tests/test_breakthrough_service.gd"),
	preload("res://tests/test_combat_math.gd"),
	preload("res://tests/test_game_rng.gd"),
	preload("res://tests/test_stage_repository.gd"),
	preload("res://tests/test_enemy_factory.gd"),
	preload("res://tests/test_skill_repository.gd"),
	preload("res://tests/test_battle_session_controller.gd"),
	preload("res://tests/test_battle_session_progression.gd"),
	preload("res://tests/test_battle_session_profession.gd"),
	preload("res://tests/test_combat_log_formatter.gd"),
	preload("res://tests/test_main_ui.gd"),
	preload("res://tests/test_debug_character_builder.gd"),
	preload("res://tests/test_debug_equipment_service.gd"),
	preload("res://tests/test_equipment_models.gd"),
	preload("res://tests/test_slot_enhancement_math.gd"),
	preload("res://tests/test_slot_enhancement_state.gd"),
	preload("res://tests/test_slot_enhancement_service.gd"),
	preload("res://tests/test_auto_salvage_settings.gd"),
	preload("res://tests/test_safe_common_auto_salvage_policy.gd"),
	preload("res://tests/test_auto_salvage_service.gd"),
	preload("res://tests/test_auto_salvage_pipeline.gd"),
	preload("res://tests/test_equipment_generator.gd"),
	preload("res://tests/test_loot_generator.gd"),
	preload("res://tests/test_equipment_inventory.gd"),
	preload("res://tests/test_equipment_manager.gd"),
	preload("res://tests/test_equipment_salvage_service.gd"),
	preload("res://tests/test_loot_inventory_collector.gd"),
	preload("res://tests/test_equipment_battle_isolation.gd"),
	preload("res://tests/test_equipment_stat_aggregator.gd"),
	preload("res://tests/test_equipment_stat_calculator.gd"),
	preload("res://tests/test_equipment_combat_effects.gd"),
	preload("res://tests/test_equipment_comparison_service.gd"),
	preload("res://tests/test_equipment_ui.gd"),
	preload("res://tests/test_battle_session_reward_integration.gd"),
	preload("res://tests/test_battle_session_breakthrough.gd"),
	preload("res://tests/test_session_loot_bridge.gd"),
	preload("res://tests/test_equipment_session_integration.gd"),
	preload("res://tests/test_main_loot_runtime.gd"),
]


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var total_assertions := 0
	var all_failures: Array[String] = []
	for suite_script in SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			all_failures.append(
				"Unable to instantiate suite: %s" % suite_script.resource_path
			)
			continue
		var suite = suite_script.new()
		if suite == null:
			all_failures.append(
				"Unable to instantiate suite: %s" % suite_script.resource_path
			)
			continue
		suite.run()
		total_assertions += int(suite.assertion_count)
		for failure_value in suite.failures:
			all_failures.append(
				"%s: %s" % [suite_script.resource_path, String(failure_value)]
			)

	print("M8 ordinary regression suites: %d" % SUITE_SCRIPTS.size())
	print("M8 ordinary regression assertions: %d" % total_assertions)
	print("M8 ordinary regression failures: %d" % all_failures.size())
	for failure in all_failures:
		push_error(failure)
	quit(0 if all_failures.is_empty() else 1)
