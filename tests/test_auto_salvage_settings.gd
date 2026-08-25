extends "res://tests/support/test_suite.gd"

const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)


func run() -> void:
	var settings = AutoSalvageSettingsScript.new()
	assert_false(
		settings.safe_common_enabled,
		"safe Common auto salvage is disabled by default",
	)
	assert_equal(
		settings.to_dictionary(),
		{
			"safe_common_enabled": false,
			"rare_clear_downgrade_enabled": false,
		},
		"M11 settings expose both persisted gameplay flags",
	)

	settings.safe_common_enabled = true
	assert_equal(
		settings.to_dictionary(),
		{
			"safe_common_enabled": true,
			"rare_clear_downgrade_enabled": false,
		},
		"safe Common preference is independent domain state",
	)
	var snapshot: Dictionary = settings.to_dictionary()
	snapshot["safe_common_enabled"] = false
	assert_true(
		settings.safe_common_enabled,
		"mutating the settings snapshot cannot change domain state",
	)

	var enabled_settings = AutoSalvageSettingsScript.new(true)
	assert_true(
		enabled_settings.safe_common_enabled,
		"an explicit setting value can initialize the lightweight state",
	)
	assert_false(
		enabled_settings.rare_clear_downgrade_enabled,
		"Rare clear-downgrade defaults off independently",
	)
