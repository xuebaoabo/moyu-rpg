class_name FailingSaveAutoSalvageSettings
extends RefCounted

const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)

var fail_next_restore: bool = true
var _settings = AutoSalvageSettingsScript.new()


func to_dictionary() -> Dictionary:
	return _settings.to_dictionary()


func restore_snapshot(snapshot: Dictionary) -> bool:
	if fail_next_restore:
		fail_next_restore = false
		return false
	return _settings.restore_snapshot(snapshot)
