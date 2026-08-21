class_name LootRepository
extends RefCounted

const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")

const ENEMY_TYPE_NORMAL := "normal"
const ENEMY_TYPE_ELITE := "elite"
const ENEMY_TYPE_BOSS := "boss"

var errors: Array[String] = []

var _normal_drop_chance: float = 0.0
var _guaranteed_counts: Dictionary = {}
var _quality_entries: Array[Dictionary] = []


func _init(loot_config: Dictionary = {}) -> void:
	_load_drop_rules(loot_config.get("drops"))
	_load_quality_weights(loot_config.get("quality_weights"))


func is_valid() -> bool:
	return errors.is_empty()


func get_error_report() -> String:
	return "\n".join(errors)


func is_supported_enemy_type(enemy_type_id: String) -> bool:
	return enemy_type_id in [
		ENEMY_TYPE_NORMAL,
		ENEMY_TYPE_ELITE,
		ENEMY_TYPE_BOSS,
	]


func get_normal_drop_chance() -> float:
	return _normal_drop_chance


func get_guaranteed_equipment_count(enemy_type_id: String) -> int:
	return int(_guaranteed_counts.get(enemy_type_id, 0))


func get_quality_entries() -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	for entry in _quality_entries:
		copies.append(entry.duplicate(true))
	return copies


func rarity_for_roll(roll: float) -> int:
	if not is_valid() or _quality_entries.is_empty():
		return EquipmentRarityScript.INVALID
	var normalized_roll := clampf(roll, 0.0, 1.0)
	var cumulative_weight := 0.0
	var last_positive_rarity := EquipmentRarityScript.INVALID
	for entry in _quality_entries:
		var weight := float(entry["weight"])
		if weight > 0.0:
			last_positive_rarity = int(entry["rarity"])
		cumulative_weight += weight
		if normalized_roll < cumulative_weight:
			return int(entry["rarity"])
	return last_positive_rarity


func _load_drop_rules(drops_value: Variant) -> void:
	if typeof(drops_value) != TYPE_DICTIONARY:
		errors.append("loot.drops: expected an object")
		return
	var drops: Dictionary = drops_value
	_load_normal_rule(drops.get(ENEMY_TYPE_NORMAL))
	_load_guaranteed_rule(drops, ENEMY_TYPE_ELITE)
	_load_guaranteed_rule(drops, ENEMY_TYPE_BOSS)


func _load_normal_rule(rule_value: Variant) -> void:
	var path := "loot.drops.%s" % ENEMY_TYPE_NORMAL
	if typeof(rule_value) != TYPE_DICTIONARY:
		errors.append("%s: expected an object" % path)
		return
	var rule: Dictionary = rule_value
	var chance_value: Variant = rule.get("equipment_drop_chance")
	if not _is_number(chance_value):
		errors.append("%s.equipment_drop_chance: expected a number" % path)
		return
	var chance := float(chance_value)
	if chance < 0.0 or chance > 1.0:
		errors.append("%s.equipment_drop_chance: expected a value in [0, 1]" % path)
		return
	_normal_drop_chance = chance


func _load_guaranteed_rule(drops: Dictionary, enemy_type_id: String) -> void:
	var path := "loot.drops.%s" % enemy_type_id
	var rule_value: Variant = drops.get(enemy_type_id)
	if typeof(rule_value) != TYPE_DICTIONARY:
		errors.append("%s: expected an object" % path)
		return
	var rule: Dictionary = rule_value
	var count_value: Variant = rule.get("guaranteed_equipment_count")
	if not _is_integer_number(count_value) or int(count_value) < 0:
		errors.append("%s.guaranteed_equipment_count: expected a non-negative integer" % path)
		return
	_guaranteed_counts[enemy_type_id] = int(count_value)


func _load_quality_weights(weights_value: Variant) -> void:
	if typeof(weights_value) != TYPE_DICTIONARY:
		errors.append("loot.quality_weights: expected an object")
		return
	var weights: Dictionary = weights_value
	var expected_ids: Dictionary = {}
	var total_weight := 0.0
	for rarity in EquipmentRarityScript.all_values():
		var rarity_id := EquipmentRarityScript.to_id(rarity)
		expected_ids[rarity_id] = true
		if not weights.has(rarity_id):
			errors.append("loot.quality_weights: missing rarity '%s'" % rarity_id)
			continue
		var weight_value: Variant = weights[rarity_id]
		if not _is_number(weight_value):
			errors.append("loot.quality_weights.%s: expected a number" % rarity_id)
			continue
		var weight := float(weight_value)
		if weight < 0.0:
			errors.append("loot.quality_weights.%s: expected a non-negative weight" % rarity_id)
			continue
		total_weight += weight
		_quality_entries.append(
			{"id": rarity_id, "rarity": rarity, "weight": weight}
		)
	for quality_id_value in weights:
		var quality_id := String(quality_id_value)
		if not expected_ids.has(quality_id):
			errors.append("loot.quality_weights.%s: unknown rarity" % quality_id)
	if not is_equal_approx(total_weight, 1.0):
		errors.append("loot.quality_weights: weights must add up to 1.0")


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_number(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), float(int(value)))
