extends "res://tests/support/test_suite.gd"

const ClientSettingsServiceScript = preload(
	"res://scripts/presentation/client_settings_service.gd"
)

var _artifact_directory: String = ""
var _created_files: Array[String] = []


func run() -> void:
	_artifact_directory = (
		"res://.test_artifacts/m8_05_client_settings_%s"
		% str(Time.get_ticks_usec())
	)
	var directory_error := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(_artifact_directory)
	)
	assert_equal(directory_error, OK, "Client Settings artifact directory is available")
	if directory_error != OK:
		return
	_test_missing_file_uses_defaults_without_writing()
	_test_valid_file_loads_complete_group()
	_test_invalid_group_falls_back_as_a_whole()
	_test_unknown_keys_are_ignored()
	_test_explicit_changes_save_and_reload()
	_test_invalid_fps_request_changes_nothing()
	_test_save_failure_is_non_fatal_and_runtime_only()
	_cleanup_artifacts()


func _test_missing_file_uses_defaults_without_writing() -> void:
	var settings_path := _path("missing_settings.cfg")
	var gameplay_path := _path("missing_gameplay_save.json")
	_write_raw(gameplay_path, "gameplay-sentinel")
	var service = ClientSettingsServiceScript.new(settings_path)
	var result: Dictionary = service.load()
	assert_true(bool(result.get("success", false)), "missing settings file is legal")
	assert_equal(result.get("status", ""), "defaults_missing", "missing file reports defaults")
	assert_equal(service.snapshot(), ClientSettingsServiceScript.default_snapshot(), "missing file returns complete defaults")
	assert_false(FileAccess.file_exists(settings_path), "missing load does not create settings.cfg")
	assert_equal(FileAccess.get_file_as_string(gameplay_path), "gameplay-sentinel", "missing settings load does not touch gameplay Save")


func _test_valid_file_loads_complete_group() -> void:
	var settings_path := _path("valid_settings.cfg")
	_write_config(settings_path, true, 30, true)
	var service = ClientSettingsServiceScript.new(settings_path)
	var result: Dictionary = service.load()
	assert_true(bool(result.get("success", false)), "valid settings load succeeds")
	assert_equal(
		service.snapshot(),
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 30,
			"static_presentation_enabled": true,
		},
		"valid settings load all formal fields",
	)


func _test_invalid_group_falls_back_as_a_whole() -> void:
	var defaults := ClientSettingsServiceScript.default_snapshot()
	var parse_path := _path("invalid_parse.cfg")
	_write_raw(parse_path, "[presentation\noffice_mode_enabled=true")
	_assert_loads_defaults(parse_path, defaults, "parse failure")

	var section_path := _path("missing_section.cfg")
	var missing_section := ConfigFile.new()
	missing_section.set_value("other", "office_mode_enabled", true)
	_save_config(section_path, missing_section)
	_assert_loads_defaults(section_path, defaults, "missing presentation section")

	var missing_field_path := _path("missing_field.cfg")
	var missing_field := ConfigFile.new()
	missing_field.set_value("presentation", "office_mode_enabled", true)
	missing_field.set_value("presentation", "target_presentation_fps", 30)
	_save_config(missing_field_path, missing_field)
	_assert_loads_defaults(missing_field_path, defaults, "missing formal field")

	for invalid_case in [
		["office_type", "true", 30, true],
		["static_type", true, 30, "true"],
		["fps_type", true, 30.0, true],
		["fps_20", true, 20, true],
		["fps_0", true, 0, true],
		["fps_120", true, 120, true],
	]:
		var case_path := _path("invalid_%s.cfg" % String(invalid_case[0]))
		_write_config(
			case_path,
			invalid_case[1],
			invalid_case[2],
			invalid_case[3],
		)
		_assert_loads_defaults(
			case_path,
			defaults,
			"invalid %s falls back as a whole" % String(invalid_case[0]),
		)


func _test_unknown_keys_are_ignored() -> void:
	var settings_path := _path("unknown_keys.cfg")
	var config := ConfigFile.new()
	config.set_value("presentation", "office_mode_enabled", true)
	config.set_value("presentation", "target_presentation_fps", 10)
	config.set_value("presentation", "static_presentation_enabled", false)
	config.set_value("presentation", "future_key", "ignored")
	config.set_value("future_section", "future_value", 42)
	_save_config(settings_path, config)
	var service = ClientSettingsServiceScript.new(settings_path)
	var result: Dictionary = service.load()
	assert_true(bool(result.get("success", false)), "unknown keys do not invalidate formal settings")
	assert_equal(
		service.snapshot(),
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 10,
			"static_presentation_enabled": false,
		},
		"unknown keys never enter the formal snapshot",
	)
	assert_equal(service.snapshot().size(), 3, "formal snapshot has exactly three fields")


