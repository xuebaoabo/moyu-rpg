extends "res://tests/support/test_suite.gd"

const SaveServiceScript = preload("res://scripts/save/save_service.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const START_UNIX := 1900000000

var _main_scene: PackedScene
var _clock_unix: int = START_UNIX
var _path_serial: int = 0


func run() -> void:
	_main_scene = load(MAIN_SCENE_PATH)
	assert_true(_main_scene != null, "production Main scene loads headlessly")
	if _main_scene == null:
		return
	_test_no_save_exit_and_legal_save_offline_restart()


func _test_no_save_exit_and_legal_save_offline_restart() -> void:
	var paths := _new_paths()
	_clock_unix = START_UNIX
	var new_game = _new_main(paths)
	assert_true(new_game.is_runtime_ready(), "production no-save Main initializes")
	assert_equal(new_game.get_initialization_error(), "", "production balance and runtime initialize without error")
	assert_equal(new_game.get_startup_save_status(), SaveServiceScript.STATUS_NEW_GAME, "production no-save startup is a new game")
	assert_equal(new_game.get_startup_persistence_feedback(), "新游戏", "production new game displays startup feedback")
	assert_true(new_game.find_child("OfflineSummaryDialog", true, false) == null, "production new game has no Offline Summary")
	_free_main(new_game, true)
	assert_true(FileAccess.file_exists(paths["save_path"]), "normal production exit writes Save")

	_clock_unix = START_UNIX + 3600
	var restarted = _new_main(paths)
	assert_true(restarted.is_runtime_ready(), "production legal Save restarts")
	assert_equal(restarted.get_initialization_error(), "", "production Save startup has no initialization error")
	assert_equal(restarted.get_startup_save_status(), SaveServiceScript.STATUS_LOADED, "production primary Save loads")
	var offline_result: Dictionary = restarted.get_startup_offline_result()
	assert_true(offline_result.get("success", false), "production startup Offline completes")
	assert_equal(offline_result.get("settled_offline_seconds"), 3600, "production startup consumes elapsed Offline time")
	assert_equal(offline_result.get("farming_stage"), 0, "no-clear production smoke grants no unearned Stage farming")
	assert_equal(restarted.get_last_save_result().get("trigger"), "offline_settlement", "production Offline performs immediate Save")
	var dialog = restarted.find_child("OfflineSummaryDialog", true, false)
	assert_true(dialog != null and dialog.visible, "production Offline Summary is headless-safe and visible")
	assert_true(restarted.find_child("EquipmentPanel", true, false) != null, "production Equipment UI initializes beside Offline Summary")
	assert_equal(restarted.get_runtime_error(), "", "production Main has no runtime or persistence error")
	_free_main(restarted, true)
	var saved_document := _read_json(paths["save_path"])
	assert_equal(saved_document.get("saved_at_unix"), START_UNIX + 3600, "production exit preserves the consumed Save anchor")
	_cleanup(paths)


func _new_main(paths: Dictionary):
	var main = _main_scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = false
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_current_test_unix")
	assert_true(main.configure_for_testing(overrides), "production smoke accepts isolated persistence paths")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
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
		"save_path": "user://m7_04_smoke_%s_save.json" % suffix,
		"backup_path": "user://m7_04_smoke_%s_save.bak" % suffix,
		"temporary_path": "user://m7_04_smoke_%s_save.tmp" % suffix,
		"backup_temporary_path": "user://m7_04_smoke_%s_save.bak.tmp" % suffix,
	}
	_cleanup(paths)
	return paths


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "production smoke Save is readable")
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	assert_true(typeof(parsed) == TYPE_DICTIONARY, "production smoke Save is JSON")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		_remove(String(path_value))
		_remove(String(path_value) + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
