extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentTemplateScript = preload("res://scripts/equipment/equipment_template.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")

var _equipment_config: Dictionary = {}
var _slots_config: Dictionary = {}
var _affixes_config: Dictionary = {}
var _equipment_repository
var _affix_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_equipment_config = balance.get_config("equipment")
	_slots_config = balance.get_config("equipment_slots")
	_affixes_config = balance.get_config("affixes")
	_equipment_repository = EquipmentRepositoryScript.new(_equipment_config, _slots_config)
	_affix_repository = AffixRepositoryScript.new(_affixes_config)
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_affix_repository.is_valid(), _affix_repository.get_error_report())
	if not _equipment_repository.is_valid() or not _affix_repository.is_valid():
		return

	_test_formal_templates()
	_test_equipment_progression_metadata()
	_test_item_level_main_stats()
	_test_quality_multipliers()
	_test_tier_boundaries()
	_test_invalid_item_levels()
	_test_affix_counts_and_legendary_boundary()
	_test_affix_uniqueness_and_ranges()
	_test_same_seed_determinism()
	_test_different_seed_difference()
	_test_instance_id_rng_isolation()
	_test_instance_stores_final_rolls()
	_test_template_validation_before_rng()
	_test_invalid_config_failures()
	_test_insufficient_affix_pool_failure()


func _test_formal_templates() -> void:
	var expected_ids: Array[String] = [
		"weapon",
		"helmet",
		"chest",
		"gloves",
		"boots",
		"necklace",
		"ring",
		"talisman",
	]
	assert_equal(
		_equipment_repository.get_template_ids(),
		expected_ids,
		"equipment repository exposes the eight formal slot templates in config order"
	)
	for slot_id in expected_ids:
		var slot_data := _find_by_id(_slots_config.get("slots", []), slot_id)
		var template = _equipment_repository.get_template(slot_id)
		assert_true(template != null, "%s template can be queried" % slot_id)
		if template == null:
			continue
		assert_equal(template.id, slot_id, "%s template id is stable" % slot_id)
		assert_equal(
			EquipmentSlotScript.to_id(template.slot),
			slot_id,
			"%s template maps to the formal slot enum" % slot_id
		)
		assert_equal(
			template.name,
			slot_data.get("display_name_zh"),
			"%s template name comes from equipment_slots config" % slot_id
		)
		assert_equal(
			template.base_stats,
			slot_data.get("base_stats"),
			"%s template base stats come from equipment_slots config" % slot_id
		)
		assert_equal(
			template.affix_pool_id,
			"default",
			"%s template references the default affix pool by stable id" % slot_id
		)
	var copied_weapon = _equipment_repository.get_template("weapon")
	copied_weapon.base_stats["atk"] = -1.0
	assert_approx(
		float(_equipment_repository.get_template("weapon").base_stats["atk"]),
		6.0,
		"template queries return isolated base stat copies"
	)
	assert_true(
		_equipment_repository.get_template("unknown") == null,
		"unknown template ids return null"
	)
	var formal_affix_ids: Array[String] = []
	for affix_value in _affixes_config.get("affixes", []):
		formal_affix_ids.append(String((affix_value as Dictionary).get("id", "")))
	assert_equal(
		_affix_repository.get_affix_ids_for_pool("default"),
		formal_affix_ids,
		"default pool references every configured ordinary affix without copying legendary rules"
	)
	assert_equal(_affix_repository.get_affix_count(), 15, "default pool contains 15 ordinary affixes")
	assert_false(
		_affix_repository.get_affix_ids_for_pool("default").has("burn_can_crit"),
		"legendary rule affixes are excluded from the ordinary pool"
	)


