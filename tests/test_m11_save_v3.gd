extends "res://tests/support/test_suite.gd"

const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")
const SaveV1FixtureScript = preload("res://tests/support/save_v1_fixture.gd")
const SaveV1ValidatorScript = preload(
	"res://scripts/save/save_v1_validator.gd"
)
const SaveV2FixtureScript = preload("res://tests/support/save_v2_fixture.gd")
const SaveV2ToV3MigratorScript = preload(
	"res://scripts/save/save_v2_to_v3_migrator.gd"
)
const SaveV2ValidatorScript = preload(
	"res://scripts/save/save_v2_validator.gd"
)
const SaveV3ValidatorScript = preload(
	"res://scripts/save/save_v3_validator.gd"
)

var _factory
var _environment: Dictionary = {}
var _document: Dictionary = {}


func run() -> void:
	_factory = SaveRuntimeFactoryScript.new()
	_environment = _factory.create(false)
	assert_equal(_environment.get("error", "missing"), "", "Save v3 fixture initializes")
	if not String(_environment.get("error", "")).is_empty():
		return
	var build: Dictionary = _environment["service"].build_save_data(
		_environment["runtime"], 1700000000
	)
	assert_true(build.get("success", false), build.get("message", "Save v3 build failed"))
	if not bool(build.get("success", false)):
		return
	_document = (build["data"] as Dictionary).duplicate(true)
	_test_exact_schema_rejections()
	_test_configured_permanent_pill_caps()
	_test_new_game_file_round_trip()
	_test_historical_validation_and_chain_migration()
	_test_legacy_legendary_fnv_migration()
	_test_backup_recovery_for_every_supported_version()


