class_name SaveV2Fixture
extends RefCounted


static func from_v3(v3_document: Dictionary) -> Dictionary:
	var wallet: Dictionary = (v3_document["wallet"] as Dictionary).duplicate(true)
	var source_materials: Dictionary = wallet["materials"]
	wallet["materials"] = {
		"equipment_essence": int(source_materials["equipment_essence"]),
		"body_refinement_core": int(source_materials["body_refinement_core"]),
		"qi_gathering_core": int(source_materials["qi_gathering_core"]),
		"foundation_establishment_core": int(
			source_materials["foundation_establishment_core"]
		),
	}
	var equipment: Dictionary = (v3_document["equipment"] as Dictionary).duplicate(true)
	var legacy_instances: Array[Dictionary] = []
	for instance_value in equipment["instances"] as Array:
		var instance: Dictionary = (instance_value as Dictionary).duplicate(true)
		instance.erase("legendary_rule_id")
		instance.erase("locked")
		legacy_instances.append(instance)
	equipment["instances"] = legacy_instances
	return {
		"save_version": 2,
		"saved_at_unix": int(v3_document["saved_at_unix"]),
		"character": (v3_document["character"] as Dictionary).duplicate(true),
		"progression": (v3_document["progression"] as Dictionary).duplicate(true),
		"wallet": wallet,
		"equipment": equipment,
		"gameplay_settings": {
			"safe_common_enabled": bool(
				(v3_document["gameplay_settings"] as Dictionary)["safe_common_enabled"]
			),
		},
	}