func _test_equipment_progression_metadata() -> void:
	var expected_quality_metadata := {
		EquipmentRarityScript.COMMON: {"salvage_essence": 1, "display_color": "#C8C8C8"},
		EquipmentRarityScript.RARE: {"salvage_essence": 3, "display_color": "#4DA3FF"},
		EquipmentRarityScript.EPIC: {"salvage_essence": 12, "display_color": "#B56CFF"},
		EquipmentRarityScript.LEGENDARY: {"salvage_essence": 50, "display_color": "#FFB347"},
	}
	for rarity in expected_quality_metadata:
		var quality: Dictionary = _equipment_repository.get_quality(rarity)
		var expected: Dictionary = expected_quality_metadata[rarity]
		assert_equal(
			quality.get("salvage_essence"),
			expected["salvage_essence"],
			"EquipmentRepository exposes the configured rarity salvage yield",
		)
		assert_equal(
			quality.get("display_color"),
			expected["display_color"],
			"EquipmentRepository exposes the configured rarity display color",
		)

	var copied_quality: Dictionary = _equipment_repository.get_quality(
		EquipmentRarityScript.COMMON
	)
	copied_quality["display_color"] = "#000000"
	assert_equal(
		_equipment_repository.get_quality(EquipmentRarityScript.COMMON).get(
			"display_color"
		),
		"#C8C8C8",
		"rarity metadata queries are isolated",
	)

	var enhancement: Dictionary = _equipment_repository.get_enhancement_config()
	assert_equal(
		{
			"minimum": int(enhancement.get("minimum_level", -1)),
			"maximum": int(enhancement.get("maximum_level", -1)),
		},
		{"minimum": 0, "maximum": 50},
		"EquipmentRepository exposes the formal enhancement level range",
	)
	assert_approx(
		float(enhancement.get("main_stat_per_level", 0.0)),
		0.02,
		"EquipmentRepository exposes the per-level main-stat parameter",
	)
	assert_equal(
		(enhancement.get("gold_cost", {}) as Dictionary).get("rounding"),
		"floor",
		"EquipmentRepository exposes Gold cost rounding",
	)
	assert_equal(
		(enhancement.get("essence_cost", {}) as Dictionary).get("rounding"),
		"ceil",
		"EquipmentRepository exposes Equipment Essence cost rounding",
	)
	(enhancement["gold_cost"] as Dictionary)["base"] = 999.0
	assert_approx(
		float(
			(
				_equipment_repository.get_enhancement_config().get("gold_cost", {})
				as Dictionary
			).get("base", 0.0)
		),
		100.0,
		"enhancement configuration queries are deeply isolated",
	)


func _test_item_level_main_stats() -> void:
	var weapon = _equipment_repository.get_template("weapon")
	var common_rng = ScriptedRNGScript.new([])
	var level_one = _new_generator().generate(
		"level-one", weapon, 1, EquipmentRarityScript.COMMON, common_rng
	)
	assert_true(level_one != null, "ItemLevel 1 equipment generates successfully")
	if level_one != null:
		assert_approx(float(level_one.main_stats["atk"]), 6.0, "ItemLevel 1 keeps weapon ATK base")
		assert_approx(float(level_one.main_stats["hp"]), 0.0, "ItemLevel 1 keeps zero HP base")
		assert_approx(float(level_one.main_stats["def"]), 0.0, "ItemLevel 1 keeps zero DEF base")
	assert_equal(common_rng.call_count, 0, "deterministic main stats and Common affix count consume no RNG")

	var growth := float((_equipment_config["item_level"] as Dictionary)["main_stat_growth"])
	for item_level in [2, 10, 20, 37, 54]:
		var instance = _new_generator().generate(
			"weapon-level-%d" % item_level,
			weapon,
			item_level,
			EquipmentRarityScript.COMMON,
			GameRNGScript.new(100 + item_level)
		)
		assert_true(instance != null, "ItemLevel %d weapon generates" % item_level)
		if instance == null:
			continue
		var expected_atk := 6.0 * pow(growth, float(item_level - 1))
		assert_approx(
			float(instance.main_stats["atk"]),
			expected_atk,
			"ItemLevel %d uses SlotBase * growth^(ItemLevel - 1)" % item_level
		)


