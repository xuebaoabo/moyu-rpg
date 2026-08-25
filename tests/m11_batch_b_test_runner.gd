extends SceneTree

const SUITE_SCRIPTS := [
	preload("res://tests/test_m11_batch_b_cultivation.gd"),
	preload("res://tests/test_m11_batch_b_battle_offline.gd"),
	preload("res://tests/test_m11_batch_b_save_roundtrip.gd"),
	preload("res://tests/test_m11_batch_b_main_startup.gd"),
	preload("res://tests/test_main_offline_integration.gd"),
	preload("res://tests/test_offline_summary_ui.gd"),
	preload("res://tests/test_stat_calculator.gd"),
	preload("res://tests/test_battle_reward_resolver.gd"),
	preload("res://tests/test_battle_reward_settlement_service.gd"),
	preload("res://tests/test_battle_session_controller.gd"),
	preload("res://tests/test_offline_service.gd"),
	preload("res://tests/test_equipment_stat_calculator.gd"),
	preload("res://tests/test_equipment_comparison_service.gd"),
	preload("res://tests/test_equipment_evaluation_service.gd"),
	preload("res://tests/test_main_save_integration.gd"),
	preload("res://tests/test_m11_save_v3.gd"),
	preload("res://tests/test_m11_save_v3_rollback.gd"),
]


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M11 Batch B targeted test run")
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
	print("Result: %d suites, %d assertions, %d failures" % [SUITE_SCRIPTS.size(), total_assertions, total_failures])
	quit(0 if total_failures == 0 else 1)
