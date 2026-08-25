extends "res://tests/support/test_suite.gd"

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const START_UNIX := 1900000000

var _clock_unix := START_UNIX
var _serial := 0


func run() -> void:
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	assert_true(scene != null, "production Main scene loads for Batch B startup smoke")
	if scene == null:
		return
	var paths := _new_paths()
	var phase_one = _new_main(scene, paths)
	assert_true(phase_one.is_runtime_ready(), "new-game production Main initializes: %s" % phase_one.get_initialization_error())
	if not phase_one.is_runtime_ready():
		_cleanup(paths)
		return
	assert_true(
		phase_one.call("_save_runtime_now", "batch_b_fixture", START_UNIX),
		"phase one establishes isolated Save anchor: %s" % phase_one.get_last_save_result(),
	)
	_remove_main(phase_one)

	_clock_unix = START_UNIX + 3600
	var phase_two = _new_main(scene, paths)
	assert_true(phase_two.is_runtime_ready(), "positive-Offline production Main initializes: %s" % phase_two.get_initialization_error())
	if not phase_two.is_runtime_ready():
		_cleanup(paths)
		return
	var character = phase_two.get("_character_state")
	var cultivation_state = phase_two.get("_cultivation_state")
	var wallet = phase_two.get("_resource_wallet")
	assert_equal(phase_two.get_startup_offline_result()["settled_offline_seconds"], 3600, "phase two consumes the single configured Offline elapsed")
	assert_equal(character.cultivation, 600, "no-farming-stage Offline still settles one hour cultivation")
	assert_equal(cultivation_state.to_dictionary()["techniques"]["body_tempering_art"]["insight"], 375, "same Offline elapsed settles insight once")
	assert_equal(wallet.get_material("spirit_gathering_herb"), 2, "same Offline elapsed settles garden cycles once")
	var phase_two_snapshot := {
		"character": character.to_dictionary(),
		"cultivation": cultivation_state.to_dictionary(),
		"wallet": wallet.to_dictionary(),
	}
	_remove_main(phase_two)

	var phase_three = _new_main(scene, paths)
	assert_true(phase_three.is_runtime_ready(), "post-immediate-save restart initializes: %s" % phase_three.get_initialization_error())
	if phase_three.is_runtime_ready():
		assert_equal(
			{
				"character": phase_three.get("_character_state").to_dictionary(),
				"cultivation": phase_three.get("_cultivation_state").to_dictionary(),
				"wallet": phase_three.get("_resource_wallet").to_dictionary(),
			},
			phase_two_snapshot,
			"positive Offline immediate Save prevents duplicate cave elapsed on restart",
		)
	_remove_main(phase_three)
	_cleanup(paths)
	_test_production_debug_cultivation_bridge(scene)


func _test_production_debug_cultivation_bridge(scene: PackedScene) -> void:
	var paths := _new_paths()
	var main = _new_main(scene, paths, true)
	assert_true(main.is_runtime_ready(), "debug-enabled production Main initializes")
	var panel = main.get("_debug_panel")
	assert_true(panel != null, "production Main creates its configured DebugPanel")
	if panel == null:
		_remove_main(main)
		_cleanup(paths)
		return
	assert_true(panel.is_runtime_ready(), "production DebugPanel dependencies initialize")
	assert_true(panel.is_debug_cultivation_available(), "production DebugPanel exposes the M11 Batch B bridge")
	assert_equal(main.get("_cultivation_state").to_dictionary()["selected_path_id"], "body_tempering", "debug bridge starts from formal path state")
	main.set("_save_dirty", false)
	(panel.get_node("%M11CommandEdit") as LineEdit).text = "path dao_comprehension"
	(panel.get_node("%M11ExecuteButton") as Button).emit_signal("pressed")
	assert_equal(main.get("_cultivation_state").to_dictionary()["selected_path_id"], "dao_comprehension", "DebugPanel command invokes production path action")
	assert_true(main.is_save_dirty(), "accepted DebugPanel gameplay mutation uses Main save-dirty semantics")
	assert_contains(panel.get_node("%M11CultivationStateText").text, "dao_comprehension", "DebugPanel refreshes the formal cultivation snapshot")
	_remove_main(main)
	_cleanup(paths)


func _new_main(
	scene: PackedScene, paths: Dictionary, debug_tools_enabled: bool = false
):
	var main = scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = debug_tools_enabled
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_current_unix")
	assert_true(main.configure_for_testing(overrides), "production Main accepts isolated Batch B paths")
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	main.set_process(false)
	return main


func _remove_main(main) -> void:
	if main == null:
		return
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _current_unix() -> int:
	return _clock_unix


func _new_paths() -> Dictionary:
	_serial += 1
	var suffix := "%d_%d" % [Time.get_ticks_usec(), _serial]
	var paths := {
		"save_path": "user://m11_b_%s_save.json" % suffix,
		"backup_path": "user://m11_b_%s_save.bak" % suffix,
		"temporary_path": "user://m11_b_%s_save.tmp" % suffix,
		"backup_temporary_path": "user://m11_b_%s_save.bak.tmp" % suffix,
		"client_settings_path": "user://m11_b_%s_settings.cfg" % suffix,
	}
	_cleanup(paths)
	return paths


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		var old_path := path + ".replace_old"
		if FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(old_path))
