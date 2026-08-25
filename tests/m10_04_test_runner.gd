extends SceneTree

const BossPresentationSuiteScript = preload(
	"res://tests/test_m10_04_boss_presentation.gd"
)
const CombatLogFormatterSuiteScript = preload(
	"res://tests/test_combat_log_formatter.gd"
)
const MainUISuiteScript = preload("res://tests/test_main_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var suites: Array = []
	print("Moyu RPG M10-04 targeted presentation test run")
	for suite_script in [
		BossPresentationSuiteScript,
		CombatLogFormatterSuiteScript,
	]:
		var suite = suite_script.new()
		suite.run()
		suites.append(suite)

	var main_ui = MainUISuiteScript.new()
	main_ui.run()
	await main_ui.test_m10_04_boss_projection_layout_fits_supported_viewports()
	suites.append(main_ui)

	var total_assertions := 0
	var total_failures := 0
	for suite in suites:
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
		% [suites.size(), total_assertions, total_failures]
	)
	quit(0 if total_failures == 0 else 1)
