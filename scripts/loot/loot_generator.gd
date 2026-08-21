class_name LootGenerator
extends RefCounted

const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")

var last_error: String = ""

var _loot_repository
var _equipment_repository
var _equipment_generator
var _stage_repository
var _root_loot_seed_stream
var _loot_rng_factory: Callable
var _instance_id_factory: Callable


func _init(dependencies: Dictionary = {}) -> void:
	_loot_repository = dependencies.get("loot_repository")
	_equipment_repository = dependencies.get("equipment_repository")
	_equipment_generator = dependencies.get("equipment_generator")
	_stage_repository = dependencies.get("stage_repository")
	_root_loot_seed_stream = dependencies.get("root_loot_seed_stream")

	var loot_rng_factory_value: Variant = dependencies.get("loot_rng_factory")
	if typeof(loot_rng_factory_value) == TYPE_CALLABLE:
		_loot_rng_factory = loot_rng_factory_value
	else:
		_loot_rng_factory = Callable(self, "_create_default_loot_rng")
	var instance_id_factory_value: Variant = dependencies.get("instance_id_factory")
	if typeof(instance_id_factory_value) == TYPE_CALLABLE:
		_instance_id_factory = instance_id_factory_value


func generate_for_battle_finished(session_event: Dictionary):
	last_error = ""
	var event_error := _validate_battle_finished_event(session_event)
	if not event_error.is_empty():
		return _fail_before_seed(event_error)
	var payload: Dictionary = session_event["payload"]
	if String(payload["outcome"]) != "victory":
		return null

	var preflight := _build_preflight(session_event)
	var preflight_error := String(preflight.get("error", ""))
	if not preflight_error.is_empty():
		return _fail_before_seed(preflight_error)

	var loot_seed := int(_root_loot_seed_stream.call("next_seed"))
	var loot_rng = _loot_rng_factory.call(loot_seed)
	if (
		typeof(loot_rng) != TYPE_OBJECT
		or loot_rng == null
		or loot_rng == _root_loot_seed_stream
		or not loot_rng.has_method("next_float")
	):
		return _fail_after_seed(preflight, loot_seed, "per-victory Loot RNG creation failed")

	var enemy_type_id := String(preflight["enemy_type_id"])
	var drop_count := _determine_drop_count(enemy_type_id, loot_rng)
	var template_ids: Array[String] = preflight["template_ids"]
	var item_level_minimum := int(preflight["item_level_minimum"])
	var item_level_maximum := int(preflight["item_level_maximum"])
	var generated_drops: Array = []
	var generated_instance_ids: Dictionary = {}
	for drop_index in range(drop_count):
		var instance_id_value: Variant = _instance_id_factory.call(
			int(preflight["source_session_event_sequence"]),
			int(preflight["battle_serial"]),
			int(preflight["stage_number"]),
			drop_index
		)
		if typeof(instance_id_value) != TYPE_STRING or String(instance_id_value).is_empty():
			return _fail_after_seed(
				preflight,
				loot_seed,
				"instance_id factory returned an invalid ID for drop %d" % drop_index
			)
		var instance_id := String(instance_id_value)
		if generated_instance_ids.has(instance_id):
			return _fail_after_seed(
				preflight,
				loot_seed,
				"instance_id factory returned duplicate ID '%s'" % instance_id
			)
		generated_instance_ids[instance_id] = true

		var template_index := _roll_index(loot_rng, template_ids.size())
		var template = _equipment_repository.get_template(template_ids[template_index])
		var item_level := item_level_minimum + _roll_index(
			loot_rng, item_level_maximum - item_level_minimum + 1
		)
		var rarity_roll := float(loot_rng.call("next_float"))
		var rarity := int(_loot_repository.rarity_for_roll(rarity_roll))
		var equipment = _equipment_generator.call(
			"generate",
			instance_id,
			template,
			item_level,
			rarity,
			loot_rng
		)
		if equipment == null:
			var equipment_error := "equipment generation failed"
			if _object_has_method(_equipment_generator, "get_last_error"):
				equipment_error = String(_equipment_generator.call("get_last_error"))
			return _fail_after_seed(preflight, loot_seed, equipment_error)
		generated_drops.append(equipment)

	return LootResultScript.new(
		int(preflight["source_session_event_sequence"]),
		int(preflight["battle_serial"]),
		int(preflight["stage_number"]),
		enemy_type_id,
		loot_seed,
		generated_drops
	)


