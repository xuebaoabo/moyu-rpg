class_name DebugEquipmentService
extends RefCounted

const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")

var last_error: String = ""

var _equipment_repository
var _affix_repository
var _equipment_generator
var _inventory
var _loadout
var _next_serial: int = 1


func _init(dependencies: Dictionary = {}) -> void:
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_equipment_generator = dependencies.get("equipment_generator")
	_inventory = dependencies.get("equipment_inventory")
	_loadout = dependencies.get("equipment_loadout")


func is_valid() -> bool:
	return (
		_object_has_methods(
			_equipment_repository,
			["is_valid", "get_template", "get_quality"]
		)
		and bool(_equipment_repository.call("is_valid"))
		and _object_has_methods(_affix_repository, ["is_valid", "get_tier"])
		and bool(_affix_repository.call("is_valid"))
		and _object_has_methods(
			_equipment_generator,
			["is_valid", "validate_generation", "generate", "get_last_error"]
		)
		and bool(_equipment_generator.call("is_valid"))
		and _object_has_methods(
			_inventory, ["has_item", "add_item", "get_last_error"]
		)
		and _object_has_methods(_loadout, ["has_instance_id"])
	)


func generate_to_inventory(
	template_id: String, item_level: int, rarity: int, seed_value: int
):
	last_error = ""
	if not is_valid():
		return _fail("Debug equipment dependencies are unavailable or invalid")
	if template_id.is_empty():
		return _fail("Debug equipment template_id must not be empty")
	var template = _equipment_repository.call("get_template", template_id)
	if template == null:
		return _fail("Unknown Debug equipment template '%s'" % template_id)
	if not EquipmentRarityScript.is_valid(rarity):
		return _fail("Invalid Debug equipment rarity %d" % rarity)
	if (_equipment_repository.call("get_quality", rarity) as Dictionary).is_empty():
		return _fail("Debug equipment rarity is unavailable in formal config")
	var validation_error := String(
		_equipment_generator.call(
			"validate_generation", template, item_level, rarity
		)
	)
	if not validation_error.is_empty():
		return _fail(validation_error)

	var instance_id := _next_available_instance_id(
		template_id, item_level, rarity, seed_value
	)
	var debug_rng = GameRNGScript.new(seed_value)
	var generated = _equipment_generator.call(
		"generate",
		instance_id,
		template,
		item_level,
		rarity,
		debug_rng,
	)
	if generated == null:
		var generation_error := String(
			_equipment_generator.call("get_last_error")
		)
		return _fail(
			generation_error
			if not generation_error.is_empty()
			else "Debug equipment generation failed"
		)
	if not bool(_inventory.call("add_item", generated)):
		var inventory_error := String(_inventory.call("get_last_error"))
		return _fail(
			inventory_error
			if not inventory_error.is_empty()
			else "Debug equipment Inventory insert failed"
		)
	return generated


func get_last_error() -> String:
	return last_error


func _next_available_instance_id(
	template_id: String, item_level: int, rarity: int, seed_value: int
) -> String:
	var rarity_id := EquipmentRarityScript.to_id(rarity)
	while true:
		var candidate := "debug-%s-%d-%s-%d-%d" % [
			template_id,
			item_level,
			rarity_id,
			seed_value,
			_next_serial,
		]
		_next_serial += 1
		if (
			not bool(_inventory.call("has_item", candidate))
			and not bool(_loadout.call("has_instance_id", candidate))
		):
			return candidate
	return ""


func _fail(message: String):
	last_error = message
	return null


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
