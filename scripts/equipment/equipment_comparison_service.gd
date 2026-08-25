class_name EquipmentComparisonService
extends RefCounted

const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const CORE_STAT_FIELDS := [
	"hp",
	"atk",
	"def",
	"aps",
	"crit_rate",
	"crit_damage_multiplier",
	"penetration",
	"haste",
]
const BUILD_MODIFIER_FIELDS := [
	"basic_attack_damage_multiplier",
	"skill_damage_multiplier",
	"burn_damage_multiplier",
	"boss_damage_multiplier",
	"full_hp_damage_multiplier",
	"low_hp_damage_multiplier",
	"crit_heal_max_hp_ratio",
]

var last_error: String = ""

var _character_state
var _equipment_loadout
var _equipment_repository
var _affix_repository
var _equipment_stat_aggregator
var _slot_enhancement_state
var _cultivation_state
var _cultivation_contribution_calculator
var _combat_math
var _core_stats_config: Dictionary = {}
var _professions_config: Dictionary = {}


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_equipment_loadout = dependencies.get("equipment_loadout")
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_equipment_stat_aggregator = dependencies.get("equipment_stat_aggregator")
	_slot_enhancement_state = dependencies.get("slot_enhancement_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_cultivation_contribution_calculator = dependencies.get(
		"cultivation_contribution_calculator"
	)
	_combat_math = dependencies.get("combat_math")
	_core_stats_config = _dictionary_copy(dependencies.get("core_stats"))
	_professions_config = _dictionary_copy(dependencies.get("professions"))


func is_valid() -> bool:
	return (
		_object_has_methods(
			_character_state, ["foundation_snapshot", "to_dictionary"]
		)
		and _object_has_methods(
			_equipment_loadout, ["get_items_by_slot", "get_item"]
		)
		and _object_has_methods(
			_equipment_repository, ["is_valid", "get_template"]
		)
		and bool(_equipment_repository.call("is_valid"))
		and _object_has_methods(_affix_repository, ["is_valid", "get_affix"])
		and bool(_affix_repository.call("is_valid"))
		and _object_has_methods(
			_equipment_stat_aggregator,
			[
				"is_valid",
				"aggregate",
				"get_last_error",
				"uses_slot_enhancement_state",
			]
		)
		and bool(_equipment_stat_aggregator.call("is_valid"))
		and _object_has_methods(
			_slot_enhancement_state, ["is_valid", "levels_snapshot"]
		)
		and bool(_slot_enhancement_state.call("is_valid"))
		and bool(
			_equipment_stat_aggregator.call(
				"uses_slot_enhancement_state", _slot_enhancement_state
			)
		)
		and _object_has_methods(_combat_math, ["battle_power"])
		and not _core_stats_config.is_empty()
		and not _professions_config.is_empty()
		and _cultivation_dependencies_are_valid()
	)


func preview(candidate_equipment) -> Dictionary:
	last_error = ""
	if not is_valid():
		return _fail("EquipmentComparisonService dependencies are invalid")
	var enhancement_snapshot := _enhancement_snapshot()
	if enhancement_snapshot.is_empty():
		return _fail("SlotEnhancementState returned an invalid snapshot")
	if not EquipmentInventoryScript.is_equipment_instance(candidate_equipment):
		return _fail("candidate equipment is not an EquipmentInstance")
	var instance_id := String(candidate_equipment.instance_id)
	var template_id := String(candidate_equipment.template_id)
	if instance_id.is_empty() or template_id.is_empty():
		return _fail("candidate equipment has an invalid identity")
	var template = _equipment_repository.call("get_template", template_id)
	if template == null or String(template.id) != template_id:
		return _fail("candidate equipment has an unknown Template")
	var target_slot := int(template.slot)
	if not EquipmentSlotScript.is_valid(target_slot):
		return _fail("candidate equipment has an invalid slot")

	var current_contribution := _aggregate(_equipment_loadout, "current Loadout")
	if current_contribution.is_empty():
		return {}
	if _enhancement_snapshot() != enhancement_snapshot:
		return _fail("current Loadout aggregation mutated SlotEnhancementState")
	var cultivation_contribution_value: Variant = _cultivation_contribution()
	if cultivation_contribution_value == null:
		return _fail("Cultivation contribution calculation failed")
	var cultivation_contribution: Dictionary = cultivation_contribution_value
	var current_final_stats := StatCalculatorScript.calculate(
		_character_state,
		_core_stats_config,
		_professions_config,
		current_contribution,
		cultivation_contribution,
	)
	if current_final_stats.is_empty():
		return _fail("current FinalCombatStats calculation failed")

	var preview_loadout = _create_preview_loadout(target_slot, candidate_equipment)
	if preview_loadout == null:
		return {}
	var preview_contribution := _aggregate(preview_loadout, "preview Loadout")
	if preview_contribution.is_empty():
		return {}
	if _enhancement_snapshot() != enhancement_snapshot:
		return _fail("preview Loadout aggregation mutated SlotEnhancementState")
	var preview_final_stats := StatCalculatorScript.calculate(
		_character_state,
		_core_stats_config,
		_professions_config,
		preview_contribution,
		cultivation_contribution,
	)
	if preview_final_stats.is_empty():
		return _fail("preview FinalCombatStats calculation failed")

	var current_battle_power := int(
		_combat_math.call("battle_power", current_final_stats)
	)
	var preview_battle_power := int(
		_combat_math.call("battle_power", preview_final_stats)
	)
	return {
		"slot": target_slot,
		"current_equipment": _equipment_loadout.call("get_item", target_slot),
		"candidate_equipment": candidate_equipment,
		"current_final_stats": current_final_stats.duplicate(true),
		"preview_final_stats": preview_final_stats.duplicate(true),
		"stat_deltas": _calculate_deltas(
			current_final_stats, preview_final_stats, CORE_STAT_FIELDS
		),
		"build_modifier_deltas": _calculate_deltas(
			current_final_stats, preview_final_stats, BUILD_MODIFIER_FIELDS
		),
		"current_battle_power": current_battle_power,
		"preview_battle_power": preview_battle_power,
		"battle_power_delta": preview_battle_power - current_battle_power,
	}


