class_name EquipmentStatAggregator
extends RefCounted

const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const SlotEnhancementMathScript = preload(
	"res://scripts/equipment/slot_enhancement_math.gd"
)

const MAIN_STAT_IDS := ["hp", "atk", "def"]
const ORDINARY_AFFIX_IDS := [
	"attack_percent",
	"hp_percent",
	"defense_percent",
	"crit_rate",
	"crit_damage",
	"attack_speed_percent",
	"penetration_flat",
	"haste",
	"basic_attack_damage",
	"skill_damage",
	"boss_damage",
	"burn_damage",
	"full_hp_damage",
	"low_hp_damage",
	"crit_heal",
]

const _AFFIX_SEMANTICS := {
	"attack_percent": {"field": "attack_percent", "value_kind": "ratio"},
	"hp_percent": {"field": "hp_percent", "value_kind": "ratio"},
	"defense_percent": {"field": "defense_percent", "value_kind": "ratio"},
	"crit_rate": {"field": "crit_rate", "value_kind": "ratio"},
	"crit_damage": {"field": "crit_damage", "value_kind": "ratio"},
	"attack_speed_percent": {
		"field": "attack_speed_percent", "value_kind": "ratio"
	},
	"penetration_flat": {"field": "penetration_flat", "value_kind": "flat"},
	"haste": {"field": "haste", "value_kind": "ratio"},
	"basic_attack_damage": {"field": "basic_attack_damage", "value_kind": "ratio"},
	"skill_damage": {"field": "skill_damage", "value_kind": "ratio"},
	"boss_damage": {"field": "boss_damage", "value_kind": "ratio"},
	"burn_damage": {"field": "burn_damage", "value_kind": "ratio"},
	"full_hp_damage": {"field": "full_hp_damage", "value_kind": "ratio"},
	"low_hp_damage": {"field": "low_hp_damage", "value_kind": "ratio"},
	"crit_heal": {
		"field": "crit_heal_max_hp_ratio", "value_kind": "max_hp_ratio"
	},
}

var last_error: String = ""

var _equipment_repository
var _affix_repository
var _slot_enhancement_state
var _enhancement_math
var _configuration_valid: bool = false


func _init(
	equipment_repository = null,
	affix_repository = null,
	slot_enhancement_state = null
) -> void:
	_equipment_repository = equipment_repository
	_affix_repository = affix_repository
	_slot_enhancement_state = slot_enhancement_state
	var enhancement_config: Dictionary = {}
	if _object_has_methods(_equipment_repository, ["get_enhancement_config"]):
		var config_value: Variant = _equipment_repository.call(
			"get_enhancement_config"
		)
		if typeof(config_value) == TYPE_DICTIONARY:
			enhancement_config = (config_value as Dictionary).duplicate(true)
	_enhancement_math = SlotEnhancementMathScript.new(enhancement_config)
	_configuration_valid = _validate_configuration()


func is_valid() -> bool:
	return (
		_configuration_valid
		and not _validated_enhancement_snapshot(false).is_empty()
	)


func uses_slot_enhancement_state(slot_enhancement_state) -> bool:
	return (
		_slot_enhancement_state != null
		and _slot_enhancement_state == slot_enhancement_state
	)


func _validate_configuration() -> bool:
	if not _object_has_methods(
		_equipment_repository,
		[
			"is_valid",
			"get_template",
			"get_minimum_item_level",
			"get_quality",
			"get_enhancement_config",
		]
	):
		return false
	if not _object_has_methods(
		_affix_repository,
		[
			"is_valid",
			"has_pool",
			"get_affix_ids_for_pool",
			"get_tier_id",
			"get_affix",
			"get_value_range",
		]
	):
		return false
	if (
		not bool(_equipment_repository.call("is_valid"))
		or not bool(_affix_repository.call("is_valid"))
	):
		return false
	for affix_id in ORDINARY_AFFIX_IDS:
		var definition := _dictionary_copy(_affix_repository.call("get_affix", affix_id))
		var semantics: Dictionary = _AFFIX_SEMANTICS[affix_id]
		if (
			definition.is_empty()
			or String(definition.get("id", "")) != affix_id
			or String(definition.get("value_kind", ""))
			!= String(semantics["value_kind"])
		):
			return false
	if not _valid_mechanic_parameters():
		return false
	if _enhancement_math == null or not _enhancement_math.is_valid():
		return false
	return true


