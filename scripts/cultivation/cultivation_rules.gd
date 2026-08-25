class_name CultivationRules
extends RefCounted

const MAX_INTEGER := 9223372036854775807

var _cultivation_config: Dictionary = {}
var _alchemy_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _paths: Dictionary = {}
var _techniques: Dictionary = {}
var _crops: Dictionary = {}
var _plots: Array[Dictionary] = []
var _recipes: Dictionary = {}
var _pills: Dictionary = {}
var _root_ids: Dictionary = {}
var _valid := true


func _init(
	cultivation_config: Dictionary = {},
	alchemy_config: Dictionary = {},
	progression_config: Dictionary = {}
) -> void:
	_cultivation_config = cultivation_config.duplicate(true)
	_alchemy_config = alchemy_config.duplicate(true)
	_progression_config = progression_config.duplicate(true)
	_index_configuration()


func is_valid() -> bool:
	return _valid


func get_path(path_id: String) -> Dictionary:
	return _dictionary_entry(_paths, path_id)


func get_technique(technique_id: String) -> Dictionary:
	return _dictionary_entry(_techniques, technique_id)


func get_crop(crop_id: String) -> Dictionary:
	return _dictionary_entry(_crops, crop_id)


func get_plot(plot_index: int) -> Dictionary:
	if plot_index < 0 or plot_index >= _plots.size():
		return {}
	return _plots[plot_index].duplicate(true)


func get_recipe(recipe_id: String) -> Dictionary:
	return _dictionary_entry(_recipes, recipe_id)


func get_pill(pill_id: String) -> Dictionary:
	return _dictionary_entry(_pills, pill_id)


func path_ids() -> Array[String]:
	return _string_keys(_paths)


func technique_ids() -> Array[String]:
	return _string_keys(_techniques)


func inheritance_technique_ids() -> Array[String]:
	var result: Array[String] = []
	for technique_id in _techniques:
		if String((_techniques[technique_id] as Dictionary).get("category", "")) == "inheritance":
			result.append(String(technique_id))
	result.sort()
	return result


func root_ids() -> Array[String]:
	return _string_keys(_root_ids)


func crop_ids() -> Array[String]:
	return _string_keys(_crops)


func recipe_ids() -> Array[String]:
	return _string_keys(_recipes)


func pill_ids() -> Array[String]:
	return _string_keys(_pills)


func effective_root_level(cultivation: Dictionary, root_id: String) -> int:
	if not _root_ids.has(root_id):
		return -1
	var roots_value: Variant = cultivation.get("spiritual_root_allocations")
	if typeof(roots_value) != TYPE_DICTIONARY:
		return -1
	var roots: Dictionary = roots_value
	var allocation_value: Variant = roots.get(root_id)
	if typeof(allocation_value) != TYPE_INT or int(allocation_value) < 0:
		return -1
	var root_config: Dictionary = _cultivation_config.get("spiritual_roots", {})
	return int(root_config.get("base_effective_level", 0)) + int(allocation_value)


func available_root_points(cultivation: Dictionary, global_layer: int) -> int:
	if global_layer <= 0:
		return -1
	var roots_value: Variant = cultivation.get("spiritual_root_allocations")
	if typeof(roots_value) != TYPE_DICTIONARY:
		return -1
	var allocated := 0
	for root_id in _root_ids:
		var value: Variant = (roots_value as Dictionary).get(root_id)
		if typeof(value) != TYPE_INT or int(value) < 0:
			return -1
		allocated += int(value)
	var root_config: Dictionary = _cultivation_config.get("spiritual_roots", {})
	var per_layer := int(
		root_config.get("extra_points_per_global_layer_after_first", 0)
	)
	var budget := maxi(0, global_layer - 1) * per_layer
	return budget - allocated


func is_technique_qualified(cultivation: Dictionary, technique_id: String) -> bool:
	var technique := get_technique(technique_id)
	if technique.is_empty():
		return false
	if String(technique.get("category", "")) == "basic":
		return true
	var root_id := String(technique.get("root_affinity_id", ""))
	return effective_root_level(cultivation, root_id) >= int(
		technique.get("required_effective_root_level", 0)
	)


func insight_requirement(target_level: int) -> int:
	if target_level <= 0:
		return -1
	var config: Dictionary = _cultivation_config.get("insight_requirement", {})
	var value := float(config.get("base", 0.0)) * pow(
		float(config.get("growth", 0.0)), float(target_level - 1)
	)
	if not is_finite(value) or value <= 0.0 or value > float(MAX_INTEGER):
		return -1
	return roundi(value)


