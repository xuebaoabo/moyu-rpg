extends SceneTree

const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("Moyu RPG M8-06A targeted test run")
	var suite = MainUISuiteScript.new()
	if suite.prepare_m8_office_ui_tests():
		suite.test_m8_office_scene_defaults_and_persisted_layout()
		suite.test_m8_office_controls_share_truth_and_preserve_gameplay()
		suite.test_m8_office_save_failure_feedback_is_nonfatal()
		suite.test_m8_office_runtime_summaries_are_formal_and_bounded()
		suite.test_m8_office_major_events_are_localized_and_runtime_only()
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
