class_name AffixRepository
extends RefCounted

const DEFAULT_POOL_ID := "default"

var errors: Array[String] = []

var _tiers: Array[Dictionary] = []
var _tier_ids: Dictionary = {}
var _affixes_by_id: Dictionary = {}
var _affix_ids: Array[String] = []
var _legendary_rules_by_id: Dictionary = {}
var _legendary_rule_ids: Array[String] = []


func _init(affixes_config: Dictionary = {}) -> void:
	_load_tiers(affixes_config.get("tiers"))
	_load_affixes(affixes_config.get("affixes"))
	_load_legendary_rules(affixes_config.get("legendary_rules"))


func is_valid() -> bool:
	return errors.is_empty()


func get_error_report() -> String:
	return "\n".join(errors)


func get_tier(item_level: int) -> Dictionary:
	var matching_tier: Dictionary = {}
	var match_count := 0
	for tier in _tiers:
		if item_level < int(tier["item_level_min"]) or item_level > int(tier["item_level_max"]):
			continue
		matching_tier = tier
		match_count += 1
	if match_count != 1:
		return {}
	return matching_tier.duplicate(true)


func get_tier_id(item_level: int) -> String:
	return String(get_tier(item_level).get("id", ""))


func has_pool(pool_id: String) -> bool:
	return pool_id == DEFAULT_POOL_ID


func get_affix_ids_for_pool(pool_id: String) -> Array[String]:
	if not has_pool(pool_id):
		return []
	return _affix_ids.duplicate()


func get_affix(affix_id: String) -> Dictionary:
	var affix_value: Variant = _affixes_by_id.get(affix_id, {})
	if typeof(affix_value) != TYPE_DICTIONARY:
		return {}
	return (affix_value as Dictionary).duplicate(true)


func get_value_range(affix_id: String, tier_id: String) -> Dictionary:
	var affix := get_affix(affix_id)
	var ranges_value: Variant = affix.get("ranges", {})
	if typeof(ranges_value) != TYPE_DICTIONARY:
		return {}
	var range_value: Variant = (ranges_value as Dictionary).get(tier_id, {})
	if typeof(range_value) != TYPE_DICTIONARY:
		return {}
	return (range_value as Dictionary).duplicate(true)


func get_affix_count() -> int:
	return _affix_ids.size()


func get_legendary_rule_ids() -> Array[String]:
	return _legendary_rule_ids.duplicate()


func get_legendary_rule(rule_id: String) -> Dictionary:
	var rule_value: Variant = _legendary_rules_by_id.get(rule_id, {})
	if typeof(rule_value) != TYPE_DICTIONARY:
		return {}
	return (rule_value as Dictionary).duplicate(true)


func _load_tiers(tiers_value: Variant) -> void:
	if typeof(tiers_value) != TYPE_ARRAY:
		errors.append("affixes.tiers: expected an array")
		return
	var tiers: Array = tiers_value
	if tiers.is_empty():
		errors.append("affixes.tiers: expected at least one tier")
	for index in range(tiers.size()):
		var tier_value: Variant = tiers[index]
		var path := "affixes.tiers[%d]" % index
		if typeof(tier_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var tier: Dictionary = tier_value
		var tier_id := String(tier.get("id", ""))
		if tier_id.is_empty():
			errors.append("%s.id: expected a non-empty string" % path)
			continue
		if _tier_ids.has(tier_id):
			errors.append("%s.id: duplicate id '%s'" % [path, tier_id])
			continue
		if not _is_integer_number(tier.get("item_level_min")):
			errors.append("%s.item_level_min: expected an integer" % path)
			continue
		if not _is_integer_number(tier.get("item_level_max")):
			errors.append("%s.item_level_max: expected an integer" % path)
			continue
		var minimum := int(tier["item_level_min"])
		var maximum := int(tier["item_level_max"])
		if minimum < 1 or maximum < minimum:
			errors.append("%s: invalid ItemLevel range %d..%d" % [path, minimum, maximum])
			continue
		_tier_ids[tier_id] = true
		_tiers.append(tier.duplicate(true))
	_tiers.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			return int(left["item_level_min"]) < int(right["item_level_min"])
	)
	for index in range(1, _tiers.size()):
		var previous: Dictionary = _tiers[index - 1]
		var current: Dictionary = _tiers[index]
		var previous_maximum := int(previous["item_level_max"])
		var current_minimum := int(current["item_level_min"])
		if current_minimum <= previous_maximum:
			errors.append(
				"affixes.tiers: ranges '%s' and '%s' overlap"
				% [previous["id"], current["id"]]
			)
		elif current_minimum > previous_maximum + 1:
			errors.append(
				"affixes.tiers: gap between ItemLevel %d and %d"
				% [previous_maximum, current_minimum]
			)


