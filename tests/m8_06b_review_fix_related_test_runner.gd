extends SceneTree

const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var suites: Array = []
	print("Moyu RPG M8-06B review-fix directly related regression run")

	var main_regression = MainUISuiteScript.new()
	main_regression.run()
	suites.append(main_regression)

	var m8_06a = MainUISuiteScript.new()
	if m8_06a.prepare_m8_office_ui_tests():
		m8_06a.test_m8_office_scene_defaults_and_persisted_layout()
		m8_06a.test_m8_office_controls_share_truth_and_preserve_gameplay()
		m8_06a.test_m8_office_save_failure_feedback_is_nonfatal()
		m8_06a.test_m8_office_runtime_summaries_are_formal_and_bounded()
		m8_06a.test_m8_office_major_events_are_localized_and_runtime_only()
	suites.append(m8_06a)

	var total_assertions := 0
	var total_failures := 0
	for suite in suites:
		total_assertions += suite.assertion_count
		total_failures += suite.failures.size()
		_print_suite_result(suite)
	print(
		"Result: %d suites, %d assertions, %d failures"
		% [suites.size(), total_assertions, total_failures]
	)
	quit(0 if total_failures == 0 else 1)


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
