extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")
const SaveV1FixtureScript = preload("res://tests/support/save_v1_fixture.gd")
const SaveV2FixtureScript = preload("res://tests/support/save_v2_fixture.gd")

var _path_serial: int = 0


func run() -> void:
	_test_primary_and_backup_version_dispatch()
	_test_migration_load_performs_no_file_writes()
	_test_first_later_save_writes_v3_and_preserves_raw_v1_backup()


func _test_primary_and_backup_version_dispatch() -> void:
	var fixture := _new_fixture("dispatch")
	if fixture.is_empty():
		return
	var paths: Dictionary = fixture["paths"]
	var environment: Dictionary = fixture["environment"]
	var service = environment["service"]
	var documents := _documents(environment)
	var v2: Dictionary = documents["v2"]
	var v1: Dictionary = documents["v1"]

	_write_text(paths["save_path"], JSON.stringify(v2))
	var v2_primary: Dictionary = service.load_data()
	assert_equal(v2_primary.get("status"), SaveServiceScript.STATUS_LOADED, "valid v2 primary loads")
	assert_equal(v2_primary.get("data", {}).get("save_version"), 3, "valid v2 primary migrates to v3")

	_write_text(paths["save_path"], JSON.stringify(v1))
	var v1_primary: Dictionary = service.load_data()
	assert_equal(v1_primary.get("status"), SaveServiceScript.STATUS_LOADED, "valid v1 primary loads")
	assert_equal(v1_primary.get("data", {}).get("save_version"), 3, "valid v1 primary migrates in memory")

	_write_text(paths["save_path"], "{invalid-primary")
	_write_text(paths["backup_path"], JSON.stringify(v2))
	var v2_backup: Dictionary = service.load_data()
	assert_equal(
		v2_backup.get("status"),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"invalid primary recovers valid v2 backup",
	)
	assert_equal(v2_backup.get("data", {}).get("save_version"), 3, "v2 backup migrates to v3")

	var invalid_v2 := v2.duplicate(true)
	invalid_v2["progression"]["online_activity_mode"] = "invalid"
	var invalid_v2_text := JSON.stringify(invalid_v2)
	var backup_v1_text := JSON.stringify(v1)
	_write_text(paths["save_path"], invalid_v2_text)
	_write_text(paths["backup_path"], backup_v1_text)
	var v1_backup: Dictionary = service.load_data()
	assert_equal(
		v1_backup.get("status"),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"invalid v2 primary recovers valid v1 backup",
	)
	assert_equal(v1_backup.get("data", {}).get("save_version"), 3, "v1 backup migrates to normalized v3")
	assert_equal(
		v1_backup.get("data", {}).get("progression", {}).get("selected_farming_stage_number"),
		0,
		"v1 backup recovery uses automatic farming selection",
	)
	assert_equal(_read_text(paths["save_path"]), invalid_v2_text, "backup recovery leaves invalid v2 primary unchanged")
	assert_equal(_read_text(paths["backup_path"]), backup_v1_text, "backup recovery leaves valid v1 backup unchanged")

	_write_text(paths["save_path"], "{invalid-primary")
	_write_text(paths["backup_path"], "{invalid-backup")
	var both_invalid: Dictionary = service.load_data()
	assert_false(both_invalid.get("success", true), "both invalid candidates fail Load")
	assert_equal(both_invalid.get("status"), SaveServiceScript.STATUS_FAILED, "double invalid status is explicit")
	_cleanup(paths)


