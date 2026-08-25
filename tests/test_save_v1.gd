extends "res://tests/support/test_suite.gd"

const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FailingSettingsScript = preload(
	"res://tests/support/failing_save_auto_salvage_settings.gd"
)
const SaveCodecScript = preload("res://scripts/save/save_codec.gd")
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveV1FixtureScript = preload("res://tests/support/save_v1_fixture.gd")
const SaveV1ValidatorScript = preload("res://scripts/save/save_v1_validator.gd")

var _factory
var _source: Dictionary = {}
var _document: Dictionary = {}
var _decoded_document: Dictionary = {}
var _normalized_v2: Dictionary = {}
var _validator


func run() -> void:
	_factory = SaveRuntimeFactoryScript.new()
	_source = _factory.create(true)
	assert_equal(_source.get("error", "missing"), "", "populated Save fixture initializes")
	if not String(_source.get("error", "")).is_empty():
		return
	_validator = SaveV1ValidatorScript.new(_source["save_dependencies"])
	var build_result: Dictionary = _source["service"].build_save_data(
		_source["runtime"], 1700000000
	)
	assert_true(build_result.get("success", false), build_result.get("message", "Save build failed"))
	if not bool(build_result.get("success", false)):
		return
	var historical_v1 := SaveV1FixtureScript.from_v2(build_result["data"], 10)
	var v1_validation: Dictionary = _validator.validate_and_normalize(
		historical_v1
	)
	assert_true(v1_validation.get("success", false), "historical Save v1 fixture validates")
	if not bool(v1_validation.get("success", false)):
		return
	_document = (v1_validation["data"] as Dictionary).duplicate(true)
	_test_explicit_contract()
	_test_codec_round_trip()
	_test_restore_round_trip_without_reroll()
	_test_historical_affix_roll_outside_current_range()
	_test_validation_failures()
	_test_restore_rejects_before_mutation()
	_test_mid_restore_failure_rolls_back()


func _test_explicit_contract() -> void:
	assert_equal(_document["save_version"], 1, "Save v1 writes save_version one")
	assert_equal(_document["saved_at_unix"], 1700000000, "Save v1 writes its single time anchor")
	var character: Dictionary = _document["character"]
	for forbidden_field in [
		"major_realm",
		"minor_layer",
		"profession_level",
		"profession_exp",
		"equipped_items",
		"slot_enhancement_levels",
	]:
		assert_false(
			character.has(forbidden_field),
			"Character Save truth excludes '%s'" % forbidden_field,
		)
	assert_equal(
		(character["profession_progress"] as Dictionary).keys(),
		["warrior", "ranger", "mage"],
		"all formal professions have one authoritative progress entry",
	)
	assert_equal(
		(_document["progression"] as Dictionary).keys(),
		[
			"current_stage_number",
			"highest_cleared_stage",
			"highest_stable_normal_stage",
			"progression_complete",
		],
		"progression snapshot contains only long-term Stage facts",
	)
	var equipment: Dictionary = _document["equipment"]
	assert_equal(equipment["inventory_instance_ids"], ["equipment-2"], "Inventory order is explicit")
	assert_equal(
		(equipment["loadout"] as Dictionary)["weapon"],
		"equipment-1",
		"Loadout owns Equipment by stable reference",
	)
	assert_equal((equipment["instances"] as Array).size(), 2, "Equipment facts are stored once")
	assert_equal(equipment["next_equipment_instance_serial"], 3, "next Equipment serial persists")
	assert_equal(
		_document["gameplay_settings"],
		{"safe_common_enabled": true},
		"Save v1 persists only the current formal gameplay setting",
	)
	var json_text := JSON.stringify(_document)
	for forbidden_runtime_field in [
		"session_time",
		"battle_serial",
		"pending_challenge_stage",
		"pending_breakthrough",
		"last_combat_result",
		"current_hp",
		"rng",
	]:
		assert_false(
			json_text.contains(forbidden_runtime_field),
			"Save v1 excludes runtime field '%s'" % forbidden_runtime_field,
		)


