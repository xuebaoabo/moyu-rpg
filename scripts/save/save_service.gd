class_name SaveService
extends RefCounted

const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const SaveCodecScript = preload("res://scripts/save/save_codec.gd")
const SaveV1ValidatorScript = preload("res://scripts/save/save_v1_validator.gd")
const SaveV1ToV2MigratorScript = preload(
	"res://scripts/save/save_v1_to_v2_migrator.gd"
)
const SaveV2ValidatorScript = preload("res://scripts/save/save_v2_validator.gd")
const SaveV2ToV3MigratorScript = preload(
	"res://scripts/save/save_v2_to_v3_migrator.gd"
)
const SaveV3ValidatorScript = preload("res://scripts/save/save_v3_validator.gd")
const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)

const DEFAULT_SAVE_PATH := "user://save.json"
const DEFAULT_BACKUP_PATH := "user://save.bak"
const DEFAULT_TEMPORARY_PATH := "user://save.tmp"

const STATUS_SAVED := "saved"
const STATUS_LOADED := "loaded"
const STATUS_RECOVERED_FROM_BACKUP := "recovered_from_backup"
const STATUS_NEW_GAME := "new_game"
const STATUS_FAILED := "failed"

const ERROR_INVALID_RUNTIME := "invalid_runtime"
const ERROR_FILE_READ_FAILED := "file_read_failed"
const ERROR_FILE_WRITE_FAILED := "file_write_failed"
const ERROR_FILE_REPLACE_FAILED := "file_replace_failed"
const ERROR_RESTORE_FAILED := "restore_failed"
const ERROR_ROLLBACK_FAILED := "rollback_failed"
const ERROR_COMMIT_MISMATCH := "commit_mismatch"

var _save_path: String = DEFAULT_SAVE_PATH
var _backup_path: String = DEFAULT_BACKUP_PATH
var _temporary_path: String = DEFAULT_TEMPORARY_PATH
var _backup_temporary_path: String = DEFAULT_BACKUP_PATH + ".tmp"
var _codec
var _v2_validator
var _v1_to_v2_migrator
var _v2_to_v3_migrator
var _v3_validator
var _farming_stage_resolver
var _realm_layer_resolver
var _stage_repository


func _init(dependencies: Dictionary = {}) -> void:
	_save_path = String(dependencies.get("save_path", DEFAULT_SAVE_PATH))
	_backup_path = String(dependencies.get("backup_path", DEFAULT_BACKUP_PATH))
	_temporary_path = String(
		dependencies.get("temporary_path", DEFAULT_TEMPORARY_PATH)
	)
	_backup_temporary_path = String(
		dependencies.get("backup_temporary_path", _backup_path + ".tmp")
	)
	_codec = SaveCodecScript.new()
	_v2_validator = SaveV2ValidatorScript.new(dependencies)
	_v1_to_v2_migrator = SaveV1ToV2MigratorScript.new(dependencies)
	_v2_to_v3_migrator = SaveV2ToV3MigratorScript.new(dependencies)
	_v3_validator = SaveV3ValidatorScript.new(dependencies)
	_farming_stage_resolver = FarmingStageResolverScript.new()
	_stage_repository = dependencies.get("stage_repository")
	_realm_layer_resolver = RealmLayerResolverScript.new(
		_dictionary_copy(dependencies.get("progression_config"))
	)