func normalize_technique_growth(
	technique_state: Dictionary, added_insight: int, global_layer: int
) -> Dictionary:
	if added_insight < 0 or global_layer <= 0:
		return {}
	var level_value: Variant = technique_state.get("level")
	var insight_value: Variant = technique_state.get("insight")
	if (
		typeof(level_value) != TYPE_INT
		or typeof(insight_value) != TYPE_INT
		or int(level_value) < 0
		or int(insight_value) < 0
		or int(level_value) > global_layer
		or added_insight > MAX_INTEGER - int(insight_value)
	):
		return {}
	var level := int(level_value)
	var insight := int(insight_value) + added_insight
	var spent := 0
	var levels_gained := 0
	while level < global_layer:
		var requirement := insight_requirement(level + 1)
		if requirement <= 0:
			return {}
		if insight < requirement:
			break
		insight -= requirement
		spent += requirement
		level += 1
		levels_gained += 1
	var discarded := 0
	if level >= global_layer:
		var bank_cap := insight_requirement(level + 1)
		if bank_cap <= 0:
			return {}
		if insight > bank_cap:
			discarded = insight - bank_cap
			insight = bank_cap
	return {
		"state": {"level": level, "insight": insight},
		"levels_gained": levels_gained,
		"insight_spent": spent,
		"insight_discarded": discarded,
		"full_amount_accepted": discarded == 0,
	}


func array_speed_multiplier(array_level: int) -> float:
	var array_config: Dictionary = _cultivation_config.get(
		"spirit_gathering_array", {}
	)
	return 1.0 + float(array_config.get("speed_bonus_per_level", 0.0)) * array_level


func array_level_cap(major_realm_id: String) -> int:
	var array_config: Dictionary = _cultivation_config.get(
		"spirit_gathering_array", {}
	)
	var caps: Dictionary = array_config.get("level_caps_by_major_realm", {})
	return int(caps.get(major_realm_id, -1))


func array_upgrade_gold_cost(current_level: int) -> int:
	if current_level < 0:
		return -1
	var array_config: Dictionary = _cultivation_config.get(
		"spirit_gathering_array", {}
	)
	var cost_config: Dictionary = array_config.get("gold_cost", {})
	var value := float(cost_config.get("base", 0.0)) * pow(
		float(cost_config.get("growth", 0.0)), float(current_level)
	)
	if not is_finite(value) or value < 0.0 or value > float(MAX_INTEGER):
		return -1
	return floori(value)


func root_reset_gold_cost(global_layer: int) -> int:
	if global_layer <= 0:
		return -1
	var per_layer := int(
		(_cultivation_config.get("spiritual_roots", {}) as Dictionary).get(
			"reset_gold_per_global_layer", 0
		)
	)
	if per_layer <= 0 or global_layer > MAX_INTEGER / per_layer:
		return -1
	return per_layer * global_layer


func cultivation_per_minute(cultivation: Dictionary) -> float:
	var path := get_path(String(cultivation.get("selected_path_id", "")))
	var progression_cultivation: Dictionary = _progression_config.get(
		"cultivation", {}
	)
	return (
		float(progression_cultivation.get("seclusion_per_minute", 0.0))
		* float(path.get("cultivation_multiplier", 0.0))
		* array_speed_multiplier(int(cultivation.get("spirit_gathering_array_level", -1)))
	)


func insight_per_minute(cultivation: Dictionary) -> float:
	var path := get_path(String(cultivation.get("selected_path_id", "")))
	var technique_id := String(cultivation.get("selected_study_technique_id", ""))
	var technique := get_technique(technique_id)
	if path.is_empty() or technique.is_empty() or not is_technique_qualified(
		cultivation, technique_id
	):
		return -1.0
	var multiplier := (
		float(path.get("insight_multiplier", 0.0))
		* array_speed_multiplier(int(cultivation.get("spirit_gathering_array_level", -1)))
	)
	if technique_id == String(path.get("favored_technique_id", "")):
		multiplier *= float(path.get("favored_technique_insight_multiplier", 0.0))
	var root_value: Variant = technique.get("root_affinity_id")
	if root_value != null:
		var effective_level := effective_root_level(cultivation, String(root_value))
		if effective_level < 0:
			return -1.0
		var root_config: Dictionary = _cultivation_config.get("spiritual_roots", {})
		multiplier *= 1.0 + float(
			root_config.get(
				"matching_technique_insight_bonus_per_effective_level", 0.0
			)
		) * effective_level
	return float(_cultivation_config.get("base_insight_per_minute", 0.0)) * multiplier


