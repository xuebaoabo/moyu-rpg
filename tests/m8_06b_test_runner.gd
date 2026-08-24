extends SceneTree

const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("Moyu RPG M8-06B targeted test run")
	var suite = MainUISuiteScript.new()
	if suite.prepare_m8_presentation_scheduler_tests():
		suite.test_m8_presentation_scheduler_intervals_and_gameplay_pipeline()
		suite.test_m8_presentation_major_event_bypass_and_breakthrough_schedule()
		suite.test_m8_static_major_event_surface_visibility_and_shared_truth()
		suite.test_m8_presentation_combat_log_freeze_and_resume()
		suite.test_m8_presentation_retained_equipment_uses_final_ownership()
		suite.test_m8_presentation_settings_reset_and_explicit_refresh()
	_print_suite_result(suite)
	print(
		"Result: 1 suite, %d assertions, %d failures"
		% [suite.assertion_count, suite.failures.size()]
	)
	quit(0 if suite.failures.is_empty() else 1)


func _print_suite_result(suite) -> void:
	if suite.failures.is_empty():
		print(
			"[PASS] %s (%d assertions)"
			% [suite.suite_name(), suite.assertion_count]
		)
		return
	print("[FAIL] %s (%d failures)" % [suite.suite_name(), suite.failures.size()])
	for failure in suite.failures:
		print("  - %s" % failure)