func build_save_data(runtime: Dictionary, saved_at_unix: int) -> Dictionary:
	var runtime_error := _runtime_error(runtime, false)
	if not runtime_error.is_empty():
		return _failure(ERROR_INVALID_RUNTIME, runtime_error)
	var character_state = runtime["character_state"]
	var session_state = runtime["session_state"]
	var wallet = runtime["wallet"]
	var inventory = runtime["inventory"]
	var loadout = runtime["loadout"]
	var slot_enhancement_state = runtime["slot_enhancement_state"]
	var auto_salvage_settings = runtime["auto_salvage_settings"]
	var equipment_instance_serial = runtime["equipment_instance_serial"]
	var cultivation_state = runtime["cultivation_state"]
	var collection_state = runtime["collection_state"]

	var profession_ids: Array[String] = _v2_validator.get_profession_ids()
	var character_snapshot_value: Variant = character_state.call(
		"save_snapshot", profession_ids
	)
	var progression_snapshot_value: Variant = session_state.call(
		"progression_snapshot"
	)
	var wallet_snapshot_value: Variant = wallet.call("to_dictionary")
	var inventory_items_value: Variant = inventory.call("get_items")
	var loadout_items_value: Variant = loadout.call("get_items_by_slot")
	var enhancement_snapshot_value: Variant = slot_enhancement_state.call(
		"levels_snapshot"
	)
	var settings_snapshot_value: Variant = auto_salvage_settings.call(
		"to_dictionary"
	)
	var next_serial_value: Variant = equipment_instance_serial.call(
		"next_serial_snapshot"
	)
	var cultivation_snapshot_value: Variant = cultivation_state.call("to_dictionary")
	var collection_snapshot_value: Variant = collection_state.call("to_dictionary")
	if (
		typeof(character_snapshot_value) != TYPE_DICTIONARY
		or typeof(progression_snapshot_value) != TYPE_DICTIONARY
		or typeof(wallet_snapshot_value) != TYPE_DICTIONARY
		or typeof(inventory_items_value) != TYPE_ARRAY
		or typeof(loadout_items_value) != TYPE_DICTIONARY
		or typeof(enhancement_snapshot_value) != TYPE_DICTIONARY
		or typeof(settings_snapshot_value) != TYPE_DICTIONARY
		or typeof(next_serial_value) != TYPE_INT
		or typeof(cultivation_snapshot_value) != TYPE_DICTIONARY
		or typeof(collection_snapshot_value) != TYPE_DICTIONARY
	):
		return _failure(ERROR_INVALID_RUNTIME, "Runtime snapshot shape is invalid")

	var instances: Array[Dictionary] = []
	var inventory_instance_ids: Array[String] = []
	for index in range((inventory_items_value as Array).size()):
		var item: Variant = (inventory_items_value as Array)[index]
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _failure(
				ERROR_INVALID_RUNTIME,
				"Inventory item %d is not an EquipmentInstance" % index
			)
		var item_snapshot_value: Variant = item.call("to_dictionary")
		if typeof(item_snapshot_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_RUNTIME, "Equipment snapshot is invalid")
		instances.append((item_snapshot_value as Dictionary).duplicate(true))
		inventory_instance_ids.append(String(item.instance_id))

	var loadout_items: Dictionary = loadout_items_value
	var loadout_snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		if not loadout_items.has(slot):
			return _failure(
				ERROR_INVALID_RUNTIME,
				"Loadout is missing slot '%s'" % EquipmentSlotScript.to_id(slot)
			)
		var item: Variant = loadout_items[slot]
		var slot_id := EquipmentSlotScript.to_id(slot)
		if item == null:
			loadout_snapshot[slot_id] = null
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _failure(
				ERROR_INVALID_RUNTIME,
				"Loadout slot '%s' contains invalid Equipment" % slot_id
			)
		var item_snapshot_value: Variant = item.call("to_dictionary")
		if typeof(item_snapshot_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_RUNTIME, "Equipment snapshot is invalid")
		instances.append((item_snapshot_value as Dictionary).duplicate(true))
		loadout_snapshot[slot_id] = String(item.instance_id)

	var document := {
		"save_version": SaveV3ValidatorScript.SAVE_VERSION,
		"saved_at_unix": saved_at_unix,
		"character": (character_snapshot_value as Dictionary).duplicate(true),
		"progression": (progression_snapshot_value as Dictionary).duplicate(true),
		"wallet": (wallet_snapshot_value as Dictionary).duplicate(true),
		"equipment": {
			"instances": instances,
			"inventory_instance_ids": inventory_instance_ids,
			"loadout": loadout_snapshot,
			"slot_enhancement_levels": (
				enhancement_snapshot_value as Dictionary
			).duplicate(true),
			"next_equipment_instance_serial": int(next_serial_value),
		},
		"cultivation": (
			cultivation_snapshot_value as Dictionary
		).duplicate(true),
		"collection": (collection_snapshot_value as Dictionary).duplicate(true),
		"gameplay_settings": (
			settings_snapshot_value as Dictionary
		).duplicate(true),
	}
	return _v3_validator.validate_and_normalize(document)


func encode_data(document: Variant) -> Dictionary:
	var validation: Dictionary = _validate_and_normalize_document(document)
	if not bool(validation.get("success", false)):
		return validation
	return _codec.encode(validation["data"])


func decode_and_validate(json_text: String) -> Dictionary:
	var decoded: Dictionary = _codec.decode(json_text)
	if not bool(decoded.get("success", false)):
		return decoded
	return _validate_and_normalize_document(decoded["data"])


