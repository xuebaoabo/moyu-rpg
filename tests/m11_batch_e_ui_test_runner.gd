extends SceneTree

const SUITE_SCRIPT = preload("res://tests/test_m11_batch_e_ui.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var suite = SUITE_SCRIPT.new()
	await suite.run()
	if suite.failures.is_empty():
		print("[PASS] %s (%d assertions)" % [suite.suite_name(), suite.assertion_count])
	else:
		print("[FAIL] %s (%d failures)" % [suite.suite_name(), suite.failures.size()])
		for failure in suite.failures:
			print("  - %s" % failure)
	quit(0 if suite.failures.is_empty() else 1)