func get_last_error() -> String:
	return last_error


func _build_preflight(session_event: Dictionary) -> Dictionary:
	var configuration_error := _get_configuration_error()
	if not configuration_error.is_empty():
		return {"error": configuration_error}
	var payload: Dictionary = session_event["payload"]
	var stage_number := int(payload["stage_number"])
	var stage_value: Variant = _stage_repository.call("get_stage", stage_number)
	if typeof(stage_value) != TYPE_DICTIONARY:
		return {"error": "Stage %d is unavailable" % stage_number}
	var stage: Dictionary = stage_value
	if stage.is_empty() or int(stage.get("number", 0)) != stage_number:
		return {"error": "Stage %d is unavailable" % stage_number}
	var enemy_type_id := String(stage.get("enemy_type_id", ""))
	if not _loot_repository.is_supported_enemy_type(enemy_type_id):
		return {"error": "Stage %d has unsupported enemy type '%s'" % [stage_number, enemy_type_id]}
	var minimum_value: Variant = stage.get("item_level_min")
	var maximum_value: Variant = stage.get("item_level_max")
	if not _is_integer_number(minimum_value) or not _is_integer_number(maximum_value):
		return {"error": "Stage %d has a non-integer ItemLevel range" % stage_number}
	var item_level_minimum := int(minimum_value)
	var item_level_maximum := int(maximum_value)
	if item_level_minimum < 1 or item_level_maximum < item_level_minimum:
		return {
			"error": "Stage %d has invalid ItemLevel range %d..%d"
			% [stage_number, item_level_minimum, item_level_maximum]
		}

	var template_ids_value: Variant = _equipment_repository.call("get_template_ids")
	if typeof(template_ids_value) != TYPE_ARRAY:
		return {"error": "equipment Template pool is unavailable"}
	var template_ids: Array[String] = []
	var seen_template_ids: Dictionary = {}
	for template_id_value in template_ids_value:
		var template_id := String(template_id_value)
		if template_id.is_empty() or seen_template_ids.has(template_id):
			return {"error": "equipment Template pool is invalid"}
		seen_template_ids[template_id] = true
		template_ids.append(template_id)
	if template_ids.is_empty():
		return {"error": "equipment Template pool must not be empty"}

	var generation_error := _validate_generation_paths(
		template_ids, item_level_minimum, item_level_maximum
	)
	if not generation_error.is_empty():
		return {"error": generation_error}
	return {
		"source_session_event_sequence": int(session_event["sequence"]),
		"battle_serial": int(payload["battle_serial"]),
		"stage_number": stage_number,
		"enemy_type_id": enemy_type_id,
		"item_level_minimum": item_level_minimum,
		"item_level_maximum": item_level_maximum,
		"template_ids": template_ids,
	}


