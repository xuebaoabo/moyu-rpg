extends SceneTree

const SUITE_SCRIPTS := [
	preload("res://tests/test_save_v1.gd"),
	preload("res://tests/test_save_file_persistence.gd"),
	preload("res://tests/test_equipment_instance_serial.gd"),
	preload("res://tests/test_balance_repository.gd"),
	preload("res://tests/test_balance_validator.gd"),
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
	preload("res://tests/test_combat_engine.gd"),
	preload("res://tests/test_battle_session_controller.gd"),
	preload("res://tests/test_battle_session_determinism.gd"),
	preload("res://tests/test_battle_session_progression.gd"),
	preload("res://tests/test_battle_session_profession.gd"),
	preload("res://tests/test_battle_session_reward_integration.gd"),
	preload("res://tests/test_battle_session_breakthrough.gd"),
	preload("res://tests/test_combat_log_formatter.gd"),
	preload("res://tests/test_main_ui.gd"),
	preload("res://tests/test_debug_character_builder.gd"),
	preload("res://tests/test_batch_simulation_service.gd"),
	preload("res://tests/test_debug_panel.gd"),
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
	preload("res://tests/test_session_loot_bridge.gd"),
	preload("res://tests/test_equipment_inventory.gd"),
	preload("res://tests/test_equipment_manager.gd"),
	preload("res://tests/test_equipment_salvage_service.gd"),
	preload("res://tests/test_loot_inventory_collector.gd"),
	preload("res://tests/test_equipment_battle_isolation.gd"),
	preload("res://tests/test_equipment_stat_aggregator.gd"),
	preload("res://tests/test_equipment_stat_calculator.gd"),
	preload("res://tests/test_equipment_combat_effects.gd"),
	preload("res://tests/test_equipment_session_integration.gd"),
	preload("res://tests/test_equipment_comparison_service.gd"),
	preload("res://tests/test_main_loot_runtime.gd"),
	preload("res://tests/test_equipment_ui.gd"),
	preload("res://tests/test_equipment_loot_soak.gd"),
	preload("res://tests/test_m6_finalization.gd"),
]


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M0 through M6-07 Finalization test run")
	for suite_script in SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			total_failures += 1
			print("[FAIL] test suite script could not be instantiated: %s" % suite_script.resource_path)
			continue
		var suite = suite_script.new()
		suite.run()
		total_assertions += suite.assertion_count
		total_failures += suite.failures.size()
		if suite.failures.is_empty():
			print("[PASS] %s (%d assertions)" % [suite.suite_name(), suite.assertion_count])
		else:
			print("[FAIL] %s (%d failures)" % [suite.suite_name(), suite.failures.size()])
			for failure in suite.failures:
				print("  - %s" % failure)
	print(
		"Result: %d suites, %d assertions, %d failures"
		% [SUITE_SCRIPTS.size(), total_assertions, total_failures]
	)
	var exit_code := 0 if total_failures == 0 else 1
	quit(exit_code)
