class_name DebugEquipmentService
extends RefCounted

const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")

var last_error: String = ""

var _equipment_repository
var _affix_repository
var _equipment_generator
var _inventory
var _loadout
var _manager
var _resource_wallet
var _slot_enhancement_state
var _slot_enhancement_service
var _feature_unlock_resolver
var _character_state
var _auto_salvage_settings
var _auto_salvage_service
var _next_serial: int = 1


func _init(dependencies: Dictionary = {}) -> void:
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_equipment_generator = dependencies.get("equipment_generator")
	_inventory = dependencies.get("equipment_inventory")
	_loadout = dependencies.get("equipment_loadout")
	_manager = dependencies.get("equipment_manager")
	_resource_wallet = dependencies.get("resource_wallet")
	_slot_enhancement_state = dependencies.get("slot_enhancement_state")
	_slot_enhancement_service = dependencies.get("slot_enhancement_service")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_character_state = dependencies.get("character_state")
	_auto_salvage_settings = dependencies.get("auto_salvage_settings")
	_auto_salvage_service = dependencies.get("auto_salvage_service")


func is_valid() -> bool:
	return (
		_object_has_methods(
			_equipment_repository,
			["is_valid", "get_template", "get_quality"]
		)
		and bool(_equipment_repository.call("is_valid"))
		and _object_has_methods(_affix_repository, ["is_valid", "get_tier"])
		and bool(_affix_repository.call("is_valid"))
		and _object_has_methods(
			_equipment_generator,
			["is_valid", "validate_generation", "generate", "get_last_error"]
		)
		and bool(_equipment_generator.call("is_valid"))
		and _object_has_methods(
			_inventory, ["has_item", "add_item", "get_last_error"]
		)
		and _object_has_methods(_loadout, ["has_instance_id"])
	)


func is_m6_valid() -> bool:
	return (
		is_valid()
		and _object_has_methods(_manager, ["equip", "get_last_error"])
		and _object_has_methods(
			_resource_wallet, ["get_material", "can_apply_delta", "apply_delta"]
		)
		and _object_has_methods(
			_slot_enhancement_state,
			["is_valid", "get_level_bounds", "levels_snapshot", "_restore_levels"],
		)
		and bool(_slot_enhancement_state.call("is_valid"))
		and _object_has_methods(_slot_enhancement_service, ["evaluate", "enhance"])
		and _object_has_methods(
			_feature_unlock_resolver, ["is_valid", "get_requirement", "resolve"]
		)
		and bool(_feature_unlock_resolver.call("is_valid"))
		and _object_has_property(_character_state, "global_layer")
		and _object_has_methods(
			_auto_salvage_settings, ["is_valid", "is_safe_common_enabled"]
		)
		and bool(_auto_salvage_settings.call("is_valid"))
		and _object_has_methods(
			_auto_salvage_service, ["request_safe_common_enabled"]
		)
	)


func m6_snapshot() -> Dictionary:
	if not is_m6_valid():
		return {}
	return {
		"equipment_essence": int(
			_resource_wallet.call("get_material", "equipment_essence")
		),
		"slot_levels": _slot_enhancement_state.call("levels_snapshot"),
		"global_layer": int(_character_state.get("global_layer")),
		"safe_common_enabled": bool(
			_auto_salvage_settings.call("is_safe_common_enabled")
		),
	}


func set_equipment_essence(target_amount: int) -> bool:
	last_error = ""
	if not is_m6_valid() or target_amount < 0:
		return _fail_bool("Invalid Equipment Essence Debug target")
	var current := int(_resource_wallet.call("get_material", "equipment_essence"))
	var delta := {
		"gold": 0,
		"materials": {"equipment_essence": target_amount - current},
	}
	if (
		not bool(_resource_wallet.call("can_apply_delta", delta))
		or not bool(_resource_wallet.call("apply_delta", delta))
		or int(_resource_wallet.call("get_material", "equipment_essence")) != target_amount
	):
		return _fail_bool("Equipment Essence Debug Wallet mutation failed")
	return true


func set_slot_level(slot: int, level: int) -> bool:
	last_error = ""
	if not is_m6_valid() or not EquipmentSlotScript.is_valid(slot):
		return _fail_bool("Invalid Slot Enhancement Debug target")
	var before_value: Variant = _slot_enhancement_state.call("levels_snapshot")
	if typeof(before_value) != TYPE_DICTIONARY:
		return _fail_bool("Slot Enhancement snapshot unavailable")
	var before: Dictionary = before_value
	var bounds: Dictionary = _slot_enhancement_state.call("get_level_bounds")
	if level < int(bounds.get("minimum", 0)) or level > int(bounds.get("maximum", -1)):
		return _fail_bool("Slot Enhancement level is outside formal bounds")
	var expected := before.duplicate(true)
	expected[EquipmentSlotScript.to_id(slot)] = level
	if (
		not bool(_slot_enhancement_state.call("_restore_levels", expected))
		or _slot_enhancement_state.call("levels_snapshot") != expected
	):
		_slot_enhancement_state.call("_restore_levels", before)
		return _fail_bool("Slot Enhancement Debug mutation failed")
	return true


func request_safe_common_enabled(enabled: bool) -> bool:
	last_error = ""
	if not is_m6_valid():
		return _fail_bool("M6 Debug dependencies are unavailable")
	var result = _auto_salvage_service.call("request_safe_common_enabled", enabled)
	if not _object_has_methods(result, ["is_success", "to_dictionary"]):
		return _fail_bool("Auto Salvage setting returned an invalid result")
	if not bool(result.call("is_success")):
		var data: Dictionary = result.call("to_dictionary")
		return _fail_bool(
			"Auto Salvage setting rejected: %s" % String(data.get("error", "unknown"))
		)
	return true


