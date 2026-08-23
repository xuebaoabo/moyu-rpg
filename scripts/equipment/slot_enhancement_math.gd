class_name SlotEnhancementMath
extends RefCounted

const INVALID_LEVEL := -1
const INVALID_COST := -1
const INVALID_MULTIPLIER := -1.0
const MAX_SUPPORTED_COST := 9223372036854775807
const SUPPORTED_ROUNDING_MODES := {"ceil": true, "floor": true, "round": true}

var errors: Array[String] = []

var _config: Dictionary = {}
var _minimum_level: int = INVALID_LEVEL
var _maximum_level: int = INVALID_LEVEL


func _init(enhancement_config: Dictionary = {}) -> void:
	_config = enhancement_config.duplicate(true)
	_validate_config()


func is_valid() -> bool:
	return errors.is_empty()


func get_error_report() -> String:
	return "\n".join(errors)


func get_level_bounds() -> Dictionary:
	if not is_valid():
		return {}
	return {
		"minimum": _minimum_level,
		"maximum": _maximum_level,
	}


func is_level_valid(level: int) -> bool:
	return is_valid() and level >= _minimum_level and level <= _maximum_level


func has_next_level(level: int) -> bool:
	return is_level_valid(level) and level < _maximum_level


func multiplier_for_level(level: int) -> float:
	if not is_level_valid(level):
		return INVALID_MULTIPLIER
	return (
		1.0
		+ float(_config["main_stat_per_level"]) * float(level)
		+ float(_config["bonus_per_interval"])
		* float(
			floori(float(level) / float(int(_config["bonus_interval"])))
		)
	)


func gold_cost_for_next_level(current_level: int) -> int:
	return _cost_for_next_level(current_level, "gold_cost")


func equipment_essence_cost_for_next_level(current_level: int) -> int:
	return _cost_for_next_level(current_level, "essence_cost")


func _cost_for_next_level(current_level: int, cost_id: String) -> int:
	if not has_next_level(current_level):
		return INVALID_COST
	var cost: Dictionary = _config[cost_id]
	var raw_cost := float(cost["base"]) * pow(float(cost["growth"]), current_level)
	if not is_finite(raw_cost) or raw_cost < 0.0 or raw_cost > float(MAX_SUPPORTED_COST):
		return INVALID_COST
	match String(cost["rounding"]):
		"floor":
			return floori(raw_cost)
		"ceil":
			return ceili(raw_cost)
		"round":
			return roundi(raw_cost)
	return INVALID_COST


func _validate_config() -> void:
	for key in ["minimum_level", "maximum_level"]:
		if not _is_integer_number(_config.get(key)):
			errors.append("enhancement.%s: expected an integer" % key)
	if errors.is_empty():
		_minimum_level = int(_config["minimum_level"])
		_maximum_level = int(_config["maximum_level"])
		if _minimum_level < 0 or _minimum_level > _maximum_level:
			errors.append("enhancement: invalid level bounds")

	if (
		not _is_integer_number(_config.get("bonus_interval"))
		or int(_config.get("bonus_interval", 0)) <= 0
	):
		errors.append("enhancement.bonus_interval: expected a positive integer")
	for key in ["main_stat_per_level", "bonus_per_interval"]:
		if not _is_non_negative_finite_number(_config.get(key)):
			errors.append("enhancement.%s: expected a non-negative finite number" % key)
	for cost_id in ["gold_cost", "essence_cost"]:
		_validate_cost(cost_id)


func _validate_cost(cost_id: String) -> void:
	var value: Variant = _config.get(cost_id)
	if typeof(value) != TYPE_DICTIONARY:
		errors.append("enhancement.%s: expected an object" % cost_id)
		return
	var cost: Dictionary = value
	if not _is_non_negative_finite_number(cost.get("base")):
		errors.append("enhancement.%s.base: expected a non-negative finite number" % cost_id)
	if (
		not _is_non_negative_finite_number(cost.get("growth"))
		or float(cost.get("growth", 0.0)) <= 0.0
	):
		errors.append("enhancement.%s.growth: expected a positive finite number" % cost_id)
	var rounding := String(cost.get("rounding", ""))
	if not SUPPORTED_ROUNDING_MODES.has(rounding):
		errors.append("enhancement.%s.rounding: unsupported mode '%s'" % [cost_id, rounding])


static func _is_non_negative_finite_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and float(value) >= 0.0
	)


static func _is_integer_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and is_equal_approx(float(value), float(int(value)))
	)