func _get_configuration_error() -> String:
	if (
		not _object_has_method(_loot_repository, "is_valid")
		or not bool(_loot_repository.call("is_valid"))
		or not _object_has_method(_loot_repository, "is_supported_enemy_type")
		or not _object_has_method(_loot_repository, "get_normal_drop_chance")
		or not _object_has_method(_loot_repository, "get_guaranteed_equipment_count")
		or not _object_has_method(_loot_repository, "rarity_for_roll")
	):
		return "LootRepository is unavailable or invalid"
	if (
		not _object_has_method(_equipment_repository, "is_valid")
		or not bool(_equipment_repository.call("is_valid"))
		or not _object_has_method(_equipment_repository, "get_template_ids")
		or not _object_has_method(_equipment_repository, "get_template")
	):
		return "EquipmentRepository is unavailable or invalid"
	if (
		not _object_has_method(_equipment_generator, "is_valid")
		or not bool(_equipment_generator.call("is_valid"))
		or not _object_has_method(_equipment_generator, "validate_generation")
		or not _object_has_method(_equipment_generator, "generate")
	):
		return "EquipmentGenerator is unavailable or invalid"
	if not _object_has_method(_stage_repository, "get_stage"):
		return "StageRepository is unavailable"
	if not _object_has_method(_root_loot_seed_stream, "next_seed"):
		return "root Loot seed stream is unavailable"
	if not _loot_rng_factory.is_valid():
		return "per-victory Loot RNG factory is unavailable"
	if not _instance_id_factory.is_valid():
		return "instance_id factory is unavailable"
	return ""


func _validate_generation_paths(
	template_ids: Array[String], item_level_minimum: int, item_level_maximum: int
) -> String:
	var item_levels: Array[int] = [item_level_minimum]
	if item_level_maximum != item_level_minimum:
		item_levels.append(item_level_maximum)
	for template_id in template_ids:
		var template = _equipment_repository.call("get_template", template_id)
		if template == null:
			return "equipment Template '%s' is unavailable" % template_id
		for rarity in EquipmentRarityScript.all_values():
			for item_level in item_levels:
				var validation_error := String(
					_equipment_generator.call(
						"validate_generation", template, item_level, rarity
					)
				)
				if not validation_error.is_empty():
					return "Loot preflight failed: %s" % validation_error
	return ""


func _determine_drop_count(enemy_type_id: String, loot_rng) -> int:
	if enemy_type_id == LootRepositoryScript.ENEMY_TYPE_NORMAL:
		return 1 if _roll_chance(loot_rng, _loot_repository.get_normal_drop_chance()) else 0
	return _loot_repository.get_guaranteed_equipment_count(enemy_type_id)


func _roll_chance(loot_rng, chance: float) -> bool:
	if chance <= 0.0:
		return false
	if chance >= 1.0:
		return true
	return clampf(float(loot_rng.call("next_float")), 0.0, 1.0) < chance


func _roll_index(loot_rng, option_count: int) -> int:
	if option_count <= 1:
		return 0
	var roll := clampf(float(loot_rng.call("next_float")), 0.0, 1.0)
	return mini(floori(roll * float(option_count)), option_count - 1)


func _validate_battle_finished_event(session_event: Dictionary) -> String:
	if String(session_event.get("type", "")) != "battle_finished":
		return "expected a battle_finished Session event"
	if not _is_integer_number(session_event.get("sequence")) or int(session_event["sequence"]) <= 0:
		return "battle_finished event has an invalid sequence"
	var payload_value: Variant = session_event.get("payload")
	if typeof(payload_value) != TYPE_DICTIONARY:
		return "battle_finished event has an invalid payload"
	var payload: Dictionary = payload_value
	for field_id in ["battle_serial", "stage_number"]:
		if not _is_integer_number(payload.get(field_id)) or int(payload[field_id]) <= 0:
			return "battle_finished event has an invalid %s" % field_id
	var outcome := String(payload.get("outcome", ""))
	if outcome not in ["victory", "defeat", "timeout"]:
		return "battle_finished event has unsupported outcome '%s'" % outcome
	return ""


func _fail_before_seed(message: String):
	last_error = message
	return null


func _fail_after_seed(preflight: Dictionary, loot_seed: int, message: String):
	last_error = message
	return LootResultScript.new(
		int(preflight["source_session_event_sequence"]),
		int(preflight["battle_serial"]),
		int(preflight["stage_number"]),
		String(preflight["enemy_type_id"]),
		loot_seed,
		[],
		message
	)


func _create_default_loot_rng(seed_value: int):
	return GameRNGScript.new(seed_value)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_number(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), float(int(value)))
