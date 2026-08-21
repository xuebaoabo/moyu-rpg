extends "res://tests/support/test_suite.gd"

const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentTemplateScript = preload("res://scripts/equipment/equipment_template.gd")


func run() -> void:
	_test_equipment_template_creation()
	_test_equipment_instance_fixed_attributes()
	_test_equipment_slot_enum()
	_test_equipment_rarity_enum()


func _test_equipment_template_creation() -> void:
	var base_stats := {
		"atk": 6.0,
		"scaling": {"item_level_growth": 1.12},
	}
	var template = EquipmentTemplateScript.new(
		"training_sword",
		"练习剑",
		EquipmentSlotScript.WEAPON,
		base_stats,
		"default"
	)

	assert_equal(template.id, "training_sword", "equipment template keeps its id")
	assert_equal(template.name, "练习剑", "equipment template keeps its display name")
	assert_equal(template.slot, EquipmentSlotScript.WEAPON, "equipment template keeps its slot")
	assert_approx(float(template.base_stats.get("atk", 0.0)), 6.0, "template keeps base stats")
	assert_equal(
		template.affix_pool_id,
		"default",
		"template keeps one stable affix pool id"
	)

	base_stats["atk"] = 999.0
	var input_scaling: Dictionary = base_stats["scaling"]
	input_scaling["item_level_growth"] = 9.0
	assert_approx(
		float(template.base_stats.get("atk", 0.0)),
		6.0,
		"template base stats are isolated from constructor input"
	)
	var stored_scaling: Dictionary = template.base_stats["scaling"]
	assert_approx(
		float(stored_scaling.get("item_level_growth", 0.0)),
		1.12,
		"template nested base stat definitions are deeply copied"
	)

	var saved_template: Dictionary = template.to_dictionary()
	assert_equal(saved_template.get("slot"), "weapon", "template exports a stable slot id")
	assert_equal(
		saved_template.get("affix_pool_id"),
		"default",
		"template exports its stable affix pool id"
	)
	assert_false(
		saved_template.has("affix_pool_ids"),
		"template does not embed a list of affix definitions or pool ids"
	)
	var saved_base_stats: Dictionary = saved_template["base_stats"]
	saved_base_stats["atk"] = -1.0
	assert_approx(
		float(template.base_stats.get("atk", 0.0)),
		6.0,
		"mutating exported base stats does not change the template"
	)


func _test_equipment_instance_fixed_attributes() -> void:
	var main_stats := {
		"atk": 18.75,
		"hp": 24.0,
	}
	var affixes: Array[Dictionary] = [
		{
			"affix_id": "attack_percent",
			"tier_id": "t2",
			"value": 0.075,
			"metadata": {"source": "loot_roll"},
		},
		{
			"affix_id": "crit_rate",
			"tier_id": "t2",
			"value": 0.025,
		},
	]
	var instance = EquipmentInstanceScript.new(
		"equipment-000001",
		"training_sword",
		12,
		EquipmentRarityScript.RARE,
		main_stats,
		affixes
	)

	assert_equal(instance.instance_id, "equipment-000001", "equipment instance keeps instance id")
	assert_equal(instance.template_id, "training_sword", "equipment instance keeps template id")
	assert_equal(instance.item_level, 12, "equipment instance keeps item level")
	assert_equal(instance.rarity, EquipmentRarityScript.RARE, "equipment instance keeps rarity")
	assert_approx(float(instance.main_stats.get("atk", 0.0)), 18.75, "instance keeps rolled main stats")
	assert_equal(instance.affixes.size(), 2, "instance keeps every rolled affix")
	assert_approx(float(instance.affixes[0].get("value", 0.0)), 0.075, "instance keeps rolled affix values")

	main_stats["atk"] = 999.0
	affixes[0]["value"] = 0.999
	var input_metadata: Dictionary = affixes[0]["metadata"]
	input_metadata["source"] = "mutated"
	assert_approx(
		float(instance.main_stats.get("atk", 0.0)),
		18.75,
		"instance main stats are fixed independently of generator input"
	)
	assert_approx(
		float(instance.affixes[0].get("value", 0.0)),
		0.075,
		"instance affix values are fixed independently of generator input"
	)
	var stored_metadata: Dictionary = instance.affixes[0]["metadata"]
	assert_equal(
		stored_metadata.get("source"),
		"loot_roll",
		"instance nested affix data is deeply copied"
	)

	var saved_instance: Dictionary = instance.to_dictionary()
	assert_equal(saved_instance.size(), 6, "instance exports only its six M3-01 save fields")
	assert_equal(saved_instance.get("rarity"), "rare", "instance exports a stable rarity id")
	assert_false(saved_instance.has("seed"), "instance never relies on a seed for reconstruction")
	var saved_main_stats: Dictionary = saved_instance["main_stats"]
	saved_main_stats["atk"] = -1.0
	var saved_affixes: Array = saved_instance["affixes"]
	var first_saved_affix: Dictionary = saved_affixes[0]
	first_saved_affix["value"] = -1.0
	assert_approx(
		float(instance.main_stats.get("atk", 0.0)),
		18.75,
		"mutating exported main stats does not change the instance"
	)
	assert_approx(
		float(instance.affixes[0].get("value", 0.0)),
		0.075,
		"mutating exported affixes does not change the instance"
	)