func _test_codec_round_trip() -> void:
	var codec = SaveCodecScript.new()
	var encoded := codec.encode(_document)
	assert_true(encoded.get("success", false), encoded.get("message", "encode failed"))
	var raw_decoded: Dictionary = codec.decode(String(encoded.get("json_text", "")))
	var decoded: Dictionary = _validator.validate_and_normalize(raw_decoded.get("data"))
	assert_true(decoded.get("success", false), decoded.get("message", "decode failed"))
	if bool(decoded.get("success", false)):
		_decoded_document = (decoded["data"] as Dictionary).duplicate(true)
		var reencoded: Dictionary = codec.encode(_decoded_document)
		assert_true(reencoded.get("success", false), "decoded Save v1 can be encoded again")
		assert_equal(
			reencoded.get("json_text"),
			encoded.get("json_text"),
			"Save encode/decode preserves the canonical JSON contract",
		)
	var migrated: Dictionary = _source["service"].decode_and_validate(
		String(encoded.get("json_text", ""))
	)
	assert_true(migrated.get("success", false), "SaveService migrates validated v1 to v2")
	if bool(migrated.get("success", false)):
		_normalized_v2 = (migrated["data"] as Dictionary).duplicate(true)
	var corrupt := codec.decode("{broken")
	assert_false(corrupt.get("success", true), "corrupt JSON is rejected")
	assert_equal(corrupt.get("error"), SaveCodecScript.ERROR_CORRUPT_JSON, "corrupt JSON has stable error")


func _test_restore_round_trip_without_reroll() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "fresh restore fixture initializes")
	var restored: Dictionary = target["service"].restore_data(
		_decoded_document, target["runtime"]
	)
	assert_true(restored.get("success", false), restored.get("message", "restore failed"))
	if not bool(restored.get("success", false)):
		return
	var encoded_after: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	assert_true(encoded_after.get("success", false), "restored runtime can be encoded again")
	var reencoded_after: Dictionary = target["service"].encode_data(
		encoded_after.get("data")
	)
	var source_encoding: Dictionary = _source["service"].encode_data(_normalized_v2)
	assert_equal(
		reencoded_after.get("json_text"),
		source_encoding.get("json_text"),
		"Save -> decode -> restore -> encode round trip is exact",
	)
	var target_character = target["runtime"]["character_state"]
	assert_equal(target_character.global_layer, 10, "global_layer restores as Character truth")
	assert_equal(target_character.major_realm, "body_refinement", "major realm is derived on restore")
	assert_equal(target_character.minor_layer, 1, "minor layer is derived on restore")
	assert_equal(target_character.profession_id, "mage", "active profession restores")
	assert_equal(target_character.profession_level, 3, "active profession cache derives from progress")
	assert_equal(target_character.profession_exp, 12, "active profession EXP cache derives from progress")
	assert_equal(
		target_character.slot_enhancement_levels["weapon"],
		0,
		"legacy Character slot enhancement placeholder is not restored",
	)
	assert_equal(
		target["runtime"]["slot_enhancement_state"].get_level(EquipmentSlotScript.WEAPON),
		3,
		"independent SlotEnhancementState restores as the sole truth",
	)
	var restored_weapon = target["runtime"]["loadout"].get_item(EquipmentSlotScript.WEAPON)
	var saved_weapon := _find_instance(_document, "equipment-1")
	var expected_weapon: Dictionary = saved_weapon.duplicate(true)
	expected_weapon["legendary_rule_id"] = ""
	expected_weapon["locked"] = false
	assert_equal(
		JSON.stringify(restored_weapon.to_dictionary()),
		JSON.stringify(expected_weapon),
		"Equipment facts restore without reroll",
	)
	assert_true(
		target["runtime"]["inventory"].get_item("equipment-2") != null,
		"Inventory ownership restores by instance reference",
	)
	assert_equal(
		target["runtime"]["equipment_instance_serial"].next_serial_snapshot(),
		3,
		"long-term Equipment serial restores after owned IDs",
	)


