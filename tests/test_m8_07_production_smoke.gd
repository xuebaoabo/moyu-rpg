extends SceneTree

const SaveServiceScript = preload("res://scripts/save/save_service.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const START_UNIX := 1900000000

var _assertion_count: int = 0
var _failures: Array[String] = []
var _clock_unix: int = START_UNIX
var _path_serial: int = 0


func _initialize() -> void:
	call_deferred("_run_smoke")


func _run_smoke() -> void:
	var original_max_fps := Engine.max_fps
	var paths := _new_paths()
	var main_scene: PackedScene = load(MAIN_SCENE_PATH)
	_assert_true(main_scene != null, "Production Main scene loads headlessly")
	if main_scene != null:
		_run_default_and_restart_phases(main_scene, paths)
	Engine.max_fps = original_max_fps
	_cleanup(paths)
	print("M8 Production Main smoke assertions: %d" % _assertion_count)
	print("M8 Production Main smoke failures: %d" % _failures.size())
	for failure in _failures:
		push_error(failure)
	print(
		"M8 Production Main final smoke: %s"
		% ("PASS" if _failures.is_empty() else "FAIL")
	)
	quit(0 if _failures.is_empty() else 1)


func _run_default_and_restart_phases(main_scene: PackedScene, paths: Dictionary) -> void:
	_clock_unix = START_UNIX
	var phase_one = _new_main(main_scene, paths)
	if phase_one == null:
		return
	_assert_true(phase_one.is_runtime_ready(), "Phase 1 Production Main runtime is ready")
	_assert_equal(phase_one.get_initialization_error(), "", "Phase 1 has no initialization error")
	_assert_equal(
		phase_one.get_startup_save_status(),
		SaveServiceScript.STATUS_NEW_GAME,
		"Phase 1 starts as an isolated new game",
	)
	_assert_equal(
		phase_one.get_client_settings_snapshot(),
		{
			"office_mode_enabled": false,
			"target_presentation_fps": 60,
			"static_presentation_enabled": false,
		},
		"Phase 1 uses complete Client Settings defaults",
	)
	var phase_one_content = phase_one.find_child("Content", true, false)
	_assert_true(phase_one_content != null, "Phase 1 finds Normal Content")
	_assert_true(
		phase_one_content != null and phase_one_content.visible,
		"Phase 1 shows Normal Content",
	)
	_assert_false(phase_one.get_node("%OfficePanel").visible, "Phase 1 hides OfficePanel")
	_assert_true(phase_one.get_node("%PresentationPanel").visible, "Phase 1 shows PresentationPanel")
	_assert_equal(phase_one.get_runtime_error(), "", "Phase 1 has no runtime error")
	var gameplay_dirty_before: bool = phase_one.is_save_dirty()
	_assert_true(
		bool(phase_one.set_office_mode_enabled(true).get("accepted", false)),
		"Phase 1 accepts Office mode",
	)
	_assert_true(
		bool(phase_one.set_target_presentation_fps(10).get("accepted", false)),
		"Phase 1 accepts 10 FPS",
	)
	_assert_true(
		bool(phase_one.set_static_presentation_enabled(true).get("accepted", false)),
		"Phase 1 accepts Static Presentation",
	)
	_assert_equal(
		phase_one.get_client_settings_snapshot(),
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 10,
			"static_presentation_enabled": true,
		},
		"Phase 1 applies the complete runtime presentation snapshot",
	)
	_assert_true(phase_one.get_node("%OfficePanel").visible, "Phase 1 immediately shows OfficePanel")
	_assert_true(
		phase_one_content != null and not phase_one_content.visible,
		"Phase 1 immediately hides Normal Content",
	)
	_assert_equal(Engine.max_fps, 10, "Phase 1 production adapter writes Engine.max_fps")
	_assert_true(phase_one.is_runtime_ready(), "Phase 1 gameplay remains ready after presentation changes")
	_assert_equal(
		phase_one.is_save_dirty(),
		gameplay_dirty_before,
		"Phase 1 presentation changes do not dirty gameplay Save",
	)
	_assert_true(FileAccess.file_exists(paths["client_settings_path"]), "Phase 1 writes only isolated Client Settings")
	_free_main(phase_one, true)
	_assert_true(FileAccess.file_exists(paths["save_path"]), "Phase 1 normal exit establishes gameplay Save")

	_clock_unix = START_UNIX
	var phase_two = _new_main(main_scene, paths)
	if phase_two == null:
		return
	_assert_true(phase_two.is_runtime_ready(), "Phase 2 Production Main runtime is ready")
	_assert_equal(phase_two.get_initialization_error(), "", "Phase 2 has no initialization error")
	_assert_equal(
		phase_two.get_startup_save_status(),
		SaveServiceScript.STATUS_LOADED,
		"Phase 2 loads the isolated gameplay Save",
	)
	_assert_equal(
		phase_two.get_client_settings_snapshot(),
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 10,
			"static_presentation_enabled": true,
		},
		"Phase 2 loads the isolated Client Settings",
	)
	_assert_equal(Engine.max_fps, 10, "Phase 2 reapplies 10 FPS through the production adapter")
	_assert_true(phase_two.get_node("%OfficePanel").visible, "Phase 2 restores Office layout")
	var phase_two_content = phase_two.find_child("Content", true, false)
	_assert_true(phase_two_content != null, "Phase 2 finds Normal Content")
	_assert_true(
		phase_two_content != null and not phase_two_content.visible,
		"Phase 2 keeps Normal Content hidden",
	)
	_assert_equal(phase_two.get_runtime_error(), "", "Phase 2 has no runtime error")

	var controller = phase_two.get("_session_controller")
	var session_before: Dictionary = controller.get_state()
	phase_two.get_node("%StartButton").emit_signal("pressed")
	phase_two._process(0.5)
	var session_after: Dictionary = controller.get_state()
	_assert_true(
		float(session_after.get("session_time", 0.0))
		> float(session_before.get("session_time", 0.0)),
		"Office plus Static Production Main continues bounded Session gameplay",
	)
	_assert_true(
		int(session_after.get("battle_serial", 0)) >= 1,
		"Office plus Static Production Main starts a real encounter",
	)
	_assert_equal(phase_two.get_runtime_error(), "", "bounded Office plus Static flow has no runtime error")
	_free_main(phase_two, true)