func _test_equipment_slot_enum() -> void:
	var expected_slots := {
		EquipmentSlotScript.WEAPON: "weapon",
		EquipmentSlotScript.HELMET: "helmet",
		EquipmentSlotScript.CHEST: "chest",
		EquipmentSlotScript.GLOVES: "gloves",
		EquipmentSlotScript.BOOTS: "boots",
		EquipmentSlotScript.NECKLACE: "necklace",
		EquipmentSlotScript.RING: "ring",
		EquipmentSlotScript.TALISMAN: "talisman",
	}
	var slot_values: Array[int] = EquipmentSlotScript.all_values()
	assert_equal(slot_values.size(), 8, "equipment slot enum contains exactly eight values")
	for slot_value in expected_slots:
		var slot_id := String(expected_slots[slot_value])
		assert_true(slot_values.has(slot_value), "equipment slot enum includes %s" % slot_id)
		assert_true(EquipmentSlotScript.is_valid(slot_value), "%s is a valid equipment slot" % slot_id)
		assert_equal(EquipmentSlotScript.to_id(slot_value), slot_id, "%s has a stable id" % slot_id)
		assert_equal(
			EquipmentSlotScript.from_id(slot_id),
			slot_value,
			"%s stable id maps back to its enum value" % slot_id
		)
	assert_equal(
		EquipmentSlotScript.from_id("belt"),
		EquipmentSlotScript.INVALID,
		"belt is not an Alpha v0.1 equipment slot"
	)
	assert_equal(
		EquipmentSlotScript.from_id("accessory"),
		EquipmentSlotScript.INVALID,
		"generic accessory is not an Alpha v0.1 equipment slot"
	)
	assert_equal(
		EquipmentSlotScript.to_id(EquipmentSlotScript.INVALID),
		"",
		"invalid equipment slot values have no save id"
	)


func _test_equipment_rarity_enum() -> void:
	var expected_rarities := {
		EquipmentRarityScript.COMMON: "common",
		EquipmentRarityScript.RARE: "rare",
		EquipmentRarityScript.EPIC: "epic",
		EquipmentRarityScript.LEGENDARY: "legendary",
	}
	var rarity_values: Array[int] = EquipmentRarityScript.all_values()
	assert_equal(rarity_values.size(), 4, "equipment rarity enum contains exactly four values")
	for rarity_value in expected_rarities:
		var rarity_id := String(expected_rarities[rarity_value])
		assert_true(rarity_values.has(rarity_value), "equipment rarity enum includes %s" % rarity_id)
		assert_true(
			EquipmentRarityScript.is_valid(rarity_value),
			"%s is a valid equipment rarity" % rarity_id
		)
		assert_equal(
			EquipmentRarityScript.to_id(rarity_value),
			rarity_id,
			"%s has a stable id" % rarity_id
		)
		assert_equal(
			EquipmentRarityScript.from_id(rarity_id),
			rarity_value,
			"%s stable id maps back to its enum value" % rarity_id
		)
	assert_equal(
		EquipmentRarityScript.from_id("uncommon"),
		EquipmentRarityScript.INVALID,
		"uncommon is not an Alpha v0.1 equipment rarity"
	)
	assert_equal(
		EquipmentRarityScript.to_id(EquipmentRarityScript.INVALID),
		"",
		"invalid equipment rarity values have no save id"
	)
