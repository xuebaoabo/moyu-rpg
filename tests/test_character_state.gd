extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	var core: Dictionary = repository.get_config("core_stats")
	var progression: Dictionary = repository.get_config("progression")
	var slots: Dictionary = repository.get_config("equipment_slots")
	var growth: Dictionary = core["foundation_growth_per_level"]
	var maximum_level := int((progression["character_level"] as Dictionary)["maximum"])

	var single_level_state = CharacterStateScript.create_default(
		core, progression, slots, "warrior"
	)
	assert_true(single_level_state.level_up(growth, maximum_level), "Lv.1 can advance to Lv.2")
	assert_equal(single_level_state.level, 2, "single level-up increments level")
	assert_approx(single_level_state.foundation_hp, 126.0, "single level-up adds permanent HP")
	assert_approx(single_level_state.foundation_atk, 11.5, "single level-up adds permanent ATK")
	assert_approx(single_level_state.foundation_def, 5.45, "single level-up adds permanent DEF")

	var max_level_state = CharacterStateScript.create_default(core, progression, slots, "warrior")
	for _index in range(99):
		assert_true(max_level_state.level_up(growth, maximum_level), "each of 99 level-ups succeeds")
	assert_equal(max_level_state.level, 100, "99 level-ups reach Lv.100")
	assert_approx(max_level_state.foundation_hp, 714.0, "99 levels permanently add HP")
	assert_approx(max_level_state.foundation_atk, 158.5, "99 levels permanently add ATK")
	assert_approx(max_level_state.foundation_def, 49.55, "99 levels permanently add DEF")
	assert_false(max_level_state.level_up(growth, maximum_level), "Lv.100 cannot level further")

	max_level_state.current_exp = 98765
	var before_breakthrough: Dictionary = max_level_state.foundation_snapshot()
	assert_true(
		max_level_state.apply_layer_breakthrough(2, "mortal_body", 2),
		"valid layer breakthrough succeeds"
	)
	assert_equal(max_level_state.level, 1, "breakthrough resets current level")
	assert_equal(max_level_state.current_exp, 0, "breakthrough resets current layer experience")
	assert_equal(
		max_level_state.foundation_snapshot(),
		before_breakthrough,
		"breakthrough preserves permanent foundation"
	)

	var profession_state = CharacterStateScript.create_default(core, progression, slots, "warrior")
	profession_state.set_active_profession_progress(12, 345)
	var before_switch: Dictionary = profession_state.foundation_snapshot()
	assert_true(profession_state.switch_profession("mage"), "switching to mage succeeds")
	assert_equal(profession_state.profession_level, 1, "new profession starts at level 1")
	profession_state.set_active_profession_progress(7, 89)
	assert_true(profession_state.switch_profession("warrior"), "switching back succeeds")
	assert_equal(profession_state.profession_level, 12, "warrior level is preserved independently")
	assert_equal(profession_state.profession_exp, 345, "warrior experience is preserved independently")
	assert_equal(
		profession_state.foundation_snapshot(), before_switch, "profession switching preserves foundation"
	)

	var active_progress: Dictionary = profession_state.get_profession_progress("warrior")
	assert_equal(active_progress, {"level": 12, "exp": 345}, "active profession query uses active fields")
	active_progress["level"] = 99
	assert_equal(
		profession_state.get_profession_progress("warrior"),
		{"level": 12, "exp": 345},
		"profession progress query returns an independent dictionary"
	)
	assert_true(
		profession_state.set_profession_progress("warrior", 13, 456),
		"setting active profession succeeds"
	)
	assert_equal(profession_state.profession_level, 13, "active set synchronizes level")
	assert_equal(profession_state.profession_exp, 456, "active set synchronizes EXP")
	assert_equal(
		profession_state.profession_progress["warrior"],
		{"level": 13, "exp": 456},
		"active set synchronizes profession_progress"
	)

	var active_identity := {
		"id": profession_state.profession_id,
		"level": profession_state.profession_level,
		"exp": profession_state.profession_exp,
	}
	assert_true(
		profession_state.set_profession_progress("mage", 8, 90),
		"setting non-active profession succeeds"
	)
	assert_equal(
		profession_state.get_profession_progress("mage"),
		{"level": 8, "exp": 90},
		"non-active profession stores independent progress"
	)
	assert_equal(
		{
			"id": profession_state.profession_id,
			"level": profession_state.profession_level,
			"exp": profession_state.profession_exp,
		},
		active_identity,
		"non-active set does not switch or alter active profession"
	)
	assert_true(
		profession_state.set_profession_progress("future_profession", 31, 12),
		"CharacterState does not validate profession existence or the Alpha cap"
	)
	assert_equal(
		profession_state.get_profession_progress("future_profession"),
		{"level": 31, "exp": 12},
		"future profession progress remains a state concern, not a config concern"
	)
	assert_equal(
		{
			"id": profession_state.profession_id,
			"level": profession_state.profession_level,
			"exp": profession_state.profession_exp,
		},
		active_identity,
		"future non-active progress still preserves active profession"
	)

	var progress_before_missing_query: Dictionary = profession_state.profession_progress.duplicate(true)
	assert_equal(
		profession_state.get_profession_progress("ranger"),
		{"level": 1, "exp": 0},
		"missing non-empty profession defaults to minimum level and zero EXP"
	)
	assert_equal(
		profession_state.profession_progress,
		progress_before_missing_query,
		"missing profession query does not mutate progress storage"
	)
	assert_true(
		profession_state.get_profession_progress("").is_empty(),
		"empty profession query returns no progress"
	)
	var before_invalid_set: Dictionary = profession_state.to_dictionary()
	assert_false(
		profession_state.set_profession_progress("", 1, 0),
		"empty profession id is rejected"
	)
	assert_false(
		profession_state.set_profession_progress("ranger", 0, 0),
		"profession level below the configured minimum is rejected"
	)
	assert_false(
		profession_state.set_profession_progress("ranger", 1, -1),
		"negative profession EXP is rejected"
	)
	assert_equal(
		profession_state.to_dictionary(),
		before_invalid_set,
		"invalid profession writes do not mutate CharacterState"
	)
	assert_equal(profession_state.equipped_items.size(), 8, "state reserves all equipment slots")
	assert_equal(
		profession_state.slot_enhancement_levels.size(), 8, "state reserves all enhancement slots"
	)
	for enhancement_level in profession_state.slot_enhancement_levels.values():
		assert_equal(enhancement_level, 0, "slot enhancement starts at zero")
