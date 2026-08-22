class_name DebugCharacterBuilder
extends RefCounted

const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

const ERROR_INVALID_CONFIG := "invalid_config"
const ERROR_FORBIDDEN_REALM_INPUT := "forbidden_realm_input"
const ERROR_INVALID_GLOBAL_LAYER := "invalid_global_layer"
const ERROR_INVALID_LEVEL := "invalid_level"
const ERROR_INVALID_PROFESSION := "invalid_profession"
const ERROR_INVALID_PROFESSION_LEVEL := "invalid_profession_level"
const ERROR_INVALID_PROGRESS_VALUE := "invalid_progress_value"
const ERROR_LEVEL_UP_FAILED := "level_up_failed"
const ERROR_BREAKTHROUGH_FAILED := "breakthrough_failed"

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _realm_layer_resolver
var _last_error: String = ""


func _init(
	core_stats_config: Dictionary = {},
	progression_config: Dictionary = {},
	equipment_slots_config: Dictionary = {},
	professions_config: Dictionary = {}
) -> void:
	_core_stats_config = core_stats_config.duplicate(true)
	_progression_config = progression_config.duplicate(true)
	_equipment_slots_config = equipment_slots_config.duplicate(true)
	_professions_config = professions_config.duplicate(true)
	_realm_layer_resolver = RealmLayerResolverScript.new(_progression_config)


func build(request: Dictionary):
	_last_error = ""
	if not _has_valid_config():
		return _reject(ERROR_INVALID_CONFIG)
	for forbidden_id in ["major_realm", "major_realm_id", "minor_layer"]:
		if request.has(forbidden_id):
			return _reject(ERROR_FORBIDDEN_REALM_INPUT)

	var level := int(request.get("level", 0))
	var global_layer := int(request.get("global_layer", 0))
	var profession_id := String(request.get("profession_id", ""))
	var profession_level := int(request.get("profession_level", 0))
	var current_exp := int(request.get("current_exp", 0))
	var cultivation := int(request.get("cultivation", 0))
	var level_rules: Dictionary = _progression_config.get("character_level", {})
	var profession_rules: Dictionary = _progression_config.get(
		"profession_level", {}
	)
	var minimum_level := int(level_rules.get("minimum", 0))
	var maximum_level := int(level_rules.get("maximum", 0))
	var minimum_profession_level := int(profession_rules.get("minimum", 0))
	var maximum_profession_level := int(
		profession_rules.get("alpha_maximum", 0)
	)
	if level < minimum_level or level > maximum_level:
		return _reject(ERROR_INVALID_LEVEL)
	var layer_mapping := derive_layer(global_layer)
	if layer_mapping.is_empty():
		return _reject(ERROR_INVALID_GLOBAL_LAYER)
	if not _profession_exists(profession_id):
		return _reject(ERROR_INVALID_PROFESSION)
	if (
		profession_level < minimum_profession_level
		or profession_level > maximum_profession_level
	):
		return _reject(ERROR_INVALID_PROFESSION_LEVEL)
	if current_exp < 0 or cultivation < 0:
		return _reject(ERROR_INVALID_PROGRESS_VALUE)

	var state = CharacterStateScript.create_default(
		_core_stats_config,
		_progression_config,
		_equipment_slots_config,
		profession_id,
	)
	var growth: Dictionary = _core_stats_config.get(
		"foundation_growth_per_level", {}
	)
	var minimum_global_layer := int(
		(_progression_config.get("state_defaults", {}) as Dictionary).get(
			"global_layer", 0
		)
	)
	for next_global_layer in range(minimum_global_layer + 1, global_layer + 1):
		if not _advance_to_level(state, maximum_level, growth, maximum_level):
			return _reject(ERROR_LEVEL_UP_FAILED)
		var next_mapping := derive_layer(next_global_layer)
		if next_mapping.is_empty() or not bool(
			state.apply_layer_breakthrough(
				next_global_layer,
				String(next_mapping.get("major_realm_id", "")),
				int(next_mapping.get("minor_layer", 0)),
			)
		):
			return _reject(ERROR_BREAKTHROUGH_FAILED)
	if not _advance_to_level(state, level, growth, maximum_level):
		return _reject(ERROR_LEVEL_UP_FAILED)
	state.current_exp = current_exp
	state.cultivation = cultivation
	state.set_active_profession_progress(profession_level, 0)
	return state


func derive_layer(global_layer: int) -> Dictionary:
	return _realm_layer_resolver.resolve(global_layer)


func get_global_layer_bounds() -> Dictionary:
	return _realm_layer_resolver.get_global_layer_bounds()


func get_last_error() -> String:
	return _last_error


func _advance_to_level(
	state, target_level: int, growth: Dictionary, maximum_level: int
) -> bool:
	while int(state.level) < target_level:
		if not bool(state.level_up(growth, maximum_level)):
			return false
	return int(state.level) == target_level


func _profession_exists(profession_id: String) -> bool:
	for profession_value in _professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		if String((profession_value as Dictionary).get("id", "")) == profession_id:
			return true
	return false


func _has_valid_config() -> bool:
	return (
		not _core_stats_config.is_empty()
		and not _progression_config.is_empty()
		and not _equipment_slots_config.is_empty()
		and not _professions_config.is_empty()
		and not get_global_layer_bounds().is_empty()
	)


func _reject(error_id: String):
	_last_error = error_id
	return null