func _test_quality_multipliers() -> void:
	var weapon = _equipment_repository.get_template("weapon")
	for rarity in EquipmentRarityScript.all_values():
		var rarity_id := EquipmentRarityScript.to_id(rarity)
		var quality := _find_by_id(_equipment_config.get("qualities", []), rarity_id)
		var instance = _new_generator().generate(
			"quality-%s" % rarity_id,
			weapon,
			1,
			rarity,
			GameRNGScript.new(500)
		)
		assert_true(instance != null, "%s equipment generates" % rarity_id)
		if instance == null:
			continue
		assert_approx(
			float(instance.main_stats["atk"]),
			6.0 * float(quality["main_stat_multiplier"]),
			"%s main stats use the configured quality multiplier" % rarity_id
		)


func _test_tier_boundaries() -> void:
	var expected_tiers := {
		1: "t1",
		10: "t1",
		11: "t2",
		20: "t2",
		21: "t3",
		30: "t3",
		31: "t4",
		40: "t4",
		41: "t5",
		54: "t5",
	}
	for item_level in expected_tiers:
		assert_equal(
			_affix_repository.get_tier_id(item_level),
			expected_tiers[item_level],
			"ItemLevel %d resolves to its unique formal tier" % item_level
		)


func _test_invalid_item_levels() -> void:
	var weapon = _equipment_repository.get_template("weapon")
	for item_level in [0, 55]:
		var rng = ScriptedRNGScript.new([0.5])
		var generator = _new_generator()
		var instance = generator.generate(
			"invalid-level-%d" % item_level,
			weapon,
			item_level,
			EquipmentRarityScript.LEGENDARY,
			rng
		)
		assert_true(instance == null, "invalid ItemLevel %d fails generation" % item_level)
		assert_contains(
			generator.get_last_error(),
			"ItemLevel %d" % item_level,
			"invalid ItemLevel %d reports an explicit error" % item_level
		)
		assert_equal(rng.call_count, 0, "invalid ItemLevel %d consumes no RNG" % item_level)


func _test_affix_counts_and_legendary_boundary() -> void:
	var weapon = _equipment_repository.get_template("weapon")
	var common_rng = ScriptedRNGScript.new([0.25])
	var common = _new_generator().generate(
		"common-affixes", weapon, 20, EquipmentRarityScript.COMMON, common_rng
	)
	assert_true(common != null, "Common equipment generates")
	if common != null:
		assert_equal(common.affixes.size(), 0, "Common equipment has zero affixes")
	assert_equal(common_rng.call_count, 0, "Common equipment consumes no affix RNG")

	var observed_rare_counts: Dictionary = {}
	for seed_value in range(32):
		var rare = _new_generator().generate(
			"rare-%d" % seed_value,
			weapon,
			20,
			EquipmentRarityScript.RARE,
			GameRNGScript.new(seed_value)
		)
		assert_true(rare != null, "Rare seed %d generates" % seed_value)
		if rare == null:
			continue
		assert_true(
			rare.affixes.size() >= 1 and rare.affixes.size() <= 2,
			"Rare seed %d has one or two affixes" % seed_value
		)
		observed_rare_counts[rare.affixes.size()] = true
	assert_true(observed_rare_counts.has(1), "Rare generation can roll one affix")
	assert_true(observed_rare_counts.has(2), "Rare generation can roll two affixes")

	var epic = _new_generator().generate(
		"epic-affixes", weapon, 30, EquipmentRarityScript.EPIC, GameRNGScript.new(700)
	)
	assert_true(epic != null, "Epic equipment generates")
	if epic != null:
		assert_equal(epic.affixes.size(), 3, "Epic equipment has exactly three ordinary affixes")

	var legendary = _new_generator().generate(
		"legendary-affixes",
		weapon,
		40,
		EquipmentRarityScript.LEGENDARY,
		GameRNGScript.new(701)
	)
	assert_true(legendary != null, "Legendary equipment generates")
	if legendary != null:
		assert_equal(
			legendary.affixes.size(),
			4,
			"Legendary equipment has exactly four ordinary affixes"
		)
		for affix in legendary.affixes:
			assert_false(affix.has("legendary_rule_id"), "Legendary does not generate a rule affix")
		assert_true(
			_affix_repository.get_legendary_rule_ids().has(legendary.legendary_rule_id),
			"Legendary stores one configured rule identity",
		)
		assert_true(legendary.locked, "Legendary defaults to locked")
		assert_false(
			legendary.to_dictionary().has("legendary_rules"),
			"Legendary instance does not add a legendary rules field"
		)