func save_runtime(runtime: Dictionary, saved_at_unix: int = -1) -> Dictionary:
	if (
		not _recover_interrupted_replacement(_save_path)
		or not _recover_interrupted_replacement(_backup_path)
	):
		return _failure(
			ERROR_FILE_REPLACE_FAILED,
			"Unable to recover an interrupted prior file replacement"
		)
	var effective_saved_at := saved_at_unix
	if effective_saved_at < 0:
		effective_saved_at = floori(Time.get_unix_time_from_system())
	var build_result := build_save_data(runtime, effective_saved_at)
	if not bool(build_result.get("success", false)):
		return build_result
	var encode_result: Dictionary = _codec.encode(build_result["data"])
	if not bool(encode_result.get("success", false)):
		return encode_result
	var json_text := String(encode_result["json_text"])
	if not _write_verified_temporary(_temporary_path, json_text):
		_remove_if_exists(_temporary_path)
		return _failure(ERROR_FILE_WRITE_FAILED, "Unable to write verified temporary save")

	if FileAccess.file_exists(_save_path):
		var primary_text_result := _read_text_file(_save_path)
		if bool(primary_text_result.get("success", false)):
			var current_primary_validation := decode_and_validate(
				String(primary_text_result["text"])
			)
			if bool(current_primary_validation.get("success", false)):
				if not _write_verified_temporary(
					_backup_temporary_path, String(primary_text_result["text"])
				):
					_remove_if_exists(_temporary_path)
					_remove_if_exists(_backup_temporary_path)
					return _failure(
						ERROR_FILE_WRITE_FAILED,
						"Unable to preserve the previous valid save as backup"
					)
				if not _replace_file(_backup_temporary_path, _backup_path):
					_remove_if_exists(_temporary_path)
					_remove_if_exists(_backup_temporary_path)
					return _failure(
						ERROR_FILE_REPLACE_FAILED,
						"Unable to replace save.bak"
					)

	if not _replace_file(_temporary_path, _save_path):
		_remove_if_exists(_temporary_path)
		return _failure(ERROR_FILE_REPLACE_FAILED, "Unable to replace save.json")
	return {
		"success": true,
		"status": STATUS_SAVED,
		"error": "",
		"message": "",
		"saved_at_unix": effective_saved_at,
		"data": (build_result["data"] as Dictionary).duplicate(true),
	}


func load_data() -> Dictionary:
	if (
		not _recover_interrupted_replacement(_save_path)
		or not _recover_interrupted_replacement(_backup_path)
	):
		return _failure(
			ERROR_FILE_REPLACE_FAILED,
			"Unable to recover an interrupted prior file replacement"
		)
	if not FileAccess.file_exists(_save_path):
		return {
			"success": true,
			"status": STATUS_NEW_GAME,
			"error": "",
			"message": "",
			"recovered_from_backup": false,
			"data": {},
		}
	var primary_result := _load_path(_save_path)
	if bool(primary_result.get("success", false)):
		return {
			"success": true,
			"status": STATUS_LOADED,
			"error": "",
			"message": "",
			"recovered_from_backup": false,
			"data": (primary_result["data"] as Dictionary).duplicate(true),
		}
	var backup_result := _failure(ERROR_FILE_READ_FAILED, "save.bak does not exist")
	if FileAccess.file_exists(_backup_path):
		backup_result = _load_path(_backup_path)
		if bool(backup_result.get("success", false)):
			return {
				"success": true,
				"status": STATUS_RECOVERED_FROM_BACKUP,
				"error": "",
				"message": "",
				"recovered_from_backup": true,
				"primary_error": _error_snapshot(primary_result),
				"data": (backup_result["data"] as Dictionary).duplicate(true),
			}
	return {
		"success": false,
		"status": STATUS_FAILED,
		"error": String(primary_result.get("error", ERROR_FILE_READ_FAILED)),
		"message": "Primary and backup saves are unusable",
		"recovered_from_backup": false,
		"primary_error": _error_snapshot(primary_result),
		"backup_error": _error_snapshot(backup_result),
	}