func _load_affixes(affixes_value: Variant) -> void:
	if typeof(affixes_value) != TYPE_ARRAY:
		errors.append("affixes.affixes: expected an array")
		return
	var affixes: Array = affixes_value
	if affixes.is_empty():
		errors.append("affixes.affixes: expected at least one ordinary affix")
	for index in range(affixes.size()):
		var affix_value: Variant = affixes[index]
		var path := "affixes.affixes[%d]" % index
		if typeof(affix_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var affix: Dictionary = affix_value
		var affix_id := String(affix.get("id", ""))
		if affix_id.is_empty():
			errors.append("%s.id: expected a non-empty string" % path)
			continue
		if _affixes_by_id.has(affix_id):
			errors.append("%s.id: duplicate id '%s'" % [path, affix_id])
			continue
		if String(affix.get("value_kind", "")).is_empty():
			errors.append("%s.value_kind: expected a non-empty string" % path)
			continue
		var ranges_value: Variant = affix.get("ranges")
		if typeof(ranges_value) != TYPE_DICTIONARY:
			errors.append("%s.ranges: expected an object" % path)
			continue
		var ranges: Dictionary = ranges_value
		var ranges_valid := true
		for tier_id_value in _tier_ids:
			var tier_id := String(tier_id_value)
			if not ranges.has(tier_id):
				errors.append("%s.ranges: missing tier '%s'" % [path, tier_id])
				ranges_valid = false
				continue
			var range_value: Variant = ranges[tier_id]
			if typeof(range_value) != TYPE_DICTIONARY:
				errors.append("%s.ranges.%s: expected an object" % [path, tier_id])
				ranges_valid = false
				continue
			var value_range: Dictionary = range_value
			if not _is_number(value_range.get("minimum")) or not _is_number(value_range.get("maximum")):
				errors.append("%s.ranges.%s: minimum and maximum must be numbers" % [path, tier_id])
				ranges_valid = false
				continue
			if float(value_range["minimum"]) > float(value_range["maximum"]):
				errors.append("%s.ranges.%s: minimum must not exceed maximum" % [path, tier_id])
				ranges_valid = false
			elif float(value_range["minimum"]) < 0.0:
				errors.append("%s.ranges.%s: values must be non-negative" % [path, tier_id])
				ranges_valid = false
		for range_id_value in ranges:
			var range_id := String(range_id_value)
			if not _tier_ids.has(range_id):
				errors.append("%s.ranges.%s: unknown tier" % [path, range_id])
				ranges_valid = false
		if not ranges_valid:
			continue
		_affixes_by_id[affix_id] = affix.duplicate(true)
		_affix_ids.append(affix_id)


func _load_legendary_rules(rules_value: Variant) -> void:
	if typeof(rules_value) != TYPE_ARRAY:
		errors.append("affixes.legendary_rules: expected an array")
		return
	var rules: Array = rules_value
	if rules.size() != 8:
		errors.append("affixes.legendary_rules: expected exactly 8 rules")
	for index in range(rules.size()):
		var rule_value: Variant = rules[index]
		var path := "affixes.legendary_rules[%d]" % index
		if typeof(rule_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var rule: Dictionary = rule_value
		var rule_id := String(rule.get("id", ""))
		if rule_id.is_empty():
			errors.append("%s.id: expected a non-empty string" % path)
			continue
		if _legendary_rules_by_id.has(rule_id):
			errors.append("%s.id: duplicate id '%s'" % [path, rule_id])
			continue
		_legendary_rules_by_id[rule_id] = rule.duplicate(true)
		_legendary_rule_ids.append(rule_id)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_number(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), float(int(value)))