func _test_historical_affix_roll_outside_current_range() -> void:
	var historical_document := _copy_document()
	var saved_helmet := _find_instance(historical_document, "equipment-2")
	var saved_affix: Dictionary = (saved_helmet["affixes"] as Array)[0]
	var current_range: Dictionary = _source["affix_repository"].get_value_range(
		String(saved_affix["affix_id"]), String(saved_affix["tier_id"])
	)
	var historical_value := float(current_range["maximum"]) + 1000.0
	saved_affix["value"] = historical_value
	_replace_instance(historical_document, saved_helmet)
	assert_true(
		historical_value > float(current_range["maximum"]),
		"fixture affix roll is outside the current generation range",
	)

	var historical_validation: Dictionary = _validator.validate_and_normalize(
		historical_document
	)
	var encoded: Dictionary = SaveCodecScript.new().encode(
		historical_validation.get("data")
	)
	assert_true(
		encoded.get("success", false),
		encoded.get("message", "historical affix Save encode failed"),
	)
	var decoded: Dictionary = _source["service"].decode_and_validate(
		String(encoded.get("json_text", ""))
	)
	assert_true(
		decoded.get("success", false),
		decoded.get("message", "historical affix Save decode failed"),
	)
	if not bool(decoded.get("success", false)):
		return

	var target: Dictionary = _factory.create(false)
	var restored: Dictionary = target["service"].restore_data(
		decoded["data"], target["runtime"]
	)
	assert_true(
		restored.get("success", false),
		restored.get("message", "historical affix Save restore failed"),
	)
	if not bool(restored.get("success", false)):
		return
	var restored_helmet = target["runtime"]["inventory"].get_item("equipment-2")
	assert_true(restored_helmet != null, "historical Equipment ownership restores")
	if restored_helmet == null:
		return
	assert_equal(
		float(restored_helmet.affixes[0]["value"]),
		historical_value,
		"Load preserves the historical affix roll without rerolling",
	)


func _test_validation_failures() -> void:
	_assert_invalid(_without_top_field("wallet"), SaveV1ValidatorScript.ERROR_MISSING_FIELD, "incomplete top-level Save")
	var unsupported := _copy_document()
	unsupported["save_version"] = 4
	_assert_invalid(unsupported, SaveV1ValidatorScript.ERROR_UNSUPPORTED_VERSION, "unsupported version")
	var duplicate_fact := _copy_document()
	(duplicate_fact["equipment"]["instances"] as Array).append(
		(duplicate_fact["equipment"]["instances"] as Array)[0].duplicate(true)
	)
	_assert_invalid(duplicate_fact, SaveV1ValidatorScript.ERROR_DUPLICATE_INSTANCE_ID, "duplicate instance fact")
	var duplicate_owner := _copy_document()
	duplicate_owner["equipment"]["loadout"]["helmet"] = "equipment-2"
	_assert_invalid(duplicate_owner, SaveV1ValidatorScript.ERROR_DUPLICATE_OWNERSHIP, "duplicate ownership")
	var dangling := _copy_document()
	dangling["equipment"]["inventory_instance_ids"][0] = "equipment-999"
	_assert_invalid(dangling, SaveV1ValidatorScript.ERROR_UNKNOWN_REFERENCE, "dangling Inventory reference")
	var illegal_slot := _copy_document()
	illegal_slot["equipment"]["loadout"]["weapon"] = null
	illegal_slot["equipment"]["loadout"]["helmet"] = "equipment-1"
	_assert_invalid(illegal_slot, SaveV1ValidatorScript.ERROR_ILLEGAL_OWNERSHIP, "wrong Loadout slot")
	var unowned := _copy_document()
	unowned["equipment"]["inventory_instance_ids"].clear()
	_assert_invalid(unowned, SaveV1ValidatorScript.ERROR_UNOWNED_INSTANCE, "unowned Equipment fact")
	var stale_serial := _copy_document()
	stale_serial["equipment"]["next_equipment_instance_serial"] = 2
	_assert_invalid(stale_serial, SaveV1ValidatorScript.ERROR_INVALID_VALUE, "serial can collide after Load")
	var incomplete_slots := _copy_document()
	incomplete_slots["equipment"]["slot_enhancement_levels"].erase("ring")
	_assert_invalid(incomplete_slots, SaveV1ValidatorScript.ERROR_MISSING_FIELD, "incomplete eight-slot state")
	var negative_wallet := _copy_document()
	negative_wallet["wallet"]["gold"] = -1
	_assert_invalid(negative_wallet, SaveV1ValidatorScript.ERROR_INVALID_VALUE, "negative Wallet balance")
	var overflow_wallet := _copy_document()
	overflow_wallet["wallet"]["gold"] = 9007199254740992
	_assert_invalid(overflow_wallet, SaveV1ValidatorScript.ERROR_INVALID_VALUE, "JSON-unsafe Wallet overflow")
	var unknown_material := _copy_document()
	unknown_material["wallet"]["materials"]["unknown"] = 1
	_assert_invalid(unknown_material, SaveV1ValidatorScript.ERROR_UNEXPECTED_FIELD, "unknown material ID")
	var duplicate_character_truth := _copy_document()
	duplicate_character_truth["character"]["major_realm"] = "body_refinement"
	_assert_invalid(duplicate_character_truth, SaveV1ValidatorScript.ERROR_UNEXPECTED_FIELD, "duplicate realm truth")
	var duplicate_profession_truth := _copy_document()
	duplicate_profession_truth["character"]["profession_level"] = 3
	_assert_invalid(duplicate_profession_truth, SaveV1ValidatorScript.ERROR_UNEXPECTED_FIELD, "duplicate profession truth")
	var illegal_progression := _copy_document()
	illegal_progression["progression"]["highest_stable_normal_stage"] = 9
	_assert_invalid(illegal_progression, SaveV1ValidatorScript.ERROR_INVALID_VALUE, "illegal stable Stage")