func restore_data(document: Variant, runtime: Dictionary) -> Dictionary:
	var validation: Dictionary = _validate_and_normalize_document(document)
	if not bool(validation.get("success", false)):
		return validation
	var runtime_error := _runtime_error(runtime, true)
	if not runtime_error.is_empty():
		return _failure(ERROR_INVALID_RUNTIME, runtime_error)
	var normalized: Dictionary = validation["data"]
	var plan_result := _build_restore_plan(normalized)
	if not bool(plan_result.get("success", false)):
		return plan_result
	var before_result := _snapshot_runtime_for_rollback(runtime)
	if not bool(before_result.get("success", false)):
		return before_result
	var before: Dictionary = before_result["data"]
	var apply_error := _apply_restore_plan(runtime, plan_result["data"])
	if not apply_error.is_empty():
		var rollback_succeeded := _rollback_runtime(runtime, before)
		return {
			"success": false,
			"status": STATUS_FAILED,
			"error": ERROR_RESTORE_FAILED if rollback_succeeded else ERROR_ROLLBACK_FAILED,
			"message": apply_error,
			"rollback_succeeded": rollback_succeeded,
		}
	var committed_snapshot := build_save_data(runtime, int(normalized["saved_at_unix"]))
	if (
		not bool(committed_snapshot.get("success", false))
		or committed_snapshot.get("data") != normalized
	):
		var rollback_succeeded := _rollback_runtime(runtime, before)
		return {
			"success": false,
			"status": STATUS_FAILED,
			"error": ERROR_COMMIT_MISMATCH if rollback_succeeded else ERROR_ROLLBACK_FAILED,
			"message": "Restored runtime does not match the normalized Save v3 document",
			"rollback_succeeded": rollback_succeeded,
		}
	return {
		"success": true,
		"status": STATUS_LOADED,
		"error": "",
		"message": "",
		"data": normalized.duplicate(true),
	}


func _build_restore_plan(normalized: Dictionary) -> Dictionary:
	var progression: Dictionary = normalized["progression"]
	var runtime_stage_result: Dictionary = (
		_farming_stage_resolver.resolve_runtime_stage(
			progression, _stage_repository
		)
	)
	if not bool(runtime_stage_result.get("success", false)):
		return _failure(
			ERROR_RESTORE_FAILED,
			String(runtime_stage_result.get("message", "Invalid progression restore target")),
		)
	var equipment: Dictionary = normalized["equipment"]
	var instances_by_id: Dictionary = {}
	for instance_value in equipment["instances"] as Array:
		var instance: Dictionary = instance_value
		var equipment_instance = EquipmentInstanceScript.new(
			String(instance["instance_id"]),
			String(instance["template_id"]),
			int(instance["item_level"]),
			EquipmentRarityScript.from_id(String(instance["rarity"])),
			(instance["main_stats"] as Dictionary).duplicate(true),
			_typed_dictionary_array(instance["affixes"]),
			String(instance["legendary_rule_id"]),
			bool(instance["locked"])
		)
		instances_by_id[String(instance["instance_id"])] = equipment_instance
	var inventory_items: Array = []
	for instance_id_value in equipment["inventory_instance_ids"] as Array:
		inventory_items.append(instances_by_id[String(instance_id_value)])
	var loadout_items: Dictionary = {}
	var saved_loadout: Dictionary = equipment["loadout"]
	for slot in EquipmentSlotScript.all_values():
		var instance_id_value: Variant = saved_loadout[EquipmentSlotScript.to_id(slot)]
		loadout_items[slot] = (
			null
			if instance_id_value == null
			else instances_by_id[String(instance_id_value)]
		)
	var realm_mapping: Dictionary = _realm_layer_resolver.resolve(
		int((normalized["character"] as Dictionary)["global_layer"])
	)
	if realm_mapping.is_empty():
		return _failure(ERROR_RESTORE_FAILED, "Saved global_layer cannot be resolved")
	return _success(
		{
			"character": (normalized["character"] as Dictionary).duplicate(true),
			"realm_mapping": realm_mapping,
			"progression": progression.duplicate(true),
			"runtime_stage_number": int(runtime_stage_result["stage_number"]),
			"wallet": (normalized["wallet"] as Dictionary).duplicate(true),
			"inventory_items": inventory_items,
			"loadout_items": loadout_items,
			"slot_enhancement_levels": (
				equipment["slot_enhancement_levels"] as Dictionary
			).duplicate(true),
			"auto_salvage_settings": (
				normalized["gameplay_settings"] as Dictionary
			).duplicate(true),
			"cultivation": (
				normalized["cultivation"] as Dictionary
			).duplicate(true),
			"collection": (
				normalized["collection"] as Dictionary
			).duplicate(true),
			"next_equipment_instance_serial": int(
				equipment["next_equipment_instance_serial"]
			),
		}
	)


