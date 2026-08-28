extends SceneTree

const UI_SUITE_SCRIPT = preload("res://tests/test_m11_batch_e_ui.gd")
const RELATED_SUITE_SCRIPTS := [
	preload("res://tests/test_m11_batch_b_main_startup.gd"),
	preload("res://tests/test_m11_save_v3.gd"),
	preload("res://tests/test_main_offline_integration.gd"),
	preload("res://tests/test_m11_batch_c_integration.gd"),
	preload("res://tests/test_legendary_rule_combat_runtime.gd"),
	preload("res://tests/test_equipment_decision_ui.gd"),
	preload("res://tests/test_m11_equipment_rule_ownership.gd"),
]


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var total_assertions := 0
	var total_failures := 0
	print("Moyu RPG M11 Batch E targeted test run")
	var ui_suite = UI_SUITE_SCRIPT.new()
	await ui_suite.run()
	total_assertions += ui_suite.assertion_count
	total_failures += ui_suite.failures.size()
	_print_suite_result(ui_suite)
	for suite_script in RELATED_SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			total_failures += 1
			print("[FAIL] cannot instantiate: %s" % suite_script.resource_path)
			continue
		var suite = suite_script.new()
		suite.run()
		total_assertions += suite.assertion_count
		total_failures += suite.failures.size()
		_print_suite_result(suite)
	print(
		"Result: %d suites, %d assertions, %d failures"
		% [RELATED_SUITE_SCRIPTS.size() + 1, total_assertions, total_failures]
	)
	quit(0 if total_failures == 0 else 1)


func _print_suite_result(suite) -> void:
	if suite.failures.is_empty():
		print("[PASS] %s (%d assertions)" % [suite.suite_name(), suite.assertion_count])
		return
	print("[FAIL] %s (%d failures)" % [suite.suite_name(), suite.failures.size()])
	for failure in suite.failures:
		print("  - %s" % failure)
