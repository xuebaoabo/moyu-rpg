extends SceneTree

const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("Moyu RPG Post-M8 UI hotfix targeted test run")
	var suite = MainUISuiteScript.new()
	if suite == null:
		print("[FAIL] test_main_ui (unable to instantiate suite)")
		print("Result: 1 suite, 0 assertions, 1 failure")
		quit(1)
		return
	if suite.prepare_post_m8_layout_hotfix_tests():
		suite.test_post_m8_layout_scene_contract_is_compact_and_expandable()
		suite.test_post_m8_project_stretch_contract_uses_expand()
		await suite.test_post_m8_long_player_text_scrolls_inside_1280x720()
		await suite.test_post_m8_long_stats_text_scrolls_inside_1280x720()
		await suite.test_post_m8_normal_layout_fits_formal_1280x720()
		await suite.test_post_m8_office_layout_fits_formal_1280x720()
		await suite.test_post_m8_farming_hint_dynamic_geometry_fits_1280x720()
		await suite.test_post_m8_profession_hint_dynamic_geometry_fits_1280x720()
		await suite.test_post_m8_bottleneck_hint_dynamic_geometry_fits_1280x720()
		await suite.test_post_m8_normal_static_major_event_geometry_fits_1280x720()
		await suite.test_post_m8_runtime_error_dynamic_geometry_fits_1280x720()
		await suite.test_post_m8_taller_viewports_expand_content_and_combat_log()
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