func _snapshot_runtime_for_rollback(runtime: Dictionary) -> Dictionary:
	var profession_ids: Array[String] = _v2_validator.get_profession_ids()
	var character_value: Variant = runtime["character_state"].call(
		"save_snapshot", profession_ids
	)
	var session_restore_value: Variant = runtime["session_state"].call(
		"save_restore_snapshot"
	)
	var wallet_value: Variant = runtime["wallet"].call("to_dictionary")
	var inventory_value: Variant = runtime["inventory"].call("get_items")
	var loadout_value: Variant = runtime["loadout"].call("get_items_by_slot")
	var enhancement_value: Variant = runtime["slot_enhancement_state"].call(
		"levels_snapshot"
	)
	var settings_value: Variant = runtime["auto_salvage_settings"].call(
		"to_dictionary"
	)
	var serial_value: Variant = runtime["equipment_instance_serial"].call(
		"next_serial_snapshot"
	)
	var cultivation_value: Variant = runtime["cultivation_state"].call(
		"to_dictionary"
	)
	var collection_value: Variant = runtime["collection_state"].call(
		"to_dictionary"
	)
	if (
		typeof(character_value) != TYPE_DICTIONARY
		or typeof(session_restore_value) != TYPE_DICTIONARY
		or typeof(wallet_value) != TYPE_DICTIONARY
		or typeof(inventory_value) != TYPE_ARRAY
		or typeof(loadout_value) != TYPE_DICTIONARY
		or typeof(enhancement_value) != TYPE_DICTIONARY
		or typeof(settings_value) != TYPE_DICTIONARY
		or typeof(serial_value) != TYPE_INT
		or typeof(cultivation_value) != TYPE_DICTIONARY
		or typeof(collection_value) != TYPE_DICTIONARY
	):
		return _failure(ERROR_INVALID_RUNTIME, "Unable to snapshot runtime before restore")
	var character: Dictionary = character_value
	var realm_mapping: Dictionary = _realm_layer_resolver.resolve(
		int(character.get("global_layer", 0))
	)
	if realm_mapping.is_empty():
		return _failure(ERROR_INVALID_RUNTIME, "Current runtime global_layer is invalid")
	return _success(
		{
			"character": character.duplicate(true),
			"realm_mapping": realm_mapping,
			"session_restore_snapshot": (
				session_restore_value as Dictionary
			).duplicate(true),
			"wallet": (wallet_value as Dictionary).duplicate(true),
			"inventory_items": (inventory_value as Array).duplicate(),
			"loadout_items": (loadout_value as Dictionary).duplicate(),
			"slot_enhancement_levels": (
				enhancement_value as Dictionary
			).duplicate(true),
			"auto_salvage_settings": (
				settings_value as Dictionary
			).duplicate(true),
			"cultivation": (cultivation_value as Dictionary).duplicate(true),
			"collection": (collection_value as Dictionary).duplicate(true),
			"next_equipment_instance_serial": int(serial_value),
		}
	)


func _apply_restore_plan(runtime: Dictionary, plan: Dictionary) -> String:
	if not bool(runtime["character_state"].call(
		"restore_save_snapshot", plan["character"], plan["realm_mapping"]
	)):
		return "Character restore failed"
	if not bool(runtime["session_state"].call(
		"restore_progression_snapshot",
		plan["progression"],
		_stage_repository,
		plan["runtime_stage_number"]
	)):
		return "Progression restore failed"
	if not bool(runtime["wallet"].call("restore_snapshot", plan["wallet"])):
		return "ResourceWallet restore failed"
	if not bool(runtime["inventory"].call("restore_snapshot", plan["inventory_items"])):
		return "EquipmentInventory restore failed"
	if not bool(runtime["loadout"].call("restore_snapshot", plan["loadout_items"])):
		return "EquipmentLoadout restore failed"
	if not bool(runtime["slot_enhancement_state"].call(
		"restore_snapshot", plan["slot_enhancement_levels"]
	)):
		return "SlotEnhancementState restore failed"
	if not bool(runtime["auto_salvage_settings"].call(
		"restore_snapshot", plan["auto_salvage_settings"]
	)):
		return "AutoSalvageSettings restore failed"
	if not bool(runtime["cultivation_state"].call(
		"restore_snapshot", plan["cultivation"]
	)):
		return "CultivationDomainState restore failed"
	if not bool(runtime["collection_state"].call(
		"restore_snapshot", plan["collection"]
	)):
		return "CollectionState restore failed"
	if not bool(runtime["equipment_instance_serial"].call(
		"restore_snapshot", plan["next_equipment_instance_serial"]
	)):
		return "Equipment instance serial restore failed"
	return ""