func aggregate(loadout) -> Dictionary:
	last_error = ""
	if not _configuration_valid:
		return _fail("equipment or affix repository is unavailable or invalid")
	var enhancement_snapshot := _validated_enhancement_snapshot(true)
	if enhancement_snapshot.is_empty():
		return {}
	if not _object_has_methods(loadout, ["get_items_by_slot"]):
		return _fail("EquipmentLoadout is unavailable")
	var items_value: Variant = loadout.call("get_items_by_slot")
	if typeof(items_value) != TYPE_DICTIONARY:
		return _fail("EquipmentLoadout returned an invalid slot collection")
	var items_by_slot: Dictionary = items_value
	for slot_value in items_by_slot:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _fail("EquipmentLoadout contains an unknown slot")
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			return _fail(
				"EquipmentLoadout is missing slot '%s'" % EquipmentSlotScript.to_id(slot)
			)

	var contribution := empty_contribution()
	var equipped_instance_ids: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = items_by_slot[slot]
		if item == null:
			continue
		if not _validate_and_add_item(
			item,
			slot,
			enhancement_snapshot,
			equipped_instance_ids,
			contribution,
		):
			return {}
	return contribution


func get_last_error() -> String:
	return last_error


static func empty_contribution() -> Dictionary:
	return {
		"flat_hp": 0.0,
		"flat_atk": 0.0,
		"flat_def": 0.0,
		"attack_percent": 0.0,
		"hp_percent": 0.0,
		"defense_percent": 0.0,
		"attack_speed_percent": 0.0,
		"crit_rate": 0.0,
		"crit_damage": 0.0,
		"penetration_flat": 0.0,
		"haste": 0.0,
		"basic_attack_damage": 0.0,
		"skill_damage": 0.0,
		"boss_damage": 0.0,
		"burn_damage": 0.0,
		"full_hp_damage": 0.0,
		"low_hp_damage": 0.0,
		"low_hp_damage_activation_ratio": 0.0,
		"crit_heal_max_hp_ratio": 0.0,
		"crit_heal_internal_cooldown_seconds": 0.0,
	}


