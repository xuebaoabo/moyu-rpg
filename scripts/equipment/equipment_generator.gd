class_name EquipmentGenerator
extends RefCounted

const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentMathScript = preload("res://scripts/equipment/equipment_math.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

var last_error: String = ""

var _equipment_repository
var _affix_repository
var _collection_state


func _init(
	equipment_repository = null,
	affix_repository = null,
	collection_state = null
) -> void:
	_equipment_repository = equipment_repository
	_affix_repository = affix_repository
	_collection_state = collection_state


func is_valid() -> bool:
	for method_name in [
		"is_valid",
		"get_template",
		"get_minimum_item_level",
		"get_main_stat_growth",
		"get_quality",
	]:
		if not _object_has_method(_equipment_repository, method_name):
			return false
	for method_name in [
		"is_valid",
		"has_pool",
		"get_tier",
		"get_affix_ids_for_pool",
		"get_affix",
		"get_value_range",
		"get_legendary_rule_ids",
	]:
		if not _object_has_method(_affix_repository, method_name):
			return false
	return (
		bool(_equipment_repository.call("is_valid"))
		and bool(_affix_repository.call("is_valid"))
	)


func validate_generation(template, item_level: int, rarity: int) -> String:
	if not is_valid():
		return "equipment or affix repository is unavailable or invalid"
	if typeof(template) != TYPE_OBJECT or template == null:
		return "equipment template is required"
	var template_id := String(template.get("id"))
	if template_id.is_empty():
		return "equipment template id must not be empty"
	var repository_template = _equipment_repository.get_template(template_id)
	if repository_template == null:
		return "unknown equipment template '%s'" % template_id
	var slot_value: Variant = template.get("slot")
	if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
		return "equipment template has an invalid slot"
	var base_stats_value: Variant = template.get("base_stats")
	if typeof(base_stats_value) != TYPE_DICTIONARY:
		return "equipment template has invalid base stats"
	var base_stats: Dictionary = base_stats_value
	if not _valid_base_stats(base_stats):
		return "equipment template has invalid base stats"
	var affix_pool_id := String(template.get("affix_pool_id"))
	if (
		int(slot_value) != int(repository_template.slot)
		or base_stats != repository_template.base_stats
		or affix_pool_id != String(repository_template.affix_pool_id)
	):
		return "equipment template '%s' does not match repository config" % template_id
	if not _affix_repository.has_pool(String(repository_template.affix_pool_id)):
		return "unknown affix pool '%s'" % String(repository_template.affix_pool_id)
	var minimum_item_level := int(_equipment_repository.get_minimum_item_level())
	if item_level < minimum_item_level:
		return "ItemLevel %d is below configured minimum %d" % [
			item_level,
			minimum_item_level,
		]
	var tier: Dictionary = _affix_repository.get_tier(item_level)
	if tier.is_empty():
		return "ItemLevel %d is not covered by exactly one affix tier" % item_level
	var quality: Dictionary = _equipment_repository.get_quality(rarity)
	if quality.is_empty():
		return "rarity is not present in equipment config"
	var affix_maximum := int(quality["affix_maximum"])
	var available_affix_ids: Array[String] = _affix_repository.get_affix_ids_for_pool(
		String(repository_template.affix_pool_id)
	)
	if available_affix_ids.size() < affix_maximum:
		return (
			"affix pool '%s' has %d affixes but rarity may require %d"
			% [repository_template.affix_pool_id, available_affix_ids.size(), affix_maximum]
		)
	if rarity == EquipmentRarityScript.LEGENDARY:
		var legendary_rule_ids: Array[String] = _affix_repository.get_legendary_rule_ids()
		if legendary_rule_ids.size() != 8:
			return "Legendary generation requires exactly 8 configured rules"
	return ""


func generate(
	instance_id: String,
	template,
	item_level: int,
	rarity: int,
	loot_rng
):
	last_error = ""
	if not is_valid():
		return _fail("equipment or affix repository is unavailable or invalid")
	if instance_id.is_empty():
		return _fail("instance_id must be provided by the caller")
	var validation_error := validate_generation(template, item_level, rarity)
	if not validation_error.is_empty():
		return _fail(validation_error)
	if loot_rng == null or not loot_rng.has_method("next_float"):
		return _fail("an injected Loot RNG with next_float() is required")
	var repository_template = _equipment_repository.get_template(String(template.id))
	var minimum_item_level := int(_equipment_repository.get_minimum_item_level())
	var tier: Dictionary = _affix_repository.get_tier(item_level)
	var quality: Dictionary = _equipment_repository.get_quality(rarity)
	var affix_minimum := int(quality["affix_minimum"])
	var affix_maximum := int(quality["affix_maximum"])
	var available_affix_ids: Array[String] = _affix_repository.get_affix_ids_for_pool(
		String(repository_template.affix_pool_id)
	)
	var main_stats := EquipmentMathScript.calculate_main_stats(
		repository_template.base_stats,
		item_level,
		minimum_item_level,
		float(_equipment_repository.get_main_stat_growth()),
		float(quality["main_stat_multiplier"])
	)
	if main_stats.is_empty():
		return _fail("main stat calculation failed")
	var affix_count := affix_minimum
	if affix_maximum > affix_minimum:
		affix_count += _roll_index(loot_rng, affix_maximum - affix_minimum + 1)
	var affixes: Array[Dictionary] = []
	var tier_id := String(tier["id"])
	for _index in range(affix_count):
		var selected_index := _roll_index(loot_rng, available_affix_ids.size())
		var affix_id := available_affix_ids[selected_index]
		available_affix_ids.remove_at(selected_index)
		var affix_definition: Dictionary = _affix_repository.get_affix(affix_id)
		var value_range: Dictionary = _affix_repository.get_value_range(affix_id, tier_id)
		var value := _roll_value(
			loot_rng,
			float(value_range["minimum"]),
			float(value_range["maximum"])
		)
		affixes.append(
			{
				"affix_id": affix_id,
				"tier_id": tier_id,
				"value_kind": String(affix_definition["value_kind"]),
				"value": value,
			}
		)
	var legendary_rule_id := ""
	var locked := false
	if rarity == EquipmentRarityScript.LEGENDARY:
		var legendary_rule_ids: Array[String] = _affix_repository.get_legendary_rule_ids()
		legendary_rule_id = legendary_rule_ids[
			_roll_index(loot_rng, legendary_rule_ids.size())
		]
		locked = true
	var instance = EquipmentInstanceScript.new(
		instance_id,
		String(repository_template.id),
		item_level,
		rarity,
		main_stats,
		affixes,
		legendary_rule_id,
		locked
	)
	if (
		not legendary_rule_id.is_empty()
		and _collection_state != null
		and _collection_state.has_method("discover_legendary_rule")
	):
		_collection_state.call("discover_legendary_rule", legendary_rule_id)
	return instance


func get_last_error() -> String:
	return last_error


func _fail(message: String):
	last_error = message
	return null


func _roll_index(loot_rng, option_count: int) -> int:
	if option_count <= 1:
		return 0
	var roll := clampf(float(loot_rng.next_float()), 0.0, 1.0)
	return mini(floori(roll * float(option_count)), option_count - 1)


func _roll_value(loot_rng, minimum: float, maximum: float) -> float:
	if is_equal_approx(minimum, maximum):
		return minimum
	var roll := clampf(float(loot_rng.next_float()), 0.0, 1.0)
	return minimum + (maximum - minimum) * roll


static func _valid_base_stats(base_stats: Dictionary) -> bool:
	if base_stats.is_empty():
		return false
	for stat_value in base_stats.values():
		if typeof(stat_value) != TYPE_INT and typeof(stat_value) != TYPE_FLOAT:
			return false
		if float(stat_value) < 0.0:
			return false
	return true


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
