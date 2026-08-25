class_name SaveV2ToV3Migrator
extends RefCounted

const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const SaveV2ValidatorScript = preload("res://scripts/save/save_v2_validator.gd")
const SaveV3ValidatorScript = preload("res://scripts/save/save_v3_validator.gd")

const LEGENDARY_RULE_IDS: Array[String] = [
	"burn_can_crit",
	"crit_extra_cooldown_reduction",
	"basic_attack_follow_up",
	"low_hp_crit_damage",
	"skill_empowers_basic_attack",
	"boss_opening_damage",
	"basic_attacks_empower_skill",
	"burn_expiration_explosion",
]
const NEW_MATERIAL_IDS: Array[String] = [
	"spirit_gathering_herb",
	"body_tempering_flower",
	"insight_fruit",
	"cultivation_pill",
	"body_tempering_pill",
	"bone_forging_pill",
	"insight_pill",
]

var _v2_validator
var _v3_validator


func _init(dependencies: Dictionary = {}) -> void:
	_v2_validator = SaveV2ValidatorScript.new(dependencies)
	_v3_validator = SaveV3ValidatorScript.new(dependencies)


func migrate(document: Variant) -> Dictionary:
	var validation: Dictionary = _v2_validator.validate_and_normalize(document)
	if not bool(validation.get("success", false)):
		return validation
	var source: Dictionary = validation["data"]
	var wallet: Dictionary = (source["wallet"] as Dictionary).duplicate(true)
	var materials: Dictionary = (wallet["materials"] as Dictionary).duplicate(true)
	for resource_id in NEW_MATERIAL_IDS:
		materials[resource_id] = 0
	wallet["materials"] = materials

	var equipment: Dictionary = (source["equipment"] as Dictionary).duplicate(true)
	var migrated_instances: Array[Dictionary] = []
	var discovered: Dictionary = {}
	for instance_value in equipment["instances"] as Array:
		var instance: Dictionary = (instance_value as Dictionary).duplicate(true)
		if String(instance["rarity"]) == "legendary":
			var rule_id := rule_id_for_legacy_instance(String(instance["instance_id"]))
			instance["legendary_rule_id"] = rule_id
			instance["locked"] = true
			discovered[rule_id] = true
		else:
			instance["legendary_rule_id"] = ""
			instance["locked"] = false
		migrated_instances.append(instance)
	equipment["instances"] = migrated_instances
	var discovered_ids: Array[String] = []
	for rule_id in LEGENDARY_RULE_IDS:
		if discovered.has(rule_id):
			discovered_ids.append(rule_id)
	var settings: Dictionary = (source["gameplay_settings"] as Dictionary).duplicate(true)
	settings["rare_clear_downgrade_enabled"] = false
	var migrated := {
		"save_version": SaveV3ValidatorScript.SAVE_VERSION,
		"saved_at_unix": int(source["saved_at_unix"]),
		"character": (source["character"] as Dictionary).duplicate(true),
		"progression": (source["progression"] as Dictionary).duplicate(true),
		"wallet": wallet,
		"equipment": equipment,
		"cultivation": CultivationDomainStateScript.default_snapshot(),
		"collection": {"discovered_legendary_rule_ids": discovered_ids},
		"gameplay_settings": settings,
	}
	return _v3_validator.validate_and_normalize(migrated)


static func rule_id_for_legacy_instance(instance_id: String) -> String:
	var hash_value: int = 2166136261
	for byte_value in instance_id.to_utf8_buffer():
		hash_value = ((hash_value ^ int(byte_value)) * 16777619) & 0xFFFFFFFF
	return LEGENDARY_RULE_IDS[hash_value % LEGENDARY_RULE_IDS.size()]
