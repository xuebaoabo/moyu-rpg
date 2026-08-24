extends SceneTree

const SUITE_SCRIPTS := [
	preload("res://tests/test_main_ui.gd"),
]


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M8-04 targeted test run")
	for suite_script in SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			total_failures += 1
			print(
				"[FAIL] test suite script could not be instantiated: %s"
				% suite_script.resource_path
			)
			continue
		var suite = suite_script.new()
		if suite.prepare_m8_farming_ui_tests():
			suite.test_m8_farming_scene_and_new_game()
			suite.test_m8_farming_targets_and_filtered_options()
			suite.test_m8_farming_requests_use_session_api_and_preserve_combat()
			suite.test_m8_farming_feedback_lifecycle()
			suite.test_m8_farming_defeat_hint_and_progression_complete()
		total_assertions += suite.assertion_count
		total_failures += suite.failures.size()
		if suite.failures.is_empty():
			print(
				"[PASS] %s (%d assertions)"
				% [suite.suite_name(), suite.assertion_count]
			)
		else:
			print(
				"[FAIL] %s (%d failures)"
				% [suite.suite_name(), suite.failures.size()]
			)
			for failure in suite.failures:
				print("  - %s" % failure)
	print(
		"Result: %d suites, %d assertions, %d failures"
		% [SUITE_SCRIPTS.size(), total_assertions, total_failures]
	)
	quit(0 if total_failures == 0 else 1)
