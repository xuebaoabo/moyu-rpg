class_name CultivationDomainState
extends RefCounted

const BASIC_TECHNIQUE_IDS: Array[String] = [
	"body_tempering_art",
	"bone_forging_art",
	"dao_comprehension_art",
]
const INHERITANCE_TECHNIQUE_IDS: Array[String] = [
	"metal_spirit_art",
	"wood_spirit_art",
	"water_spirit_art",
	"fire_spirit_art",
	"earth_spirit_art",
]
const ROOT_IDS: Array[String] = ["metal", "wood", "water", "fire", "earth"]
const PERMANENT_PILL_IDS: Array[String] = [
	"body_tempering_pill",
	"bone_forging_pill",
]
const SNAPSHOT_FIELDS: Array[String] = [
	"selected_path_id",
	"selected_study_technique_id",
	"spirit_gathering_array_level",
	"techniques",
	"spiritual_root_allocations",
	"equipped_inheritance_technique_ids",
	"garden_plots",
	"pill_consumed_counts",
]

var _path_ids: Dictionary = {}
var _technique_ids: Dictionary = {}
var _crop_ids: Dictionary = {}
var _crop_cycle_seconds: Dictionary = {}
var _snapshot: Dictionary = {}
var _config_valid := true


func _init(cultivation_config: Dictionary = {}, alchemy_config: Dictionary = {}) -> void:
	_index_ids(cultivation_config, alchemy_config)
	_snapshot = default_snapshot()


static func default_snapshot() -> Dictionary:
	var techniques := {}
	for technique_id in BASIC_TECHNIQUE_IDS:
		techniques[technique_id] = {"level": 1, "insight": 0}
	for technique_id in INHERITANCE_TECHNIQUE_IDS:
		techniques[technique_id] = {"level": 0, "insight": 0}
	var roots := {}
	for root_id in ROOT_IDS:
		roots[root_id] = 0
	return {
		"selected_path_id": "body_tempering",
		"selected_study_technique_id": "body_tempering_art",
		"spirit_gathering_array_level": 0,
		"techniques": techniques,
		"spiritual_root_allocations": roots,
		"equipped_inheritance_technique_ids": [null, null],
		"garden_plots": [
			{"crop_id": "spirit_gathering_herb", "progress_seconds": 0.0},
			{"crop_id": null, "progress_seconds": 0.0},
			{"crop_id": null, "progress_seconds": 0.0},
		],
		"pill_consumed_counts": {
			"body_tempering_pill": 0,
			"bone_forging_pill": 0,
		},
	}


func is_valid() -> bool:
	return _config_valid and _validate_snapshot(_snapshot)


func to_dictionary() -> Dictionary:
	return _snapshot.duplicate(true)


func can_restore_snapshot(snapshot: Dictionary) -> bool:
	return _config_valid and _validate_snapshot(snapshot)


func restore_snapshot(snapshot: Dictionary) -> bool:
	if not can_restore_snapshot(snapshot):
		return false
	_snapshot = snapshot.duplicate(true)
	return _snapshot == snapshot


func _index_ids(cultivation_config: Dictionary, alchemy_config: Dictionary) -> void:
	for entry_value in cultivation_config.get("paths", []) as Array:
		if typeof(entry_value) == TYPE_DICTIONARY:
			_path_ids[String((entry_value as Dictionary).get("id", ""))] = true
	for entry_value in cultivation_config.get("techniques", []) as Array:
		if typeof(entry_value) == TYPE_DICTIONARY:
			_technique_ids[String((entry_value as Dictionary).get("id", ""))] = true
	for entry_value in alchemy_config.get("crops", []) as Array:
		if typeof(entry_value) == TYPE_DICTIONARY:
			var crop: Dictionary = entry_value
			var crop_id := String(crop.get("id", ""))
			_crop_ids[crop_id] = true
			_crop_cycle_seconds[crop_id] = float(crop.get("base_cycle_seconds", 0.0))
	_config_valid = (
		_path_ids.size() == 3
		and _technique_ids.size() == 8
		and _crop_ids.size() == 3
	)


