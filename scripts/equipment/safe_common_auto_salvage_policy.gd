class_name SafeCommonAutoSalvagePolicy
extends RefCounted

const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EvaluationScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_evaluation.gd"
)

const REASON_ELIGIBLE := "eligible"
const REASON_NOT_NEWLY_COLLECTED := "not_newly_collected"
const REASON_OWNERSHIP_UNCERTAIN := "ownership_uncertain"
const REASON_INVALID_CANDIDATE := "invalid_candidate"
const REASON_NOT_COMMON := "not_common"
const REASON_EMPTY_SLOT := "empty_slot"
const REASON_INVALID_EQUIPPED_ITEM := "invalid_equipped_item"
const REASON_SLOT_MISMATCH := "slot_mismatch"
const REASON_MAIN_STATS_UNCERTAIN := "main_stats_uncertain"
const REASON_CANDIDATE_MAIN_STAT_HIGHER := "candidate_main_stat_higher"

const FORMAL_MAIN_STAT_IDS := ["atk", "hp", "def"]

var _equipment_repository


func _init(equipment_repository = null) -> void:
	_equipment_repository = equipment_repository


func is_valid() -> bool:
	return (
		_object_has_methods(
			_equipment_repository,
			[
				"is_valid",
				"get_minimum_item_level",
				"get_template",
				"get_quality",
			],
		)
		and bool(_equipment_repository.call("is_valid"))
	)


func uses_equipment_repository(equipment_repository) -> bool:
	return _equipment_repository == equipment_repository


func evaluate(
	candidate,
	equipped_item,
	is_newly_collected: bool,
	inventory_owns_candidate: bool
) -> EvaluationScript:
	var data := {
		"candidate_instance_id": _instance_id(candidate),
		"should_salvage": false,
		"reason": REASON_INVALID_CANDIDATE,
		"diagnostic": "",
		"slot": EquipmentSlotScript.INVALID,
		"slot_id": "",
	}
	if not is_newly_collected:
		return _keep(data, REASON_NOT_NEWLY_COLLECTED)
	if not inventory_owns_candidate:
		return _keep(data, REASON_OWNERSHIP_UNCERTAIN)
	if not is_valid():
		return _keep(
			data,
			REASON_INVALID_CANDIDATE,
			"EquipmentRepository is unavailable or invalid",
		)
	if (
		EquipmentInventoryScript.is_equipment_instance(candidate)
		and EquipmentRarityScript.is_valid(int(candidate.rarity))
		and int(candidate.rarity) != EquipmentRarityScript.COMMON
	):
		return _keep(data, REASON_NOT_COMMON)

	var candidate_state := _resolve_item(candidate, true)
	if not bool(candidate_state.get("valid", false)):
		return _keep(
			data,
			String(candidate_state.get("reason", REASON_INVALID_CANDIDATE)),
			String(candidate_state.get("diagnostic", "Candidate cannot be resolved")),
		)
	var candidate_slot := int(candidate_state["slot"])
	data["slot"] = candidate_slot
	data["slot_id"] = EquipmentSlotScript.to_id(candidate_slot)
	if equipped_item == null:
		return _keep(data, REASON_EMPTY_SLOT)

	var equipped_state := _resolve_item(equipped_item, false)
	if not bool(equipped_state.get("valid", false)):
		return _keep(
			data,
			REASON_INVALID_EQUIPPED_ITEM,
			String(equipped_state.get("diagnostic", "Equipped item cannot be resolved")),
		)
	if int(equipped_state["slot"]) != candidate_slot:
		return _keep(data, REASON_SLOT_MISMATCH)

	var candidate_stats: Dictionary = candidate.main_stats
	var equipped_stats: Dictionary = equipped_item.main_stats
	for stat_id in FORMAL_MAIN_STAT_IDS:
		if float(candidate_stats[stat_id]) > float(equipped_stats[stat_id]):
			return _keep(
				data,
				REASON_CANDIDATE_MAIN_STAT_HIGHER,
				"Candidate raw main stat '%s' is higher" % stat_id,
			)
	data["should_salvage"] = true
	data["reason"] = REASON_ELIGIBLE
	return EvaluationScript.new(data)


func _resolve_item(item, require_common_contract: bool) -> Dictionary:
	if not EquipmentInventoryScript.is_equipment_instance(item):
		return _invalid_item("Value is not an EquipmentInstance")
	var instance_id := String(item.instance_id)
	var template_id := String(item.template_id)
	if instance_id.is_empty() or template_id.is_empty():
		return _invalid_item("EquipmentInstance has an empty stable id")
	if int(item.item_level) < int(_equipment_repository.call("get_minimum_item_level")):
		return _invalid_item("EquipmentInstance has an invalid ItemLevel")
	if not EquipmentRarityScript.is_valid(int(item.rarity)):
		return _invalid_item("EquipmentInstance has an invalid rarity")
	if not _has_exact_formal_main_stats(item.main_stats):
		return {
			"valid": false,
			"reason": REASON_MAIN_STATS_UNCERTAIN,
			"diagnostic": "EquipmentInstance raw main_stats are incomplete or invalid",
		}
	var template = _equipment_repository.call("get_template", template_id)
	if (
		template == null
		or String(template.id) != template_id
		or not EquipmentSlotScript.is_valid(int(template.slot))
	):
		return _invalid_item("EquipmentInstance template cannot be resolved")
	if require_common_contract:
		var common_quality_value: Variant = _equipment_repository.call(
			"get_quality", EquipmentRarityScript.COMMON
		)
		if typeof(common_quality_value) != TYPE_DICTIONARY:
			return _invalid_item("Common rarity metadata cannot be resolved")
		var common_quality: Dictionary = common_quality_value
		if (
			String(common_quality.get("id", "")) != "common"
			or int(common_quality.get("affix_minimum", -1)) != 0
			or int(common_quality.get("affix_maximum", -1)) != 0
			or typeof(item.affixes) != TYPE_ARRAY
			or not item.affixes.is_empty()
		):
			return _invalid_item("Candidate does not satisfy the formal Common contract")
	return {
		"valid": true,
		"slot": int(template.slot),
	}


func _keep(
	data: Dictionary, reason: String, diagnostic: String = ""
) -> EvaluationScript:
	data["should_salvage"] = false
	data["reason"] = reason
	data["diagnostic"] = diagnostic
	return EvaluationScript.new(data)


func _invalid_item(diagnostic: String) -> Dictionary:
	return {
		"valid": false,
		"reason": REASON_INVALID_CANDIDATE,
		"diagnostic": diagnostic,
	}


func _has_exact_formal_main_stats(main_stats_value: Variant) -> bool:
	if typeof(main_stats_value) != TYPE_DICTIONARY:
		return false
	var main_stats: Dictionary = main_stats_value
	if main_stats.size() != FORMAL_MAIN_STAT_IDS.size():
		return false
	for stat_id in FORMAL_MAIN_STAT_IDS:
		var value: Variant = main_stats.get(stat_id)
		if (
			(typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT)
			or not is_finite(float(value))
			or float(value) < 0.0
		):
			return false
	return true


static func _instance_id(item) -> String:
	if typeof(item) != TYPE_OBJECT or item == null:
		return ""
	return String(item.get("instance_id"))


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(String(method_name)):
			return false
	return true