func create_safe_common_fixture():
	return _create_common_policy_fixture(true)


func create_keep_common_fixture():
	return _create_common_policy_fixture(false)


func generate_to_inventory(
	template_id: String, item_level: int, rarity: int, seed_value: int
):
	last_error = ""
	if not is_valid():
		return _fail("Debug equipment dependencies are unavailable or invalid")
	if template_id.is_empty():
		return _fail("Debug equipment template_id must not be empty")
	var template = _equipment_repository.call("get_template", template_id)
	if template == null:
		return _fail("Unknown Debug equipment template '%s'" % template_id)
	if not EquipmentRarityScript.is_valid(rarity):
		return _fail("Invalid Debug equipment rarity %d" % rarity)
	if (_equipment_repository.call("get_quality", rarity) as Dictionary).is_empty():
		return _fail("Debug equipment rarity is unavailable in formal config")
	var validation_error := String(
		_equipment_generator.call(
			"validate_generation", template, item_level, rarity
		)
	)
	if not validation_error.is_empty():
		return _fail(validation_error)

	var instance_id := _next_available_instance_id(
		template_id, item_level, rarity, seed_value
	)
	var debug_rng = GameRNGScript.new(seed_value)
	var generated = _equipment_generator.call(
		"generate",
		instance_id,
		template,
		item_level,
		rarity,
		debug_rng,
	)
	if generated == null:
		var generation_error := String(
			_equipment_generator.call("get_last_error")
		)
		return _fail(
			generation_error
			if not generation_error.is_empty()
			else "Debug equipment generation failed"
		)
	if not bool(_inventory.call("add_item", generated)):
		var inventory_error := String(_inventory.call("get_last_error"))
		return _fail(
			inventory_error
			if not inventory_error.is_empty()
			else "Debug equipment Inventory insert failed"
		)
	return generated


func get_last_error() -> String:
	return last_error


func _next_available_instance_id(
	template_id: String, item_level: int, rarity: int, seed_value: int
) -> String:
	var rarity_id := EquipmentRarityScript.to_id(rarity)
	while true:
		var candidate := "debug-%s-%d-%s-%d-%d" % [
			template_id,
			item_level,
			rarity_id,
			seed_value,
			_next_serial,
		]
		_next_serial += 1
		if (
			not bool(_inventory.call("has_item", candidate))
			and not bool(_loadout.call("has_instance_id", candidate))
		):
			return candidate
	return ""


func _create_common_policy_fixture(should_be_safe: bool):
	last_error = ""
	if not is_m6_valid():
		return _fail("M6 Debug dependencies are unavailable")
	var template_ids_value: Variant = _equipment_repository.call("get_template_ids")
	if typeof(template_ids_value) != TYPE_ARRAY or (template_ids_value as Array).is_empty():
		return _fail("Formal Equipment templates are unavailable")
	var template_id := String((template_ids_value as Array)[0])
	var template = _equipment_repository.call("get_template", template_id)
	if template == null or not EquipmentSlotScript.is_valid(int(template.slot)):
		return _fail("Formal Equipment fixture slot is unavailable")
	var slot := int(template.slot)
	var equipped = _loadout.call("get_item", slot)
	if equipped == null:
		var baseline_id := _next_fixture_instance_id("baseline")
		var baseline = EquipmentInstanceScript.new(
			baseline_id,
			template_id,
			1,
			EquipmentRarityScript.RARE,
			{"hp": 100.0, "atk": 100.0, "def": 100.0},
			[],
		)
		if not bool(_inventory.call("add_item", baseline)):
			return _fail("Safe Common baseline could not enter live Inventory")
		if not bool(_manager.call("equip", baseline_id)):
			return _fail("Safe Common baseline could not equip through EquipmentManager")
		equipped = baseline
	var equipped_stats_value: Variant = equipped.main_stats
	if typeof(equipped_stats_value) != TYPE_DICTIONARY:
		return _fail("Equipped fixture has invalid raw main_stats")
	var equipped_stats: Dictionary = equipped_stats_value
	for stat_id in ["hp", "atk", "def"]:
		if not equipped_stats.has(stat_id):
			return _fail("Equipped fixture lacks formal raw main_stats")
	var candidate_stats := {
		"hp": maxf(0.0, float(equipped_stats["hp"]) - 1.0),
		"atk": maxf(0.0, float(equipped_stats["atk"]) - 1.0),
		"def": maxf(0.0, float(equipped_stats["def"]) - 1.0),
	}
	if not should_be_safe:
		candidate_stats["atk"] = float(equipped_stats["atk"]) + 1.0
	var candidate = EquipmentInstanceScript.new(
		_next_fixture_instance_id("safe" if should_be_safe else "keep"),
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		candidate_stats,
		[],
	)
	if not bool(_inventory.call("add_item", candidate)):
		return _fail("Common policy fixture could not enter live Inventory")
	return candidate


func _next_fixture_instance_id(kind: String) -> String:
	while true:
		var candidate := "debug-m6-%s-%d" % [kind, _next_serial]
		_next_serial += 1
		if (
			not bool(_inventory.call("has_item", candidate))
			and not bool(_loadout.call("has_instance_id", candidate))
		):
			return candidate
	return ""


func _fail(message: String):
	last_error = message
	return null


func _fail_bool(message: String) -> bool:
	last_error = message
	return false


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true


static func _object_has_property(value: Variant, property_name: String) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for property_data in value.get_property_list():
		if String(property_data.get("name", "")) == property_name:
			return true
	return false