func _test_restore_rejects_before_mutation() -> void:
	var target: Dictionary = _factory.create(false)
	var before: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	var invalid := _copy_document()
	invalid["wallet"]["gold"] = -1
	var result: Dictionary = target["service"].restore_data(invalid, target["runtime"])
	assert_false(result.get("success", true), "invalid Save is rejected before restore")
	var after: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	assert_equal(after.get("data"), before.get("data"), "validation failure leaves all live domains unchanged")


func _test_mid_restore_failure_rolls_back() -> void:
	var target: Dictionary = _factory.create(false)
	var failing_settings = FailingSettingsScript.new()
	target["runtime"]["auto_salvage_settings"] = failing_settings
	var before: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	var result: Dictionary = target["service"].restore_data(
		_document, target["runtime"]
	)
	assert_false(result.get("success", true), "injected mid-restore failure is reported")
	assert_true(result.get("rollback_succeeded", false), "mid-restore failure rolls back prior domains")
	var after: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	assert_equal(after.get("data"), before.get("data"), "rollback restores the complete pre-Load runtime")


func _assert_invalid(document: Dictionary, expected_error: String, label: String) -> void:
	var result: Dictionary = _validator.validate_and_normalize(document)
	assert_false(result.get("success", true), "%s is rejected" % label)
	assert_equal(result.get("error"), expected_error, "%s exposes the expected error" % label)


func _copy_document() -> Dictionary:
	return _document.duplicate(true)


func _without_top_field(field_id: String) -> Dictionary:
	var copy := _copy_document()
	copy.erase(field_id)
	return copy


func _find_instance(document: Dictionary, instance_id: String) -> Dictionary:
	for instance_value in document["equipment"]["instances"]:
		var instance: Dictionary = instance_value
		if String(instance.get("instance_id", "")) == instance_id:
			return instance.duplicate(true)
	return {}


func _replace_instance(document: Dictionary, replacement: Dictionary) -> void:
	var instances: Array = document["equipment"]["instances"]
	for index in range(instances.size()):
		if String((instances[index] as Dictionary).get("instance_id", "")) == String(
			replacement.get("instance_id", "")
		):
			instances[index] = replacement.duplicate(true)
			return
