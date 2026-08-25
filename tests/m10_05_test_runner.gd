extends SceneTree

const SUITE_SCRIPTS := [
	preload("res://tests/test_m10_05_final_validation.gd"),
	preload("res://tests/test_m10_01_boss_mechanic_data_contract.gd"),
	preload("res://tests/test_m10_02_timed_boss_mechanics.gd"),
	preload("res://tests/test_m10_03_reactive_protection_mechanics.gd"),
	preload("res://tests/test_m10_04_boss_presentation.gd"),
	preload("res://tests/test_combat_log_formatter.gd"),
	preload("res://tests/test_battle_session_progression.gd"),
	preload("res://tests/test_m8_02b_next_encounter_routing.gd"),
	preload("res://tests/test_save_v2.gd"),
	preload("res://tests/test_offline_service.gd"),
]


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M10-05 final validation test run")
	for suite_script in SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			total_failures += 1
			print("[FAIL] unable to instantiate: %s" % suite_script.resource_path)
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
	quit(0 if total_failures == 0 else 1)