func _validate_and_add_item(
	item: Variant,
	slot: int,
	enhancement_snapshot: Dictionary,
	equipped_instance_ids: Dictionary,
	contribution: Dictionary
) -> bool:
	if not _is_equipment_instance(item):
		return _fail_bool(
			"EquipmentLoadout slot '%s' contains a non-EquipmentInstance"
			% EquipmentSlotScript.to_id(slot)
		)
	var instance_id := String(item.instance_id)
	var template_id := String(item.template_id)
	if instance_id.is_empty():
		return _fail_bool("EquipmentInstance has an empty instance_id")
	if equipped_instance_ids.has(instance_id):
		return _fail_bool("EquipmentLoadout contains duplicate instance_id '%s'" % instance_id)
	if template_id.is_empty():
		return _fail_bool(
			"Equipment instance '%s' has an empty template_id" % instance_id
		)
	var template = _equipment_repository.call("get_template", template_id)
	if template == null or String(template.id) != template_id:
		return _fail_bool("Unknown equipment template_id '%s'" % template_id)
	if not EquipmentSlotScript.is_valid(int(template.slot)):
		return _fail_bool("Equipment Template '%s' has an invalid slot" % template_id)
	if int(template.slot) != slot:
		return _fail_bool(
			"Equipment instance '%s' is in slot '%s' but its Template requires '%s'"
			% [
				instance_id,
				EquipmentSlotScript.to_id(slot),
				EquipmentSlotScript.to_id(int(template.slot)),
			]
		)
	var affix_pool_id := String(template.affix_pool_id)
	if affix_pool_id.is_empty() or not bool(
		_affix_repository.call("has_pool", affix_pool_id)
	):
		return _fail_bool(
			"Equipment Template '%s' has an invalid affix pool" % template_id
		)
	var allowed_affix_ids_value: Variant = _affix_repository.call(
		"get_affix_ids_for_pool", affix_pool_id
	)
	if typeof(allowed_affix_ids_value) != TYPE_ARRAY:
		return _fail_bool(
			"Equipment Template '%s' has an invalid affix pool" % template_id
		)
	var allowed_affix_ids: Array = allowed_affix_ids_value

	var item_level := int(item.item_level)
	var minimum_item_level := int(_equipment_repository.call("get_minimum_item_level"))
	var expected_tier_id := String(_affix_repository.call("get_tier_id", item_level))
	if item_level < minimum_item_level or expected_tier_id.is_empty():
		return _fail_bool(
			"Equipment instance '%s' has an invalid ItemLevel" % instance_id
		)
	var rarity := int(item.rarity)
	var quality := _dictionary_copy(_equipment_repository.call("get_quality", rarity))
	if not EquipmentRarityScript.is_valid(rarity) or quality.is_empty():
		return _fail_bool("Equipment instance '%s' has an invalid rarity" % instance_id)

	var main_stats_value: Variant = item.main_stats
	if typeof(main_stats_value) != TYPE_DICTIONARY:
		return _fail_bool("Equipment instance '%s' has invalid main_stats" % instance_id)
	var main_stats: Dictionary = main_stats_value
	for stat_id_value in main_stats:
		if typeof(stat_id_value) != TYPE_STRING or String(stat_id_value) not in MAIN_STAT_IDS:
			return _fail_bool(
				"Equipment instance '%s' has unsupported main stat '%s'"
				% [instance_id, String(stat_id_value)]
			)
		var stat_value: Variant = main_stats[stat_id_value]
		if not _is_finite_non_negative_number(stat_value):
			return _fail_bool(
				"Equipment instance '%s' has invalid main stat '%s'"
				% [instance_id, String(stat_id_value)]
			)
	var slot_id := EquipmentSlotScript.to_id(slot)
	if not enhancement_snapshot.has(slot_id):
		return _fail_bool(
			"SlotEnhancementState is missing slot '%s'" % slot_id
		)
	var enhancement_level := int(enhancement_snapshot[slot_id])
	var enhancement_multiplier := float(
		_enhancement_math.multiplier_for_level(enhancement_level)
	)
	if not is_finite(enhancement_multiplier) or enhancement_multiplier < 0.0:
		return _fail_bool(
			"SlotEnhancementState has an invalid level for slot '%s'" % slot_id
		)
	for stat_id in MAIN_STAT_IDS:
		contribution["flat_%s" % stat_id] = (
			float(contribution["flat_%s" % stat_id])
			+ float(main_stats.get(stat_id, 0.0)) * enhancement_multiplier
		)

	var affixes_value: Variant = item.affixes
	if typeof(affixes_value) != TYPE_ARRAY:
		return _fail_bool("Equipment instance '%s' has invalid affixes" % instance_id)
	var affixes: Array = affixes_value
	var affix_minimum := int(quality.get("affix_minimum", -1))
	var affix_maximum := int(quality.get("affix_maximum", -1))
	if affixes.size() < affix_minimum or affixes.size() > affix_maximum:
		return _fail_bool(
			"Equipment instance '%s' has an invalid affix count for its rarity"
			% instance_id
		)
	var instance_affix_ids: Dictionary = {}
	for affix_value in affixes:
		if typeof(affix_value) != TYPE_DICTIONARY:
			return _fail_bool(
				"Equipment instance '%s' contains an invalid affix" % instance_id
			)
		if not _validate_and_add_affix(
			affix_value,
			instance_id,
			expected_tier_id,
			allowed_affix_ids,
			instance_affix_ids,
			contribution
		):
			return false
	equipped_instance_ids[instance_id] = true
	return true


func _validate_and_add_affix(
	affix_value: Dictionary,
	instance_id: String,
	expected_tier_id: String,
	allowed_affix_ids: Array,
	instance_affix_ids: Dictionary,
	contribution: Dictionary
) -> bool:
	var affix_id := String(affix_value.get("affix_id", ""))
	if affix_id.is_empty():
		return _fail_bool(
			"Equipment instance '%s' contains an empty affix_id" % instance_id
		)
	if instance_affix_ids.has(affix_id):
		return _fail_bool(
			"Equipment instance '%s' contains duplicate affix_id '%s'"
			% [instance_id, affix_id]
		)
	var definition := _dictionary_copy(_affix_repository.call("get_affix", affix_id))
	if (
		definition.is_empty()
		or not _AFFIX_SEMANTICS.has(affix_id)
		or not allowed_affix_ids.has(affix_id)
	):
		return _fail_bool(
			"Equipment instance '%s' contains unknown ordinary affix '%s'"
			% [instance_id, affix_id]
		)
	var semantics: Dictionary = _AFFIX_SEMANTICS[affix_id]
	var repository_value_kind := String(definition.get("value_kind", ""))
	var instance_value_kind := String(affix_value.get("value_kind", ""))
	if (
		repository_value_kind != String(semantics["value_kind"])
		or instance_value_kind != repository_value_kind
	):
		return _fail_bool(
			"Equipment instance '%s' affix '%s' has a value_kind mismatch"
			% [instance_id, affix_id]
		)
	var tier_id := String(affix_value.get("tier_id", ""))
	if tier_id != expected_tier_id:
		return _fail_bool(
			"Equipment instance '%s' affix '%s' has a Tier / ItemLevel mismatch"
			% [instance_id, affix_id]
		)
	if _dictionary_copy(
		_affix_repository.call("get_value_range", affix_id, tier_id)
	).is_empty():
		return _fail_bool(
			"Equipment instance '%s' affix '%s' has an unknown tier"
			% [instance_id, affix_id]
		)
	var rolled_value: Variant = affix_value.get("value")
	if not _is_finite_non_negative_number(rolled_value):
		return _fail_bool(
			"Equipment instance '%s' affix '%s' has an invalid value"
			% [instance_id, affix_id]
		)
	var contribution_field := String(semantics["field"])
	contribution[contribution_field] = (
		float(contribution[contribution_field]) + float(rolled_value)
	)
	if affix_id == "low_hp_damage":
		contribution["low_hp_damage_activation_ratio"] = float(
			definition["activation_hp_ratio"]
		)
	elif affix_id == "crit_heal":
		contribution["crit_heal_internal_cooldown_seconds"] = float(
			definition["internal_cooldown_seconds"]
		)
	instance_affix_ids[affix_id] = true
	return true


