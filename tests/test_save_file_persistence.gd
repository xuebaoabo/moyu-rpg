extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")

var _paths: Dictionary = {}


func run() -> void:
	var suffix := str(Time.get_ticks_usec())
	_paths = {
		"save_path": "res://.test_artifacts/m7_01_%s_save.json" % suffix,
		"backup_path": "res://.test_artifacts/m7_01_%s_save.bak" % suffix,
		"temporary_path": "res://.test_artifacts/m7_01_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.test_artifacts/m7_01_%s_save.bak.tmp" % suffix,
	}
	_cleanup()
	var environment := SaveRuntimeFactoryScript.new().create(true, _paths)
	assert_equal(environment.get("error", "missing"), "", "file persistence fixture initializes")
	if not String(environment.get("error", "")).is_empty():
		_cleanup()
		return
	var service = environment["service"]
	var runtime: Dictionary = environment["runtime"]

	var first_save: Dictionary = service.save_runtime(runtime, 1000)
	assert_true(first_save.get("success", false), first_save.get("message", "first save failed"))
	assert_true(FileAccess.file_exists(_paths["save_path"]), "first Save creates save.json")
	assert_false(FileAccess.file_exists(_paths["backup_path"]), "first Save has no previous file to back up")
	assert_false(FileAccess.file_exists(_paths["temporary_path"]), "successful Save consumes its temporary file")

	assert_true(runtime["wallet"].add_gold(100), "fixture Wallet mutates before second Save")
	var second_save: Dictionary = service.save_runtime(runtime, 2000)
	assert_true(second_save.get("success", false), second_save.get("message", "second save failed"))
	assert_true(FileAccess.file_exists(_paths["backup_path"]), "second Save preserves previous valid save.bak")
	var primary_load: Dictionary = service.load_data()
	assert_equal(primary_load.get("status"), SaveServiceScript.STATUS_LOADED, "valid primary loads first")
	assert_equal(primary_load.get("data", {}).get("saved_at_unix"), 2000, "primary contains newest time anchor")
	var primary_absolute := ProjectSettings.globalize_path(_paths["save_path"])
	assert_equal(
		DirAccess.rename_absolute(primary_absolute, primary_absolute + ".replace_old"),
		OK,
		"test simulates interruption after moving the previous primary",
	)
	var interrupted_recovery: Dictionary = service.load_data()
	assert_equal(
		interrupted_recovery.get("status"),
		SaveServiceScript.STATUS_LOADED,
		"Load repairs an interrupted safe replacement before checking for new game",
	)
	assert_equal(
		interrupted_recovery.get("data", {}).get("saved_at_unix"),
		2000,
		"interrupted replacement recovery preserves the complete previous primary",
	)

	_write_text(_paths["save_path"], "{corrupt")
	var recovered: Dictionary = service.load_data()
	assert_true(recovered.get("success", false), "corrupt primary falls back to valid backup")
	assert_equal(
		recovered.get("status"),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"backup recovery has an explicit status",
	)
	assert_true(recovered.get("recovered_from_backup", false), "backup recovery flag is explicit")
	assert_equal(recovered.get("data", {}).get("saved_at_unix"), 1000, "backup retains previous valid anchor")

	assert_true(runtime["wallet"].add_gold(100), "runtime mutates before replacing corrupt primary")
	var third_save: Dictionary = service.save_runtime(runtime, 3000)
	assert_true(third_save.get("success", false), "new valid Save replaces corrupt primary")
	_write_text(_paths["save_path"], "{corrupt-again")
	var preserved_backup: Dictionary = service.load_data()
	assert_equal(
		preserved_backup.get("data", {}).get("saved_at_unix"),
		1000,
		"saving over an invalid primary does not overwrite the last valid backup",
	)

	var valid_backup_text := _read_text(_paths["backup_path"])
	var incomplete_primary: Dictionary = preserved_backup["data"].duplicate(true)
	incomplete_primary.erase("wallet")
	_write_text(_paths["save_path"], JSON.stringify(incomplete_primary))
	var incomplete_recovery: Dictionary = service.load_data()
	assert_equal(
		incomplete_recovery.get("status"),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"incomplete primary also falls back to backup",
	)
	var unsupported_primary: Dictionary = preserved_backup["data"].duplicate(true)
	unsupported_primary["save_version"] = 4
	_write_text(_paths["save_path"], JSON.stringify(unsupported_primary))
	var unsupported_recovery: Dictionary = service.load_data()
	assert_equal(
		unsupported_recovery.get("status"),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"unsupported primary version falls back to supported backup",
	)

	_write_text(_paths["backup_path"], "{also-corrupt")
	_write_text(_paths["save_path"], "{corrupt")
	var both_failed: Dictionary = service.load_data()
	assert_false(both_failed.get("success", true), "two unusable files return Load failure")
	assert_equal(both_failed.get("status"), SaveServiceScript.STATUS_FAILED, "double corruption status is explicit")
	assert_true(both_failed.has("primary_error"), "double corruption reports primary failure")
	assert_true(both_failed.has("backup_error"), "double corruption reports backup failure")

	_write_text(_paths["backup_path"], valid_backup_text)
	_remove(_paths["save_path"])
	var missing_primary: Dictionary = service.load_data()
	assert_equal(
		missing_primary.get("status"),
		SaveServiceScript.STATUS_NEW_GAME,
		"missing primary is a new-game result even if a stale backup exists",
	)
	_cleanup()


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


func _cleanup() -> void:
	for path in _paths.values():
		_remove(String(path))
		_remove(String(path) + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