func get_last_error() -> String:
	return last_error


func _cultivation_dependencies_are_valid() -> bool:
	if _cultivation_state == null and _cultivation_contribution_calculator == null:
		return true
	return (
		_object_has_methods(_cultivation_state, ["to_dictionary"])
		and _object_has_methods(_cultivation_contribution_calculator, ["calculate"])
	)


func _cultivation_contribution() -> Variant:
	if _cultivation_state == null and _cultivation_contribution_calculator == null:
		return {}
	var cultivation_value: Variant = _cultivation_state.call("to_dictionary")
	if typeof(cultivation_value) != TYPE_DICTIONARY:
		return null
	var contribution_value: Variant = _cultivation_contribution_calculator.call(
		"calculate", (cultivation_value as Dictionary).duplicate(true)
	)
	if (
		typeof(contribution_value) != TYPE_DICTIONARY
		or (contribution_value as Dictionary).is_empty()
	):
		return null
	return (contribution_value as Dictionary).duplicate(true)


func uses_slot_enhancement_state(slot_enhancement_state) -> bool:
	return (
		_slot_enhancement_state != null
		and _slot_enhancement_state == slot_enhancement_state
		and _object_has_methods(
			_equipment_stat_aggregator, ["uses_slot_enhancement_state"]
		)
		and bool(
			_equipment_stat_aggregator.call(
				"uses_slot_enhancement_state", slot_enhancement_state
			)
		)
	)


func _create_preview_loadout(target_slot: int, candidate_equipment):
	var items_value: Variant = _equipment_loadout.call("get_items_by_slot")
	if typeof(items_value) != TYPE_DICTIONARY:
		_fail("current Loadout returned an invalid slot collection")
		return null
	var items_by_slot: Dictionary = items_value
	var preview_loadout = EquipmentLoadoutScript.new()
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			_fail("current Loadout is missing a formal slot")
			return null
		if slot == target_slot:
			continue
		var item: Variant = items_by_slot[slot]
		if item == null:
			continue
		if not preview_loadout.call("_set_item_for_transfer", slot, item):
			_fail("failed to create detached current Loadout snapshot")
			return null
	if not preview_loadout.call(
		"_set_item_for_transfer", target_slot, candidate_equipment
	):
		_fail("failed to place candidate in detached preview Loadout")
		return null
	return preview_loadout


func _aggregate(loadout, label: String) -> Dictionary:
	var contribution_value: Variant = _equipment_stat_aggregator.call(
		"aggregate", loadout
	)
	if (
		typeof(contribution_value) != TYPE_DICTIONARY
		or (contribution_value as Dictionary).is_empty()
	):
		var aggregation_error := String(
			_equipment_stat_aggregator.call("get_last_error")
		)
		if aggregation_error.is_empty():
			aggregation_error = "%s aggregation failed" % label
		_fail(aggregation_error)
		return {}
	return (contribution_value as Dictionary).duplicate(true)


func _enhancement_snapshot() -> Dictionary:
	var snapshot_value: Variant = _slot_enhancement_state.call(
		"levels_snapshot"
	)
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


static func _calculate_deltas(
	current_stats: Dictionary, preview_stats: Dictionary, field_ids: Array
) -> Dictionary:
	var deltas: Dictionary = {}
	for field_id_value in field_ids:
		var field_id := String(field_id_value)
		deltas[field_id] = (
			float(preview_stats.get(field_id, 0.0))
			- float(current_stats.get(field_id, 0.0))
		)
	return deltas


func _fail(message: String) -> Dictionary:
	last_error = message
	return {}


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