func _test_affix_uniqueness_and_ranges() -> void:
	var weapon = _equipment_repository.get_template("weapon")
	for item_level in [1, 10, 11, 20, 21, 30, 31, 40, 41, 54]:
		var instance = _new_generator().generate(
			"range-%d" % item_level,
			weapon,
			item_level,
			EquipmentRarityScript.LEGENDARY,
			GameRNGScript.new(1000 + item_level)
		)
		assert_true(instance != null, "ItemLevel %d Legendary generates" % item_level)
		if instance == null:
			continue
		var affix_ids: Dictionary = {}
		var expected_tier_id: String = _affix_repository.get_tier_id(item_level)
		for affix in instance.affixes:
			var affix_id := String(affix["affix_id"])
			assert_false(
				affix_ids.has(affix_id),
				"ItemLevel %d does not repeat affix '%s'" % [item_level, affix_id]
			)
			affix_ids[affix_id] = true
			assert_equal(
				affix.get("tier_id"),
				expected_tier_id,
				"ItemLevel %d saves the resolved affix tier" % item_level
			)
			var value_range: Dictionary = _affix_repository.get_value_range(
				affix_id, expected_tier_id
			)
			var value := float(affix["value"])
			assert_true(
				value >= float(value_range["minimum"])
				and value <= float(value_range["maximum"]),
				"ItemLevel %d affix '%s' value stays in its configured range"
				% [item_level, affix_id]
			)


func _test_same_seed_determinism() -> void:
	var template = _equipment_repository.get_template("talisman")
	var first = _new_generator().generate(
		"same-seed", template, 44, EquipmentRarityScript.LEGENDARY, GameRNGScript.new(24680)
	)
	var second = _new_generator().generate(
		"same-seed", template, 44, EquipmentRarityScript.LEGENDARY, GameRNGScript.new(24680)
	)
	assert_true(first != null and second != null, "same-seed fixtures generate")
	if first != null and second != null:
		assert_equal(
			first.to_dictionary(),
			second.to_dictionary(),
			"same Template, ItemLevel, rarity and seed reproduce the full instance"
		)


func _test_different_seed_difference() -> void:
	var template = _equipment_repository.get_template("necklace")
	var baseline = _new_generator().generate(
		"different-seed",
		template,
		34,
		EquipmentRarityScript.LEGENDARY,
		GameRNGScript.new(1)
	)
	assert_true(baseline != null, "different-seed baseline generates")
	if baseline == null:
		return
	var observed_difference := false
	for seed_value in range(2, 12):
		var candidate = _new_generator().generate(
			"different-seed",
			template,
			34,
			EquipmentRarityScript.LEGENDARY,
			GameRNGScript.new(seed_value)
		)
		if candidate != null and candidate.to_dictionary() != baseline.to_dictionary():
			observed_difference = true
			break
	assert_true(observed_difference, "different seeds produce an observable affix difference")