func _test_exact_schema_rejections() -> void:
	assert_equal(
		_document.keys(),
		[
			"save_version",
			"saved_at_unix",
			"character",
			"progression",
			"wallet",
			"equipment",
			"cultivation",
			"collection",
			"gameplay_settings",
		],
		"Save v3 top-level fields are exact",
	)
	assert_equal(
		(_document["wallet"] as Dictionary)["materials"].keys(),
		SaveV3ValidatorScript.MATERIAL_IDS,
		"Save v3 Wallet material fields are exact",
	)
	assert_equal(
		_document["cultivation"],
		CultivationDomainStateScript.default_snapshot(),
		"New Game uses the frozen cultivation defaults",
	)
	assert_equal(
		_document["gameplay_settings"],
		{
			"safe_common_enabled": false,
			"rare_clear_downgrade_enabled": false,
		},
		"New Game uses exact gameplay setting defaults",
	)

	var missing := _copy_document()
	missing.erase("collection")
	_assert_invalid(missing, SaveV3ValidatorScript.ERROR_MISSING_FIELD, "missing top field")
	var unexpected := _copy_document()
	unexpected["collection"]["future"] = true
	_assert_invalid(
		unexpected,
		SaveV3ValidatorScript.ERROR_UNEXPECTED_FIELD,
		"unexpected collection field",
	)
	var invalid_type := _copy_document()
	invalid_type["gameplay_settings"]["rare_clear_downgrade_enabled"] = 1
	_assert_invalid(
		invalid_type,
		SaveV3ValidatorScript.ERROR_INVALID_VALUE,
		"invalid gameplay setting type",
	)
	var invalid_id := _copy_document()
	invalid_id["cultivation"]["selected_path_id"] = "missing_path"
	_assert_invalid(
		invalid_id,
		SaveV3ValidatorScript.ERROR_UNKNOWN_REFERENCE,
		"invalid cultivation ID",
	)
	var invalid_relationship := _copy_document()
	invalid_relationship["cultivation"]["selected_study_technique_id"] = (
		"metal_spirit_art"
	)
	_assert_invalid(
		invalid_relationship,
		SaveV3ValidatorScript.ERROR_INVALID_VALUE,
		"unlearned inheritance technique cannot be studied",
	)

	var equipment_environment: Dictionary = _factory.create(false)
	assert_equal(
		equipment_environment.get("error", "missing"),
		"",
		"Equipment rule validation fixture initializes",
	)
	if not String(equipment_environment.get("error", "")).is_empty():
		return
	assert_true(
		_add_legendary(equipment_environment, "m11-rule-validation", 901),
		"Equipment rule validation fixture adds a Legendary",
	)
	var legendary_build: Dictionary = equipment_environment["service"].build_save_data(
		equipment_environment["runtime"], 1700000001
	)
	assert_true(legendary_build.get("success", false), "Legendary Save v3 builds")
	if not bool(legendary_build.get("success", false)):
		return
	var missing_rule: Dictionary = (legendary_build["data"] as Dictionary).duplicate(true)
	var legendary_instance: Dictionary = missing_rule["equipment"]["instances"][0]
	legendary_instance["legendary_rule_id"] = ""
	_assert_invalid(
		missing_rule,
		SaveV3ValidatorScript.ERROR_UNKNOWN_REFERENCE,
		"Legendary requires a configured Rule",
		equipment_environment,
	)
	var invalid_lock: Dictionary = (legendary_build["data"] as Dictionary).duplicate(true)
	invalid_lock["equipment"]["instances"][0]["locked"] = "true"
	_assert_invalid(
		invalid_lock,
		SaveV3ValidatorScript.ERROR_INVALID_VALUE,
		"Equipment lock fact requires a boolean",
		equipment_environment,
	)
	var non_legendary_rule := _copy_document()
	var common_instance = _generate_item(
		_environment, "m11-common-invalid-rule", EquipmentRarityScript.COMMON, 902
	)
	assert_true(common_instance != null, "Common validation fixture generates")
	if common_instance != null:
		assert_true(
			_environment["runtime"]["inventory"].add_item(common_instance),
			"Common validation fixture enters Inventory",
		)
		var common_build: Dictionary = _environment["service"].build_save_data(
			_environment["runtime"], 1700000002
		)
		assert_true(common_build.get("success", false), "Common Save v3 builds")
		if bool(common_build.get("success", false)):
			non_legendary_rule = (common_build["data"] as Dictionary).duplicate(true)
			non_legendary_rule["equipment"]["instances"][0][
				"legendary_rule_id"
			] = "burn_can_crit"
			_assert_invalid(
				non_legendary_rule,
				SaveV3ValidatorScript.ERROR_INVALID_VALUE,
				"non-Legendary cannot own a Legendary Rule",
			)