func _new_main(main_scene: PackedScene, paths: Dictionary):
	var main = main_scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = false
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_current_test_unix")
	_assert_true(
		main.configure_for_testing(overrides),
		"Production smoke accepts isolated Save and Client Settings paths",
	)
	root.add_child(main)
	main.set_process(false)
	return main


func _free_main(main, save_on_exit: bool) -> void:
	if not save_on_exit:
		main.set("_persistence_enabled", false)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _current_test_unix() -> int:
	return _clock_unix


func _new_paths() -> Dictionary:
	_path_serial += 1
	var suffix := "%d_%d" % [Time.get_ticks_usec(), _path_serial]
	var paths := {
		"save_path": "user://m8_07_smoke_%s_save.json" % suffix,
		"backup_path": "user://m8_07_smoke_%s_save.bak" % suffix,
		"temporary_path": "user://m8_07_smoke_%s_save.tmp" % suffix,
		"backup_temporary_path": "user://m8_07_smoke_%s_save.bak.tmp" % suffix,
		"client_settings_path": "user://m8_07_smoke_%s_settings.cfg" % suffix,
	}
	_cleanup(paths)
	return paths


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		_remove(String(path_value))
		_remove(String(path_value) + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _assert_true(value: bool, message: String) -> void:
	_assertion_count += 1
	if not value:
		_failures.append(message)


func _assert_false(value: bool, message: String) -> void:
	_assertion_count += 1
	if value:
		_failures.append(message)


func _assert_equal(actual: Variant, expected: Variant, message: String) -> void:
	_assertion_count += 1
	if actual != expected:
		_failures.append("%s (expected=%s, actual=%s)" % [message, expected, actual])