func _test_explicit_changes_save_and_reload() -> void:
	var settings_path := _path("explicit_save.cfg")
	var service = ClientSettingsServiceScript.new(settings_path)
	service.load()
	var office_result: Dictionary = service.set_office_mode_enabled(true)
	var fps_result: Dictionary = service.set_target_presentation_fps(30)
	var static_result: Dictionary = service.set_static_presentation_enabled(true)
	for result in [office_result, fps_result, static_result]:
		assert_true(bool(result.get("accepted", false)), "legal explicit change is accepted")
		assert_true(bool(result.get("persisted", false)), "legal explicit change is persisted")
	assert_true(FileAccess.file_exists(settings_path), "explicit change creates settings.cfg")
	_created_files.append(settings_path)
	var reloaded = ClientSettingsServiceScript.new(settings_path)
	assert_true(bool(reloaded.load().get("success", false)), "saved settings reload")
	assert_equal(reloaded.snapshot(), service.snapshot(), "reload preserves all explicit settings")


func _test_invalid_fps_request_changes_nothing() -> void:
	var settings_path := _path("invalid_fps_request.cfg")
	_write_config(settings_path, true, 60, true)
	var service = ClientSettingsServiceScript.new(settings_path)
	service.load()
	var snapshot_before: Dictionary = service.snapshot()
	var file_before := FileAccess.get_file_as_string(settings_path)
	var result: Dictionary = service.set_target_presentation_fps(20)
	assert_false(bool(result.get("accepted", true)), "invalid FPS request is rejected")
	assert_false(bool(result.get("changed", true)), "invalid FPS request changes no runtime setting")
	assert_equal(service.snapshot(), snapshot_before, "invalid FPS preserves runtime snapshot")
	assert_equal(FileAccess.get_file_as_string(settings_path), file_before, "invalid FPS writes no file")


func _test_save_failure_is_non_fatal_and_runtime_only() -> void:
	var settings_path := _path("missing_parent/settings.cfg")
	var gameplay_path := _path("save_failure_gameplay.json")
	_write_raw(gameplay_path, "gameplay-still-valid")
	var service = ClientSettingsServiceScript.new(settings_path)
	service.load()
	var result: Dictionary = service.toggle_office_mode()
	assert_true(bool(result.get("accepted", false)), "save failure keeps legal runtime change accepted")
	assert_true(bool(result.get("changed", false)), "save failure applies runtime presentation change")
	assert_false(bool(result.get("persisted", true)), "save failure reports not persisted")
	assert_false(String(result.get("error", "")).is_empty(), "save failure returns non-fatal Client Settings error")
	assert_true(bool(service.snapshot()["office_mode_enabled"]), "save failure does not roll back runtime setting")
	assert_false(FileAccess.file_exists(settings_path), "failed save creates no settings file")
	assert_equal(FileAccess.get_file_as_string(gameplay_path), "gameplay-still-valid", "Client Settings save failure does not touch gameplay Save")


func _assert_loads_defaults(
	settings_path: String,
	defaults: Dictionary,
	label: String,
) -> void:
	var file_before := FileAccess.get_file_as_string(settings_path)
	var service = ClientSettingsServiceScript.new(settings_path)
	var result: Dictionary = service.load()
	assert_false(bool(result.get("success", true)), "%s reports fallback" % label)
	assert_true(bool(result.get("fallback", false)), "%s marks whole-group fallback" % label)
	assert_equal(service.snapshot(), defaults, "%s returns complete defaults" % label)
	assert_equal(FileAccess.get_file_as_string(settings_path), file_before, "%s does not repair the file" % label)


func _write_config(
	path: String,
	office_value: Variant,
	fps_value: Variant,
	static_value: Variant,
) -> void:
	var config := ConfigFile.new()
	config.set_value("presentation", "office_mode_enabled", office_value)
	config.set_value("presentation", "target_presentation_fps", fps_value)
	config.set_value(
		"presentation", "static_presentation_enabled", static_value
	)
	_save_config(path, config)


func _save_config(path: String, config: ConfigFile) -> void:
	assert_equal(config.save(path), OK, "test settings fixture saves")
	_created_files.append(path)


func _write_raw(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "test artifact opens for writing")
	if file == null:
		return
	file.store_string(content)
	file.close()
	_created_files.append(path)


func _path(file_name: String) -> String:
	return "%s/%s" % [_artifact_directory, file_name]


func _cleanup_artifacts() -> void:
	for path in _created_files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(_artifact_directory)
	)