func _test_migration_load_performs_no_file_writes() -> void:
	var fixture := _new_fixture("no_write")
	if fixture.is_empty():
		return
	var paths: Dictionary = fixture["paths"]
	var environment: Dictionary = fixture["environment"]
	var documents := _documents(environment)
	var primary_text := JSON.stringify(documents["v1"], "\t", false)
	var backup_text := "{preserved-invalid-backup"
	_write_text(paths["save_path"], primary_text)
	_write_text(paths["backup_path"], backup_text)
	var loaded: Dictionary = environment["service"].load_data()
	assert_true(loaded.get("success", false), "valid v1 migration Load succeeds")
	assert_equal(loaded.get("data", {}).get("save_version"), 3, "migration Load returns normalized v3")
	assert_equal(_read_text(paths["save_path"]), primary_text, "migration Load leaves primary bytes unchanged")
	assert_equal(_read_text(paths["backup_path"]), backup_text, "migration Load leaves backup bytes unchanged")
	assert_false(FileAccess.file_exists(paths["temporary_path"]), "migration Load creates no temporary file")
	_cleanup(paths)


func _test_first_later_save_writes_v3_and_preserves_raw_v1_backup() -> void:
	var fixture := _new_fixture("later_save")
	if fixture.is_empty():
		return
	var paths: Dictionary = fixture["paths"]
	var environment: Dictionary = fixture["environment"]
	var documents := _documents(environment)
	var primary_v1_text := JSON.stringify(documents["v1"], "\t", false)
	_write_text(paths["save_path"], primary_v1_text)
	var loaded: Dictionary = environment["service"].load_data()
	assert_true(loaded.get("success", false), "v1 loads before later formal Save")
	var restored: Dictionary = environment["service"].restore_data(
		loaded.get("data"), environment["runtime"]
	)
	assert_true(restored.get("success", false), "migrated v3 restores before later Save")
	assert_equal(_read_text(paths["save_path"]), primary_v1_text, "restore still does not rewrite v1 primary")
	var saved: Dictionary = environment["service"].save_runtime(
		environment["runtime"], 1700000100
	)
	assert_true(saved.get("success", false), saved.get("message", "later Save failed"))
	var primary_json: Variant = JSON.parse_string(_read_text(paths["save_path"]))
	assert_true(typeof(primary_json) == TYPE_DICTIONARY, "later primary is valid JSON")
	if typeof(primary_json) == TYPE_DICTIONARY:
		assert_equal(primary_json.get("save_version"), 3, "first later formal Save writes v3 primary")
	assert_equal(
		_read_text(paths["backup_path"]),
		primary_v1_text,
		"first later Save preserves previous valid v1 primary byte-for-byte as backup",
	)
	_cleanup(paths)


func _documents(environment: Dictionary) -> Dictionary:
	var build: Dictionary = environment["service"].build_save_data(
		environment["runtime"], 1700000000
	)
	assert_true(build.get("success", false), "persistence fixture builds v3")
	if not bool(build.get("success", false)):
		return {}
	var v3: Dictionary = build["data"]
	var v2 := SaveV2FixtureScript.from_v3(v3)
	return {
		"v2": v2.duplicate(true),
		"v1": SaveV1FixtureScript.from_v2(v2, 10),
	}


func _new_fixture(label: String) -> Dictionary:
	_path_serial += 1
	var suffix := "%s_%d_%d" % [label, Time.get_ticks_usec(), _path_serial]
	var test_directory := "res://.test_artifacts"
	var test_directory_absolute := ProjectSettings.globalize_path(test_directory)
	if not DirAccess.dir_exists_absolute(test_directory_absolute):
		DirAccess.make_dir_recursive_absolute(test_directory_absolute)
	var paths := {
		"save_path": test_directory + "/m8_01_%s_save.json" % suffix,
		"backup_path": test_directory + "/m8_01_%s_save.bak" % suffix,
		"temporary_path": test_directory + "/m8_01_%s_save.tmp" % suffix,
		"backup_temporary_path": test_directory + "/m8_01_%s_save.bak.tmp" % suffix,
	}
	_cleanup(paths)
	var environment := SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(environment.get("error", "missing"), "", "%s fixture initializes" % label)
	if not String(environment.get("error", "")).is_empty():
		_cleanup(paths)
		return {}
	return {"paths": paths, "environment": environment}


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "test can write '%s'" % path)
	if file == null:
		return
	file.store_string(text)
	file.close()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "test can read '%s'" % path)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		_remove(path)
		_remove(path + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