func _rollback_runtime(runtime: Dictionary, before: Dictionary) -> bool:
	var success := true
	success = bool(runtime["character_state"].call(
		"restore_save_snapshot", before["character"], before["realm_mapping"]
	)) and success
	success = bool(runtime["session_state"].call(
		"restore_save_rollback_snapshot", before["session_restore_snapshot"]
	)) and success
	success = bool(runtime["wallet"].call(
		"restore_snapshot", before["wallet"]
	)) and success
	success = bool(runtime["inventory"].call(
		"restore_snapshot", before["inventory_items"]
	)) and success
	success = bool(runtime["loadout"].call(
		"restore_snapshot", before["loadout_items"]
	)) and success
	success = bool(runtime["slot_enhancement_state"].call(
		"restore_snapshot", before["slot_enhancement_levels"]
	)) and success
	success = bool(runtime["auto_salvage_settings"].call(
		"restore_snapshot", before["auto_salvage_settings"]
	)) and success
	success = bool(runtime["cultivation_state"].call(
		"restore_snapshot", before["cultivation"]
	)) and success
	success = bool(runtime["collection_state"].call(
		"restore_snapshot", before["collection"]
	)) and success
	success = bool(runtime["equipment_instance_serial"].call(
		"restore_snapshot", before["next_equipment_instance_serial"]
	)) and success
	return success


func _runtime_error(runtime: Dictionary, require_restore: bool) -> String:
	var required := {
		"character_state": ["save_snapshot"],
		"session_state": ["progression_snapshot"],
		"wallet": ["to_dictionary"],
		"inventory": ["get_items"],
		"loadout": ["get_items_by_slot"],
		"slot_enhancement_state": ["levels_snapshot"],
		"auto_salvage_settings": ["to_dictionary"],
		"equipment_instance_serial": ["next_serial_snapshot"],
		"cultivation_state": ["to_dictionary"],
		"collection_state": ["to_dictionary"],
	}
	if require_restore:
		required["character_state"].append("restore_save_snapshot")
		required["session_state"].append("restore_progression_snapshot")
		required["session_state"].append("save_restore_snapshot")
		required["session_state"].append("restore_save_rollback_snapshot")
		required["wallet"].append("restore_snapshot")
		required["inventory"].append("restore_snapshot")
		required["loadout"].append("restore_snapshot")
		required["slot_enhancement_state"].append("restore_snapshot")
		required["auto_salvage_settings"].append("restore_snapshot")
		required["equipment_instance_serial"].append("restore_snapshot")
		required["cultivation_state"].append("restore_snapshot")
		required["collection_state"].append("restore_snapshot")
	for dependency_id in required:
		if not runtime.has(dependency_id):
			return "Missing runtime dependency '%s'" % dependency_id
		if not _object_has_methods(runtime[dependency_id], required[dependency_id]):
			return "Runtime dependency '%s' is incompatible" % dependency_id
	return ""


func _validate_and_normalize_document(document: Variant) -> Dictionary:
	if typeof(document) != TYPE_DICTIONARY:
		return _v3_validator.validate_and_normalize(document)
	var source: Dictionary = document
	if not source.has("save_version"):
		return _v3_validator.validate_and_normalize(source)
	var version_value: Variant = source.get("save_version")
	if typeof(version_value) != TYPE_INT and typeof(version_value) != TYPE_FLOAT:
		return {
			"success": false,
			"error": SaveV2ValidatorScript.ERROR_INVALID_VALUE,
			"path": "save_version",
			"message": "save_version must be an integer",
		}
	var numeric_version := float(version_value)
	if (
		not is_finite(numeric_version)
		or numeric_version != floor(numeric_version)
		or numeric_version < 0.0
		or numeric_version > float(SaveV1ValidatorScript.MAX_SAFE_JSON_INTEGER)
	):
		return {
			"success": false,
			"error": SaveV2ValidatorScript.ERROR_INVALID_VALUE,
			"path": "save_version",
			"message": "save_version must be a JSON-safe integer",
		}
	match int(version_value):
		SaveV1ValidatorScript.SAVE_VERSION:
			var v2_result: Dictionary = _v1_to_v2_migrator.migrate(source)
			if not bool(v2_result.get("success", false)):
				return v2_result
			return _v2_to_v3_migrator.migrate(v2_result["data"])
		SaveV2ValidatorScript.SAVE_VERSION:
			return _v2_to_v3_migrator.migrate(source)
		SaveV3ValidatorScript.SAVE_VERSION:
			return _v3_validator.validate_and_normalize(source)
		_:
			return {
				"success": false,
				"error": SaveV2ValidatorScript.ERROR_UNSUPPORTED_VERSION,
				"path": "save_version",
				"message": "Unsupported save_version %d" % int(version_value),
			}


