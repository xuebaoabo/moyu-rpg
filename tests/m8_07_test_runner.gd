extends SceneTree

const SUITE_SCRIPTS: Array[Script] = [
	preload("res://tests/test_save_v2.gd"),
	preload("res://tests/test_save_v1_to_v2_migration.gd"),
	preload("res://tests/test_save_v2_persistence.gd"),
	preload("res://tests/test_save_v2_restore_transaction.gd"),
	preload("res://tests/test_m8_02a_farming_routing_requests.gd"),
	preload("res://tests/test_m8_02b_next_encounter_routing.gd"),
	preload("res://tests/test_m8_03_offline_farming_selection.gd"),
	preload("res://tests/test_offline_service.gd"),
	preload("res://tests/test_main_offline_integration.gd"),
	preload("res://tests/test_main_save_integration.gd"),
	preload("res://tests/test_client_settings_service.gd"),
	preload("res://tests/test_battle_session_determinism.gd"),
	preload("res://tests/test_m8_07_finalization.gd"),
]


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var total_assertions := 0
	var all_failures: Array[String] = []
	for suite_script in SUITE_SCRIPTS:
		if not suite_script.can_instantiate():
			all_failures.append(
				"Unable to instantiate suite: %s" % suite_script.resource_path
			)
			continue
		var suite = suite_script.new()
		if suite == null:
			all_failures.append(
				"Unable to instantiate suite: %s" % suite_script.resource_path
			)
			continue
		suite.run()
		total_assertions += int(suite.assertion_count)
		for failure_value in suite.failures:
			all_failures.append(
				"%s: %s" % [suite_script.resource_path, String(failure_value)]
			)

	print("M8 final acceptance suites: %d" % SUITE_SCRIPTS.size())
	print("M8 final acceptance assertions: %d" % total_assertions)
	print("M8 final acceptance failures: %d" % all_failures.size())
	for failure in all_failures:
		push_error(failure)
	quit(0 if all_failures.is_empty() else 1)
