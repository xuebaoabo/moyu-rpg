class_name SaveV1Fixture
extends RefCounted


static func from_v2(
	v2_document: Dictionary, current_stage_number: int
) -> Dictionary:
	var progression: Dictionary = v2_document["progression"]
	var wallet: Dictionary = (v2_document["wallet"] as Dictionary).duplicate(true)
	var source_materials: Dictionary = wallet["materials"]
	wallet["materials"] = {
		"equipment_essence": int(source_materials["equipment_essence"]),
		"body_refinement_core": int(source_materials["body_refinement_core"]),
		"qi_gathering_core": int(source_materials["qi_gathering_core"]),
		"foundation_establishment_core": int(
			source_materials["foundation_establishment_core"]
		),
	}
	var equipment: Dictionary = (v2_document["equipment"] as Dictionary).duplicate(true)
	var legacy_instances: Array[Dictionary] = []
	for instance_value in equipment["instances"] as Array:
		var instance: Dictionary = (instance_value as Dictionary).duplicate(true)
		instance.erase("legendary_rule_id")
		instance.erase("locked")
		legacy_instances.append(instance)
	equipment["instances"] = legacy_instances
	return {
		"save_version": 1,
		"saved_at_unix": int(v2_document["saved_at_unix"]),
		"character": (v2_document["character"] as Dictionary).duplicate(true),
		"progression": {
			"current_stage_number": current_stage_number,
			"highest_cleared_stage": int(progression["highest_cleared_stage"]),
			"highest_stable_normal_stage": int(
				progression["highest_stable_normal_stage"]
			),
			"progression_complete": bool(progression["progression_complete"]),
		},
		"wallet": wallet,
		"equipment": equipment,
		"gameplay_settings": {
			"safe_common_enabled": bool(
				(v2_document["gameplay_settings"] as Dictionary)["safe_common_enabled"]
			),
		},
	}
