class_name SaveV1Fixture
extends RefCounted


static func from_v2(
	v2_document: Dictionary, current_stage_number: int
) -> Dictionary:
	var progression: Dictionary = v2_document["progression"]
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
		"wallet": (v2_document["wallet"] as Dictionary).duplicate(true),
		"equipment": (v2_document["equipment"] as Dictionary).duplicate(true),
		"gameplay_settings": (
			v2_document["gameplay_settings"] as Dictionary
		).duplicate(true),
	}