func _test_new_game_file_round_trip() -> void:
	var suffix := str(Time.get_ticks_usec())
	var paths: Dictionary = _paths("m11_v3_round_trip_" + suffix)
	_cleanup_paths(paths)
	var source: Dictionary = _factory.create(false, paths)
	assert_equal(source.get("error", "missing"), "", "round-trip source initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup_paths(paths)
		return
	var first_save: Dictionary = source["service"].save_runtime(
		source["runtime"], 1700000100
	)
	assert_true(first_save.get("success", false), "New Game writes Save v3")
	var loaded: Dictionary = source["service"].load_data()
	assert_equal(loaded.get("status"), SaveServiceScript.STATUS_LOADED, "Save v3 loads")
	var target: Dictionary = _factory.create(false, paths)
	assert_equal(target.get("error", "missing"), "", "round-trip target initializes")
	if (
		bool(first_save.get("success", false))
		and bool(loaded.get("success", false))
		and String(target.get("error", "")).is_empty()
	):
		var restored: Dictionary = target["service"].restore_data(
			loaded["data"], target["runtime"]
		)
		assert_true(restored.get("success", false), "loaded Save v3 restores")
		var rebuilt: Dictionary = target["service"].build_save_data(
			target["runtime"], 1700000100
		)
		assert_true(rebuilt.get("success", false), "restored New Game saves again")
		assert_equal(
			rebuilt.get("data"),
			first_save.get("data"),
			"Save v3 -> Load -> Save preserves canonical facts",
		)
	_cleanup_paths(paths)


func _test_configured_permanent_pill_caps() -> void:
	var dependencies: Dictionary = _environment["save_dependencies"].duplicate(true)
	var alchemy: Dictionary = dependencies["alchemy_config"]
	for pill_value in alchemy["pills"] as Array:
		var pill: Dictionary = pill_value
		if String(pill["resource_id"]) == "body_tempering_pill":
			pill["maximum_consumptions_per_major_realm"] = 2
		elif String(pill["resource_id"]) == "bone_forging_pill":
			pill["maximum_consumptions_per_major_realm"] = 7
	var validator = SaveV3ValidatorScript.new(dependencies)
	var configured := _copy_document()
	configured["cultivation"]["pill_consumed_counts"] = {
		"body_tempering_pill": 2,
		"bone_forging_pill": 7,
	}
	assert_true(
		validator.validate_and_normalize(configured).get("success", false),
		"Save v3 follows each permanent pill's configured per-realm cap",
	)
	var body_over_cap := configured.duplicate(true)
	body_over_cap["cultivation"]["pill_consumed_counts"]["body_tempering_pill"] = 3
	assert_equal(
		validator.validate_and_normalize(body_over_cap).get("error"),
		SaveV3ValidatorScript.ERROR_INVALID_VALUE,
		"body pill rejects a count above its independently configured cap",
	)
	var bone_over_cap := configured.duplicate(true)
	bone_over_cap["cultivation"]["pill_consumed_counts"]["bone_forging_pill"] = 8
	assert_equal(
		validator.validate_and_normalize(bone_over_cap).get("error"),
		SaveV3ValidatorScript.ERROR_INVALID_VALUE,
		"bone pill rejects a count above its independently configured cap",
	)
	var missing_definition_dependencies := dependencies.duplicate(true)
	var missing_pills: Array = missing_definition_dependencies["alchemy_config"]["pills"]
	for index in range(missing_pills.size() - 1, -1, -1):
		if String((missing_pills[index] as Dictionary)["resource_id"]) == "bone_forging_pill":
			missing_pills.remove_at(index)
	var missing_validator = SaveV3ValidatorScript.new(missing_definition_dependencies)
	assert_equal(
		missing_validator.validate_and_normalize(configured).get("error"),
		SaveV3ValidatorScript.ERROR_INVALID_CONFIGURATION,
		"Save v3 requires every permanent pill cap definition",
	)


func _test_historical_validation_and_chain_migration() -> void:
	var v2 := SaveV2FixtureScript.from_v3(_document)
	var v1 := SaveV1FixtureScript.from_v2(v2, 1)
	assert_equal(
		(v2["wallet"] as Dictionary)["materials"].keys(),
		SaveV1ValidatorScript.LEGACY_RESOURCE_IDS,
		"historical v2 fixture has the frozen four-resource schema",
	)
	var v2_validator = SaveV2ValidatorScript.new(_environment["save_dependencies"])
	var v1_validator = SaveV1ValidatorScript.new(_environment["save_dependencies"])
	assert_true(
		v2_validator.validate_and_normalize(v2).get("success", false),
		"expanded current resources do not reinterpret a valid v2 Save",
	)
	assert_true(
		v1_validator.validate_and_normalize(v1).get("success", false),
		"expanded current resources do not reinterpret a valid v1 Save",
	)

	var migrated_v2: Dictionary = _environment["service"].decode_and_validate(
		JSON.stringify(v2)
	)
	assert_true(migrated_v2.get("success", false), "v2 migrates to v3")
	if bool(migrated_v2.get("success", false)):
		_assert_m11_migration_defaults(migrated_v2["data"], "v2")
	var migrated_v1: Dictionary = _environment["service"].decode_and_validate(
		JSON.stringify(v1)
	)
	assert_true(migrated_v1.get("success", false), "v1 -> v2 -> v3 succeeds")
	if bool(migrated_v1.get("success", false)):
		_assert_m11_migration_defaults(migrated_v1["data"], "v1")


func _test_legacy_legendary_fnv_migration() -> void:
	var source: Dictionary = _factory.create(false)
	assert_equal(source.get("error", "missing"), "", "FNV migration fixture initializes")
	if not String(source.get("error", "")).is_empty():
		return
	assert_true(
		_add_legendary(source, "legacy-alpha", 1001),
		"first legacy Legendary fixture is owned",
	)
	assert_true(
		_add_legendary(source, "装备-传奇-一", 1002),
		"UTF-8 legacy Legendary fixture is owned",
	)
	var legacy_common = _generate_item(
		source, "legacy-common", EquipmentRarityScript.COMMON, 1003
	)
	assert_true(
		legacy_common != null and source["runtime"]["inventory"].add_item(legacy_common),
		"legacy non-Legendary fixture is owned",
	)
	var build: Dictionary = source["service"].build_save_data(
		source["runtime"], 1700000200
	)
	assert_true(build.get("success", false), "legacy Legendary source builds")
	if not bool(build.get("success", false)):
		return
	var v2 := SaveV2FixtureScript.from_v3(build["data"])
	var trap := CountingRng.new()
	var dependencies: Dictionary = source["save_dependencies"].duplicate()
	dependencies["loot_rng"] = trap
	var migrator = SaveV2ToV3MigratorScript.new(dependencies)
	var first: Dictionary = migrator.migrate(v2)
	var repeated: Dictionary = migrator.migrate(v2)
	assert_true(first.get("success", false), "old Legendary migration succeeds")
	assert_equal(repeated, first, "repeated old Legendary migration is identical")
	assert_equal(trap.call_count, 0, "old Legendary migration consumes no gameplay RNG")
	if not bool(first.get("success", false)):
		return

	var reordered := v2.duplicate(true)
	(reordered["equipment"]["instances"] as Array).reverse()
	(reordered["equipment"]["inventory_instance_ids"] as Array).reverse()
	var reordered_result: Dictionary = migrator.migrate(reordered)
	assert_true(reordered_result.get("success", false), "reordered legacy ownership migrates")
	if bool(reordered_result.get("success", false)):
		var original_facts := _equipment_facts_by_id(first["data"])
		var reordered_facts := _equipment_facts_by_id(reordered_result["data"])
		assert_equal(
			reordered_facts["legacy-alpha"],
			original_facts["legacy-alpha"],
			"instance order cannot change legacy-alpha Rule identity",
		)
		assert_equal(
			reordered_facts["装备-传奇-一"],
			original_facts["装备-传奇-一"],
			"instance order cannot change UTF-8 Rule identity",
		)

	var facts := _equipment_facts_by_id(first["data"])
	assert_equal(
		facts["legacy-alpha"],
		{"legendary_rule_id": "burn_expiration_explosion", "locked": true},
		"ASCII instance_id uses frozen UTF-8 FNV-1a mapping",
	)
	assert_equal(
		facts["装备-传奇-一"],
		{"legendary_rule_id": "skill_empowers_basic_attack", "locked": true},
		"non-ASCII instance_id hashes its UTF-8 bytes",
	)
	assert_equal(
		facts["legacy-common"],
		{"legendary_rule_id": "", "locked": false},
		"old non-Legendary migrates without a Rule and unlocked",
	)
	assert_equal(
		first["data"]["collection"]["discovered_legendary_rule_ids"],
		["skill_empowers_basic_attack", "burn_expiration_explosion"],
		"migration discovers rules in canonical Rule order",
	)


func _test_backup_recovery_for_every_supported_version() -> void:
	var v2 := SaveV2FixtureScript.from_v3(_document)
	var documents := [
		SaveV1FixtureScript.from_v2(v2, 1),
		v2,
		_document,
	]
	for index in range(documents.size()):
		var paths: Dictionary = _paths(
			"m11_backup_v%d_%d" % [index + 1, Time.get_ticks_usec()]
		)
		_cleanup_paths(paths)
		var environment: Dictionary = _factory.create(false, paths)
		assert_equal(
			environment.get("error", "missing"),
			"",
			"backup v%d fixture initializes" % (index + 1),
		)
		if not String(environment.get("error", "")).is_empty():
			_cleanup_paths(paths)
			continue
		_write_text(paths["save_path"], "{invalid-primary")
		var backup_text := JSON.stringify(documents[index])
		_write_text(paths["backup_path"], backup_text)
		var result: Dictionary = environment["service"].load_data()
		assert_equal(
			result.get("status"),
			SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
			"invalid primary recovers from valid backup v%d" % (index + 1),
		)
		assert_equal(
			result.get("data", {}).get("save_version"),
			3,
			"backup v%d is normalized to Save v3 in memory" % (index + 1),
		)
		assert_equal(
			_read_text(paths["backup_path"]),
			backup_text,
			"backup recovery v%d performs no migration write" % (index + 1),
		)
		_cleanup_paths(paths)


func _assert_m11_migration_defaults(document: Dictionary, label: String) -> void:
	assert_equal(document["save_version"], 3, "%s migration produces Save v3" % label)
	var materials: Dictionary = document["wallet"]["materials"]
	for resource_id in SaveV2ToV3MigratorScript.NEW_MATERIAL_IDS:
		assert_equal(materials[resource_id], 0, "%s initializes %s to zero" % [label, resource_id])
	assert_equal(
		document["cultivation"],
		CultivationDomainStateScript.default_snapshot(),
		"%s uses exact cultivation defaults" % label,
	)
	assert_equal(
		document["gameplay_settings"]["rare_clear_downgrade_enabled"],
		false,
		"%s initializes the Rare setting to false" % label,
	)


func _assert_invalid(
	document: Dictionary,
	expected_error: String,
	label: String,
	environment: Dictionary = _environment
) -> void:
	var result: Dictionary = environment["service"].encode_data(document)
	assert_false(result.get("success", true), "%s is rejected" % label)
	assert_equal(result.get("error"), expected_error, "%s reports stable error" % label)


func _add_legendary(environment: Dictionary, instance_id: String, seed: int) -> bool:
	var instance = _generate_item(
		environment, instance_id, EquipmentRarityScript.LEGENDARY, seed
	)
	if instance == null:
		return false
	return environment["loot_inventory_collector"].apply_results(
		[LootResultScript.new(1, 1, 1, "test", seed, [instance])]
	)


func _generate_item(
	environment: Dictionary, instance_id: String, rarity: int, seed: int
):
	var generator = EquipmentGeneratorScript.new(
		environment["equipment_repository"],
		environment["affix_repository"],
	)
	return generator.generate(
		instance_id,
		environment["equipment_repository"].get_template("ring"),
		20,
		rarity,
		GameRNGScript.new(seed),
	)


func _equipment_facts_by_id(document: Dictionary) -> Dictionary:
	var facts := {}
	for instance_value in document["equipment"]["instances"] as Array:
		var instance: Dictionary = instance_value
		facts[String(instance["instance_id"])] = {
			"legendary_rule_id": String(instance["legendary_rule_id"]),
			"locked": bool(instance["locked"]),
		}
	return facts


func _copy_document() -> Dictionary:
	return _document.duplicate(true)


func _paths(prefix: String) -> Dictionary:
	return {
		"save_path": "res://.test_artifacts/%s_save.json" % prefix,
		"backup_path": "res://.test_artifacts/%s_save.bak" % prefix,
		"temporary_path": "res://.test_artifacts/%s_save.tmp" % prefix,
		"backup_temporary_path": "res://.test_artifacts/%s_save.bak.tmp" % prefix,
	}


func _write_text(path: String, value: String) -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(path.get_base_dir())
	)
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "test can write %s" % path)
	if file == null:
		return
	file.store_string(value)
	file.close()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "test can read %s" % path)
	if file == null:
		return ""
	var value := file.get_as_text()
	file.close()
	return value


func _cleanup_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


class CountingRng extends RefCounted:
	var call_count := 0

	func next_float() -> float:
		call_count += 1
		return 0.5