func _test_instance_id_rng_isolation() -> void:
	var template = _equipment_repository.get_template("ring")
	var scripted_values: Array[float] = [0.05, 0.15, 0.25, 0.35, 0.45, 0.55, 0.65, 0.75]
	var first_rng = ScriptedRNGScript.new(scripted_values)
	var second_rng = ScriptedRNGScript.new(scripted_values)
	var first = _new_generator().generate(
		"identity-a", template, 25, EquipmentRarityScript.LEGENDARY, first_rng
	)
	var second = _new_generator().generate(
		"identity-b", template, 25, EquipmentRarityScript.LEGENDARY, second_rng
	)
	assert_true(first != null and second != null, "instance-id isolation fixtures generate")
	if first == null or second == null:
		return
	var first_attributes: Dictionary = first.to_dictionary()
	var second_attributes: Dictionary = second.to_dictionary()
	first_attributes.erase("instance_id")
	second_attributes.erase("instance_id")
	assert_equal(
		first_attributes,
		second_attributes,
		"changing instance_id does not change generated equipment attributes"
	)
	assert_equal(first_rng.call_count, second_rng.call_count, "instance_id does not change RNG consumption")
	assert_equal(first_rng.call_count, 9, "Legendary consumes ordinary affix rolls plus one rule selection roll")


func _test_instance_stores_final_rolls() -> void:
	var rng = GameRNGScript.new(987654)
	var instance = _new_generator().generate(
		"fixed-rolls",
		_equipment_repository.get_template("gloves"),
		32,
		EquipmentRarityScript.EPIC,
		rng
	)
	assert_true(instance != null, "fixed-roll fixture generates")
	if instance == null:
		return
	var saved_before: Dictionary = instance.to_dictionary()
	assert_false(saved_before.has("seed"), "generated instance stores final values instead of a seed")
	assert_equal((saved_before["affixes"] as Array).size(), 3, "saved instance contains final affix rolls")
	for _index in range(16):
		rng.next_float()
	assert_equal(
		instance.to_dictionary(),
		saved_before,
		"advancing the source RNG cannot regenerate or change an existing instance"
	)


func _test_template_validation_before_rng() -> void:
	var unknown_template = EquipmentTemplateScript.new(
		"unknown",
		"Unknown",
		EquipmentSlotScript.WEAPON,
		{"atk": 6.0, "hp": 0.0, "def": 0.0},
		"default"
	)
	var unknown_rng = ScriptedRNGScript.new([0.5])
	var unknown_generator = _new_generator()
	assert_true(
		unknown_generator.generate(
			"unknown-template",
			unknown_template,
			10,
			EquipmentRarityScript.LEGENDARY,
			unknown_rng
		) == null,
		"generation rejects templates that are absent from the formal repository"
	)
	assert_contains(
		unknown_generator.get_last_error(),
		"unknown equipment template",
		"unknown template failure identifies the configuration boundary"
	)
	assert_equal(unknown_rng.call_count, 0, "unknown templates fail before consuming RNG")

	var modified_template = _equipment_repository.get_template("weapon")
	modified_template.base_stats["atk"] = 999.0
	var modified_rng = ScriptedRNGScript.new([0.5])
	var modified_generator = _new_generator()
	assert_true(
		modified_generator.generate(
			"modified-template",
			modified_template,
			10,
			EquipmentRarityScript.LEGENDARY,
			modified_rng
		) == null,
		"generation rejects template data that diverges from formal Balance"
	)
	assert_contains(
		modified_generator.get_last_error(),
		"does not match repository config",
		"modified template failure reports the repository mismatch"
	)
	assert_equal(modified_rng.call_count, 0, "modified templates fail before consuming RNG")