func crop_growth_multiplier(cultivation: Dictionary, crop_id: String) -> float:
	var crop := get_crop(crop_id)
	if crop.is_empty():
		return -1.0
	var effective_level := effective_root_level(
		cultivation, String(crop.get("root_affinity_id", ""))
	)
	if effective_level < 0:
		return -1.0
	var root_config: Dictionary = _cultivation_config.get("spiritual_roots", {})
	return 1.0 + float(
		root_config.get("matching_crop_growth_bonus_per_effective_level", 0.0)
	) * effective_level


func profession_path_multiplier(cultivation: Dictionary) -> float:
	return float(
		get_path(String(cultivation.get("selected_path_id", ""))).get(
			"profession_exp_multiplier", 0.0
		)
	)


func permanent_pill_cap(pill_id: String, major_realm_id: String) -> int:
	var pill := get_pill(pill_id)
	var per_realm := int(pill.get("maximum_consumptions_per_major_realm", -1))
	if per_realm < 0:
		return -1
	var realm_count := 0
	for realm_value in _progression_config.get("major_realms", []) as Array:
		if typeof(realm_value) != TYPE_DICTIONARY:
			return -1
		realm_count += 1
		if String((realm_value as Dictionary).get("id", "")) == major_realm_id:
			return realm_count * per_realm
	return -1


func favored_basic_technique_id(path_id: String) -> String:
	var path := get_path(path_id)
	var technique_id := String(path.get("favored_technique_id", ""))
	var technique := get_technique(technique_id)
	return (
		technique_id
		if String(technique.get("category", "")) == "basic"
		else ""
	)


func _index_configuration() -> void:
	_paths = _index_by_id(_cultivation_config.get("paths"))
	_techniques = _index_by_id(_cultivation_config.get("techniques"))
	_crops = _index_by_id(_alchemy_config.get("crops"))
	_recipes = _index_by_id(_alchemy_config.get("recipes"))
	for pill_value in _alchemy_config.get("pills", []) as Array:
		if typeof(pill_value) != TYPE_DICTIONARY:
			_valid = false
			continue
		var pill: Dictionary = pill_value
		var pill_id := String(pill.get("resource_id", ""))
		if pill_id.is_empty() or _pills.has(pill_id):
			_valid = false
		else:
			_pills[pill_id] = pill.duplicate(true)
	for root_value in (
		(_cultivation_config.get("spiritual_roots", {}) as Dictionary).get(
			"roots", []
		) as Array
	):
		if typeof(root_value) != TYPE_DICTIONARY:
			_valid = false
			continue
		var root_id := String((root_value as Dictionary).get("id", ""))
		if root_id.is_empty() or _root_ids.has(root_id):
			_valid = false
		else:
			_root_ids[root_id] = true
	for plot_value in _alchemy_config.get("garden_plots", []) as Array:
		if typeof(plot_value) != TYPE_DICTIONARY:
			_valid = false
		else:
			_plots.append((plot_value as Dictionary).duplicate(true))
	_valid = (
		_valid
		and _paths.size() == 3
		and _techniques.size() == 8
		and _root_ids.size() == 5
		and _plots.size() == 3
		and _crops.size() == 3
		and _recipes.size() == 4
		and _pills.size() == 4
		and float(
			(_progression_config.get("cultivation", {}) as Dictionary).get(
				"seclusion_per_minute", 0.0
			)
		) > 0.0
	)


func _index_by_id(value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(value) != TYPE_ARRAY:
		_valid = false
		return result
	for entry_value in value as Array:
		if typeof(entry_value) != TYPE_DICTIONARY:
			_valid = false
			continue
		var entry: Dictionary = entry_value
		var entry_id := String(entry.get("id", ""))
		if entry_id.is_empty() or result.has(entry_id):
			_valid = false
		else:
			result[entry_id] = entry.duplicate(true)
	return result


static func _dictionary_entry(source: Dictionary, entry_id: String) -> Dictionary:
	var value: Variant = source.get(entry_id)
	return (
		(value as Dictionary).duplicate(true)
		if typeof(value) == TYPE_DICTIONARY
		else {}
	)


static func _string_keys(source: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for key in source:
		result.append(String(key))
	result.sort()
	return result