func _valid_mechanic_parameters() -> bool:
	var low_hp := _dictionary_copy(_affix_repository.call("get_affix", "low_hp_damage"))
	var activation_ratio: Variant = low_hp.get("activation_hp_ratio")
	if (
		not _is_finite_non_negative_number(activation_ratio)
		or float(activation_ratio) <= 0.0
		or float(activation_ratio) > 1.0
	):
		return false
	var crit_heal := _dictionary_copy(_affix_repository.call("get_affix", "crit_heal"))
	return _is_finite_non_negative_number(
		crit_heal.get("internal_cooldown_seconds")
	)


func _validated_enhancement_snapshot(report_error: bool) -> Dictionary:
	if not _object_has_methods(
		_slot_enhancement_state,
		["is_valid", "get_level", "get_level_bounds", "levels_snapshot"],
	):
		return _enhancement_snapshot_failure(
			"SlotEnhancementState is unavailable", report_error
		)
	if not bool(_slot_enhancement_state.call("is_valid")):
		return _enhancement_snapshot_failure(
			"SlotEnhancementState is invalid", report_error
		)
	if (
		_enhancement_math == null
		or not _enhancement_math.is_valid()
		or _slot_enhancement_state.call("get_level_bounds")
		!= _enhancement_math.get_level_bounds()
	):
		return _enhancement_snapshot_failure(
			"SlotEnhancementState level bounds differ from EquipmentRepository",
			report_error,
		)
	var snapshot_value: Variant = _slot_enhancement_state.call(
		"levels_snapshot"
	)
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return _enhancement_snapshot_failure(
			"SlotEnhancementState returned an invalid snapshot", report_error
		)
	var snapshot: Dictionary = (snapshot_value as Dictionary).duplicate(true)
	if snapshot.size() != EquipmentSlotScript.all_values().size():
		return _enhancement_snapshot_failure(
			"SlotEnhancementState snapshot is missing a formal slot", report_error
		)
	for slot_id_value in snapshot:
		if (
			typeof(slot_id_value) != TYPE_STRING
			and typeof(slot_id_value) != TYPE_STRING_NAME
		):
			return _enhancement_snapshot_failure(
				"SlotEnhancementState snapshot contains an invalid slot id",
				report_error,
			)
		var slot := EquipmentSlotScript.from_id(String(slot_id_value))
		var level_value: Variant = snapshot[slot_id_value]
		if (
			not EquipmentSlotScript.is_valid(slot)
			or typeof(level_value) != TYPE_INT
			or not _enhancement_math.is_level_valid(int(level_value))
		):
			return _enhancement_snapshot_failure(
				"SlotEnhancementState snapshot contains an invalid slot level",
				report_error,
			)
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		if not snapshot.has(slot_id):
			return _enhancement_snapshot_failure(
				"SlotEnhancementState snapshot is missing slot '%s'" % slot_id,
				report_error,
			)
		if int(_slot_enhancement_state.call("get_level", slot)) != int(
			snapshot[slot_id]
		):
			return _enhancement_snapshot_failure(
				"SlotEnhancementState lookup differs from its snapshot for slot '%s'"
				% slot_id,
				report_error,
			)
	return snapshot


func _enhancement_snapshot_failure(
	message: String, report_error: bool
) -> Dictionary:
	if report_error:
		last_error = message
	return {}


func _fail(message: String) -> Dictionary:
	last_error = message
	return {}


func _fail_bool(message: String) -> bool:
	last_error = message
	return false


static func _is_equipment_instance(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_OBJECT
		and value != null
		and value.get_script() == EquipmentInstanceScript
	)


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _is_finite_non_negative_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and float(value) >= 0.0
	)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
