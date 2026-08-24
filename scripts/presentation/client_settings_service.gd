class_name ClientSettingsService
extends RefCounted

const DEFAULT_SETTINGS_PATH := "user://settings.cfg"
const PRESENTATION_SECTION := "presentation"
const OFFICE_MODE_KEY := "office_mode_enabled"
const TARGET_FPS_KEY := "target_presentation_fps"
const STATIC_PRESENTATION_KEY := "static_presentation_enabled"
const ALLOWED_PRESENTATION_FPS: Array[int] = [60, 30, 10]
const DEFAULT_SETTINGS := {
	OFFICE_MODE_KEY: false,
	TARGET_FPS_KEY: 60,
	STATIC_PRESENTATION_KEY: false,
}

var _settings_path: String
var _settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var _last_result: Dictionary = {}


func _init(settings_path: String = DEFAULT_SETTINGS_PATH) -> void:
	_settings_path = settings_path


static func default_snapshot() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func load() -> Dictionary:
	_settings = default_snapshot()
	if not FileAccess.file_exists(_settings_path):
		_last_result = _load_result(true, "defaults_missing")
		return _last_result.duplicate(true)

	var config := ConfigFile.new()
	var load_error := config.load(_settings_path)
	if load_error != OK:
		return _fallback_result("config_parse_failed:%d" % load_error)
	var validation_error := _validate_presentation_group(config)
	if not validation_error.is_empty():
		return _fallback_result(validation_error)

	_settings = {
		OFFICE_MODE_KEY: config.get_value(
			PRESENTATION_SECTION, OFFICE_MODE_KEY
		),
		TARGET_FPS_KEY: config.get_value(
			PRESENTATION_SECTION, TARGET_FPS_KEY
		),
		STATIC_PRESENTATION_KEY: config.get_value(
			PRESENTATION_SECTION, STATIC_PRESENTATION_KEY
		),
	}
	_last_result = _load_result(true, "loaded")
	return _last_result.duplicate(true)


func snapshot() -> Dictionary:
	return _settings.duplicate(true)


func get_office_mode_enabled() -> bool:
	return bool(_settings[OFFICE_MODE_KEY])


func get_target_presentation_fps() -> int:
	return int(_settings[TARGET_FPS_KEY])


func get_static_presentation_enabled() -> bool:
	return bool(_settings[STATIC_PRESENTATION_KEY])


func get_last_result() -> Dictionary:
	return _last_result.duplicate(true)


func get_settings_path() -> String:
	return _settings_path


func set_office_mode_enabled(enabled: bool) -> Dictionary:
	return _apply_explicit_change(OFFICE_MODE_KEY, enabled)


func toggle_office_mode() -> Dictionary:
	return set_office_mode_enabled(not get_office_mode_enabled())


func set_target_presentation_fps(target_fps: int) -> Dictionary:
	if target_fps not in ALLOWED_PRESENTATION_FPS:
		_last_result = _change_result(
			false,
			false,
			false,
			"rejected",
			"invalid_target_presentation_fps",
		)
		return _last_result.duplicate(true)
	return _apply_explicit_change(TARGET_FPS_KEY, target_fps)


func set_static_presentation_enabled(enabled: bool) -> Dictionary:
	return _apply_explicit_change(STATIC_PRESENTATION_KEY, enabled)


func _validate_presentation_group(config: ConfigFile) -> String:
	if not config.has_section(PRESENTATION_SECTION):
		return "presentation_section_missing"
	for key in [OFFICE_MODE_KEY, TARGET_FPS_KEY, STATIC_PRESENTATION_KEY]:
		if not config.has_section_key(PRESENTATION_SECTION, key):
			return "presentation_field_missing:%s" % key
	var office_value: Variant = config.get_value(
		PRESENTATION_SECTION, OFFICE_MODE_KEY
	)
	if typeof(office_value) != TYPE_BOOL:
		return "office_mode_type_invalid"
	var fps_value: Variant = config.get_value(
		PRESENTATION_SECTION, TARGET_FPS_KEY
	)
	if typeof(fps_value) != TYPE_INT:
		return "target_presentation_fps_type_invalid"
	if int(fps_value) not in ALLOWED_PRESENTATION_FPS:
		return "target_presentation_fps_value_invalid"
	var static_value: Variant = config.get_value(
		PRESENTATION_SECTION, STATIC_PRESENTATION_KEY
	)
	if typeof(static_value) != TYPE_BOOL:
		return "static_presentation_type_invalid"
	return ""


func _apply_explicit_change(key: String, value: Variant) -> Dictionary:
	if _settings.get(key) == value:
		_last_result = _change_result(true, false, false, "no_op")
		return _last_result.duplicate(true)
	_settings[key] = value
	var save_error := _save_current_snapshot()
	if save_error != OK:
		_last_result = _change_result(
			true,
			true,
			false,
			"runtime_only",
			"settings_save_failed:%d" % save_error,
		)
		return _last_result.duplicate(true)
	_last_result = _change_result(true, true, true, "saved")
	return _last_result.duplicate(true)


func _save_current_snapshot() -> Error:
	var config := ConfigFile.new()
	config.set_value(
		PRESENTATION_SECTION,
		OFFICE_MODE_KEY,
		_settings[OFFICE_MODE_KEY],
	)
	config.set_value(
		PRESENTATION_SECTION,
		TARGET_FPS_KEY,
		_settings[TARGET_FPS_KEY],
	)
	config.set_value(
		PRESENTATION_SECTION,
		STATIC_PRESENTATION_KEY,
		_settings[STATIC_PRESENTATION_KEY],
	)
	return config.save(_settings_path)


func _fallback_result(error: String) -> Dictionary:
	_settings = default_snapshot()
	_last_result = _load_result(false, "fallback_defaults", error)
	return _last_result.duplicate(true)


func _load_result(
	success: bool,
	status: String,
	error: String = "",
) -> Dictionary:
	return {
		"success": success,
		"status": status,
		"fallback": not success,
		"error": error,
		"snapshot": snapshot(),
	}


func _change_result(
	accepted: bool,
	changed: bool,
	persisted: bool,
	status: String,
	error: String = "",
) -> Dictionary:
	return {
		"accepted": accepted,
		"changed": changed,
		"persisted": persisted,
		"status": status,
		"error": error,
		"snapshot": snapshot(),
	}
