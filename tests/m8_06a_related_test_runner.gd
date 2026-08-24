extends SceneTree

const ClientSettingsSuiteScript = preload(
	"res://tests/test_client_settings_service.gd"
)
const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var suites: Array = []
	print("Moyu RPG M8-06A related regression run")

	var main_regression = MainUISuiteScript.new()
	main_regression.run()
	suites.append(main_regression)

	var client_settings = ClientSettingsSuiteScript.new()
	client_settings.run()
	suites.append(client_settings)

	var m8_05_main = MainUISuiteScript.new()
	if m8_05_main.prepare_m8_client_settings_tests():
		m8_05_main.test_m8_client_settings_startup_and_fps_runtime()
		m8_05_main.test_m8_client_settings_f10_and_gameplay_isolation()
		m8_05_main.test_m8_client_settings_runtime_controls_and_save_failure()
	suites.append(m8_05_main)

	var m8_04_farming = MainUISuiteScript.new()
	if m8_04_farming.prepare_m8_farming_ui_tests():
		m8_04_farming.test_m8_farming_scene_and_new_game()
		m8_04_farming.test_m8_farming_targets_and_filtered_options()
		m8_04_farming.test_m8_farming_requests_use_session_api_and_preserve_combat()
		m8_04_farming.test_m8_farming_feedback_lifecycle()
		m8_04_farming.test_m8_farming_defeat_hint_and_progression_complete()
	suites.append(m8_04_farming)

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