func _test_invalid_config_failures() -> void:
	var missing_growth := _equipment_config.duplicate(true)
	(missing_growth["item_level"] as Dictionary).erase("main_stat_growth")
	var invalid_equipment = EquipmentRepositoryScript.new(missing_growth, _slots_config)
	assert_false(invalid_equipment.is_valid(), "equipment repository rejects missing growth config")
	assert_contains(
		invalid_equipment.get_error_report(),
		"main_stat_growth",
		"missing growth config reports its field"
	)

	var invalid_rarity_metadata := _equipment_config.duplicate(true)
	var invalid_common: Dictionary = (invalid_rarity_metadata["qualities"] as Array)[0]
	invalid_common["display_color"] = "gray"
	invalid_common["salvage_essence"] = 1.5
	var invalid_rarity_repository = EquipmentRepositoryScript.new(
		invalid_rarity_metadata, _slots_config
	)
	assert_false(
		invalid_rarity_repository.is_valid(),
		"equipment repository rejects invalid rarity progression metadata",
	)
	assert_contains(
		invalid_rarity_repository.get_error_report(),
		"display_color",
		"invalid rarity display color reports its field",
	)
	var invalid_salvage_metadata := _equipment_config.duplicate(true)
	((invalid_salvage_metadata["qualities"] as Array)[0] as Dictionary)[
		"salvage_essence"
	] = 1.5
	var invalid_salvage_repository = EquipmentRepositoryScript.new(
		invalid_salvage_metadata, _slots_config
	)
	assert_false(
		invalid_salvage_repository.is_valid(),
		"equipment repository rejects fractional salvage yield",
	)
	assert_contains(
		invalid_salvage_repository.get_error_report(),
		"salvage_essence",
		"invalid salvage yield reports its field",
	)

	var invalid_enhancement := _slots_config.duplicate(true)
	var invalid_gold_cost: Dictionary = (invalid_enhancement["enhancement"] as Dictionary)[
		"gold_cost"
	]
	invalid_gold_cost["rounding"] = "truncate"
	var invalid_enhancement_repository = EquipmentRepositoryScript.new(
		_equipment_config, invalid_enhancement
	)
	assert_false(
		invalid_enhancement_repository.is_valid(),
		"equipment repository rejects invalid enhancement rounding",
	)
	assert_contains(
		invalid_enhancement_repository.get_error_report(),
		"gold_cost.rounding",
		"invalid enhancement rounding reports its field",
	)

	var missing_range := _affixes_config.duplicate(true)
	var first_affix: Dictionary = (missing_range["affixes"] as Array)[0]
	(first_affix["ranges"] as Dictionary).erase("t1")
	var invalid_affixes = AffixRepositoryScript.new(missing_range)
	assert_false(invalid_affixes.is_valid(), "affix repository rejects a missing Tier range")
	assert_contains(
		invalid_affixes.get_error_report(),
		"missing tier 't1'",
		"missing Tier range reports the affix config error"
	)

	var negative_range := _affixes_config.duplicate(true)
	var negative_affix: Dictionary = (negative_range["affixes"] as Array)[0]
	var negative_tier: Dictionary = (negative_affix["ranges"] as Dictionary)["t1"]
	negative_tier["minimum"] = -0.01
	var negative_affixes = AffixRepositoryScript.new(negative_range)
	assert_false(negative_affixes.is_valid(), "affix repository rejects negative roll ranges")
	assert_contains(
		negative_affixes.get_error_report(),
		"values must be non-negative",
		"negative Affix range reports the invalid value"
	)


func _test_insufficient_affix_pool_failure() -> void:
	var too_small_config := _affixes_config.duplicate(true)
	var all_affixes: Array = too_small_config["affixes"]
	too_small_config["affixes"] = [all_affixes[0], all_affixes[1]]
	var too_small_repository = AffixRepositoryScript.new(too_small_config)
	assert_true(too_small_repository.is_valid(), too_small_repository.get_error_report())
	var rng = ScriptedRNGScript.new([0.5])
	var generator = EquipmentGeneratorScript.new(_equipment_repository, too_small_repository)
	var instance = generator.generate(
		"insufficient-affixes",
		_equipment_repository.get_template("helmet"),
		10,
		EquipmentRarityScript.EPIC,
		rng
	)
	assert_true(instance == null, "generation fails when the pool cannot satisfy affix count")
	assert_contains(
		generator.get_last_error(),
		"may require 3",
		"insufficient pool failure reports the required affix count"
	)
	assert_equal(rng.call_count, 0, "insufficient affix pool fails before consuming RNG")


func _new_generator():
	return EquipmentGeneratorScript.new(_equipment_repository, _affix_repository)


func _find_by_id(entries: Array, entry_id: String) -> Dictionary:
	for entry_value in entries:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		if String(entry.get("id", "")) == entry_id:
			return entry
	return {}
