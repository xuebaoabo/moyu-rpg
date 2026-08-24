extends SceneTree

const ClientSettingsSuiteScript = preload(
	"res://tests/test_client_settings_service.gd"
)
const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M8-05 targeted test run")

	var client_settings_suite = ClientSettingsSuiteScript.new()
	client_settings_suite.run()
	total_assertions += client_settings_suite.assertion_count
	total_failures += client_settings_suite.failures.size()
	_print_suite_result(client_settings_suite)

	var main_suite = MainUISuiteScript.new()
	if main_suite.prepare_m8_client_settings_tests():
		main_suite.test_m8_client_settings_startup_and_fps_runtime()
		main_suite.test_m8_client_settings_f10_and_gameplay_isolation()
		main_suite.test_m8_client_settings_runtime_controls_and_save_failure()
	total_assertions += main_suite.assertion_count
	total_failures += main_suite.failures.size()
	_print_suite_result(main_suite)

	print(
		"Result: 2 suites, %d assertions, %d failures"
		% [total_assertions, total_failures]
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