func _load_path(path: String) -> Dictionary:
	var read_result := _read_text_file(path)
	if not bool(read_result.get("success", false)):
		return read_result
	return decode_and_validate(String(read_result["text"]))


func _read_text_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _failure(
			ERROR_FILE_READ_FAILED,
			"Unable to read '%s' (error %d)" % [path, FileAccess.get_open_error()]
		)
	var text := file.get_as_text()
	var file_error := file.get_error()
	file.close()
	if file_error != OK:
		return _failure(
			ERROR_FILE_READ_FAILED,
			"Unable to finish reading '%s' (error %d)" % [path, file_error]
		)
	return {"success": true, "error": "", "message": "", "text": text}


func _write_verified_temporary(path: String, text: String) -> bool:
	if not _ensure_parent_directory(path):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	var file_error := file.get_error()
	file.close()
	if file_error != OK:
		return false
	var verification := _load_path(path)
	return bool(verification.get("success", false))


func _replace_file(temporary_path: String, target_path: String) -> bool:
	var temporary_absolute := ProjectSettings.globalize_path(temporary_path)
	var target_absolute := ProjectSettings.globalize_path(target_path)
	var old_absolute := target_absolute + ".replace_old"
	if not FileAccess.file_exists(temporary_path):
		return false
	if FileAccess.file_exists(old_absolute):
		if FileAccess.file_exists(target_path):
			if DirAccess.remove_absolute(old_absolute) != OK:
				return false
		elif DirAccess.rename_absolute(old_absolute, target_absolute) != OK:
			return false
	var moved_old := false
	if FileAccess.file_exists(target_path):
		if DirAccess.rename_absolute(target_absolute, old_absolute) != OK:
			return false
		moved_old = true
	if DirAccess.rename_absolute(temporary_absolute, target_absolute) != OK:
		if moved_old:
			DirAccess.rename_absolute(old_absolute, target_absolute)
		return false
	if moved_old and FileAccess.file_exists(old_absolute):
		DirAccess.remove_absolute(old_absolute)
	return true


func _recover_interrupted_replacement(target_path: String) -> bool:
	var target_absolute := ProjectSettings.globalize_path(target_path)
	var old_absolute := target_absolute + ".replace_old"
	if not FileAccess.file_exists(old_absolute):
		return true
	if FileAccess.file_exists(target_path):
		return DirAccess.remove_absolute(old_absolute) == OK
	return DirAccess.rename_absolute(old_absolute, target_absolute) == OK


func _ensure_parent_directory(path: String) -> bool:
	var parent_absolute := ProjectSettings.globalize_path(path.get_base_dir())
	return DirAccess.make_dir_recursive_absolute(parent_absolute) in [OK, ERR_ALREADY_EXISTS]


func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _typed_dictionary_array(value: Variant) -> Array[Dictionary]:
	var typed: Array[Dictionary] = []
	if typeof(value) != TYPE_ARRAY:
		return typed
	for entry_value in value as Array:
		if typeof(entry_value) == TYPE_DICTIONARY:
			typed.append((entry_value as Dictionary).duplicate(true))
	return typed


static func _error_snapshot(result: Dictionary) -> Dictionary:
	return {
		"error": String(result.get("error", "")),
		"path": String(result.get("path", "")),
		"message": String(result.get("message", "")),
	}


static func _success(data: Variant) -> Dictionary:
	return {
		"success": true,
		"error": "",
		"message": "",
		"data": data,
	}


static func _failure(error_id: String, message: String) -> Dictionary:
	return {
		"success": false,
		"status": STATUS_FAILED,
		"error": error_id,
		"message": message,
	}


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