func _validate_snapshot(snapshot: Dictionary) -> bool:
	if not _has_exact_fields(snapshot, SNAPSHOT_FIELDS):
		return false
	if not _path_ids.has(String(snapshot.get("selected_path_id", ""))):
		return false
	if not _technique_ids.has(String(snapshot.get("selected_study_technique_id", ""))):
		return false
	if typeof(snapshot.get("spirit_gathering_array_level")) != TYPE_INT:
		return false
	if int(snapshot["spirit_gathering_array_level"]) < 0:
		return false
	return (
		_validate_techniques(snapshot.get("techniques"))
		and _validate_roots(snapshot.get("spiritual_root_allocations"))
		and _validate_equipped(snapshot.get("equipped_inheritance_technique_ids"))
		and _validate_garden(snapshot.get("garden_plots"))
		and _validate_pills(snapshot.get("pill_consumed_counts"))
	)


func _validate_techniques(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var techniques: Dictionary = value
	var expected := BASIC_TECHNIQUE_IDS + INHERITANCE_TECHNIQUE_IDS
	if not _has_exact_fields(techniques, expected):
		return false
	for technique_id in expected:
		var state_value: Variant = techniques[technique_id]
		if typeof(state_value) != TYPE_DICTIONARY:
			return false
		var state: Dictionary = state_value
		if not _has_exact_fields(state, ["level", "insight"]):
			return false
		if typeof(state["level"]) != TYPE_INT or typeof(state["insight"]) != TYPE_INT:
			return false
		var minimum_level := 0 if technique_id in INHERITANCE_TECHNIQUE_IDS else 1
		if int(state["level"]) < minimum_level or int(state["insight"]) < 0:
			return false
	return true


func _validate_roots(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var roots: Dictionary = value
	if not _has_exact_fields(roots, ROOT_IDS):
		return false
	for root_id in ROOT_IDS:
		if typeof(roots[root_id]) != TYPE_INT or int(roots[root_id]) < 0:
			return false
	return true


func _validate_equipped(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 2:
		return false
	var seen: Dictionary = {}
	for technique_id_value in value as Array:
		if technique_id_value == null:
			continue
		if typeof(technique_id_value) != TYPE_STRING:
			return false
		var technique_id := String(technique_id_value)
		if not technique_id in INHERITANCE_TECHNIQUE_IDS or seen.has(technique_id):
			return false
		seen[technique_id] = true
	return true


func _validate_garden(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 3:
		return false
	for plot_value in value as Array:
		if typeof(plot_value) != TYPE_DICTIONARY:
			return false
		var plot: Dictionary = plot_value
		if not _has_exact_fields(plot, ["crop_id", "progress_seconds"]):
			return false
		var crop_id_value: Variant = plot["crop_id"]
		if crop_id_value != null and (
			typeof(crop_id_value) != TYPE_STRING
			or not _crop_ids.has(String(crop_id_value))
		):
			return false
		var progress_value: Variant = plot["progress_seconds"]
		if typeof(progress_value) != TYPE_INT and typeof(progress_value) != TYPE_FLOAT:
			return false
		var progress := float(progress_value)
		if not is_finite(progress) or progress < 0.0:
			return false
		if crop_id_value == null and not is_zero_approx(progress):
			return false
		if (
			crop_id_value != null
			and progress >= float(_crop_cycle_seconds.get(String(crop_id_value), 0.0))
		):
			return false
	return true


func _validate_pills(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var counts: Dictionary = value
	if not _has_exact_fields(counts, PERMANENT_PILL_IDS):
		return false
	for pill_id in PERMANENT_PILL_IDS:
		if typeof(counts[pill_id]) != TYPE_INT or int(counts[pill_id]) < 0:
			return false
	return true


static func _has_exact_fields(value: Dictionary, fields: Array[String]) -> bool:
	if value.size() != fields.size():
		return false
	for field in fields:
		if not value.has(field):
			return false
	return true
