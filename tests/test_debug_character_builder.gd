extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const DebugCharacterBuilderScript = preload(
	"res://scripts/debug/debug_character_builder.gd"
)

var _configs: Dictionary = {}
var _builder


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"equipment_slots",
		"professions",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_builder = DebugCharacterBuilderScript.new(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		_configs["professions"],
	)
	_test_global_layer_mapping()
	_test_canonical_foundation_uses_formal_growth_and_breakthroughs()
	_test_forbidden_or_invalid_inputs_are_rejected()
	_test_builder_does_not_pollute_live_character()
	_test_profession_selection_does_not_change_canonical_foundation()


func _test_global_layer_mapping() -> void:
	assert_equal(
		_builder.get_global_layer_bounds(),
		{"minimum": 1, "maximum": 36},
		"four configured realms expose exactly 36 global layers",
	)
	_assert_layer_mapping(1, "mortal_body", 1, "凡体境")
	_assert_layer_mapping(9, "mortal_body", 9, "凡体境")
	_assert_layer_mapping(10, "body_refinement", 1, "炼体境")
	_assert_layer_mapping(18, "body_refinement", 9, "炼体境")
	_assert_layer_mapping(19, "qi_gathering", 1, "聚气境")
	_assert_layer_mapping(28, "foundation_establishment", 1, "筑基境")
	_assert_layer_mapping(36, "foundation_establishment", 9, "筑基境")
	assert_true(_builder.derive_layer(0).is_empty(), "global layer below config is invalid")
	assert_true(_builder.derive_layer(37).is_empty(), "global layer above config is invalid")


func _test_canonical_foundation_uses_formal_growth_and_breakthroughs() -> void:
	var initial = _builder.build(_request(1, 1, "warrior", 1))
	assert_true(initial != null, "minimum canonical character builds")
	assert_approx(initial.foundation_hp, 120.0, "minimum build uses formal initial HP")
	assert_approx(initial.foundation_atk, 10.0, "minimum build uses formal initial ATK")
	assert_approx(initial.foundation_def, 5.0, "minimum build uses formal initial DEF")

	var first_layer_max = _builder.build(_request(100, 1, "warrior", 1))
	assert_true(first_layer_max != null, "Layer 1 Lv.100 canonical character builds")
	assert_approx(first_layer_max.foundation_hp, 714.0, "99 formal level_up calls produce HP")
	assert_approx(first_layer_max.foundation_atk, 158.5, "99 formal level_up calls produce ATK")
	assert_approx(first_layer_max.foundation_def, 49.55, "99 formal level_up calls produce DEF")

	var second_layer_start = _builder.build(_request(1, 2, "warrior", 1))
	assert_true(second_layer_start != null, "Layer 2 Lv.1 canonical character builds")
	assert_equal(
		second_layer_start.foundation_snapshot(),
		first_layer_max.foundation_snapshot(),
		"formal breakthrough preserves completed Layer 1 foundation",
	)
	assert_equal(second_layer_start.global_layer, 2, "breakthrough reaches global layer 2")
	assert_equal(second_layer_start.major_realm, "mortal_body", "Layer 2 realm is derived")
	assert_equal(second_layer_start.minor_layer, 2, "Layer 2 minor layer is derived")

	var layer_three_level_five = _builder.build(_request(5, 3, "mage", 12))
	assert_true(layer_three_level_five != null, "multi-layer canonical character builds")
	var completed_level_ups := 2 * 99 + 4
	assert_approx(
		layer_three_level_five.foundation_hp,
		120.0 + 6.0 * completed_level_ups,
		"historical and current level HP growth are canonical",
	)
	assert_approx(
		layer_three_level_five.foundation_atk,
		10.0 + 1.5 * completed_level_ups,
		"historical and current level ATK growth are canonical",
	)
	assert_approx(
		layer_three_level_five.foundation_def,
		5.0 + 0.45 * completed_level_ups,
		"historical and current level DEF growth are canonical",
	)
	assert_equal(layer_three_level_five.level, 5, "current layer reaches requested Level")
	assert_equal(layer_three_level_five.profession_id, "mage", "requested profession applies")
	assert_equal(layer_three_level_five.profession_level, 12, "requested profession level applies")


func _test_forbidden_or_invalid_inputs_are_rejected() -> void:
	var conflicting := _request(1, 10, "warrior", 1)
	conflicting["major_realm"] = "mortal_body"
	conflicting["minor_layer"] = 9
	assert_true(
		_builder.build(conflicting) == null,
		"Builder rejects a caller-supplied realm/minor/global triple",
	)
	assert_equal(
		_builder.get_last_error(),
		"forbidden_realm_input",
		"conflicting triple has an explicit error",
	)
	assert_true(_builder.build(_request(1, 0, "warrior", 1)) == null, "invalid global layer rejects")
	assert_equal(_builder.get_last_error(), "invalid_global_layer", "invalid layer reason is stable")
	assert_true(_builder.build(_request(0, 1, "warrior", 1)) == null, "Level below minimum rejects")
	assert_true(_builder.build(_request(101, 1, "warrior", 1)) == null, "Level above maximum rejects")
	assert_true(_builder.build(_request(1, 1, "unknown", 1)) == null, "unknown profession rejects")
	assert_true(_builder.build(_request(1, 1, "warrior", 31)) == null, "profession level above Alpha cap rejects")
	var negative_progress := _request(1, 1, "warrior", 1)
	negative_progress["cultivation"] = -1
	assert_true(_builder.build(negative_progress) == null, "negative progress rejects")


func _test_builder_does_not_pollute_live_character() -> void:
	var live_character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	live_character.set_active_profession_progress(8, 123)
	live_character.current_exp = 456
	live_character.cultivation = 789
	var before: Dictionary = live_character.to_dictionary()
	var debug_character = _builder.build(
		{
			"level": 80,
			"global_layer": 10,
			"profession_id": "mage",
			"profession_level": 30,
			"current_exp": 999,
			"cultivation": 888,
		}
	)
	assert_true(debug_character != null, "independent debug character builds")
	assert_equal(live_character.to_dictionary(), before, "Builder leaves live CharacterState exact")
	assert_false(debug_character == live_character, "Builder returns a distinct test object")
	assert_equal(debug_character.current_exp, 999, "debug current Exp is isolated")
	assert_equal(debug_character.cultivation, 888, "debug cultivation is isolated")


func _test_profession_selection_does_not_change_canonical_foundation() -> void:
	var warrior = _builder.build(_request(30, 4, "warrior", 8))
	var ranger = _builder.build(_request(30, 4, "ranger", 8))
	var mage = _builder.build(_request(30, 4, "mage", 8))
	assert_equal(
		warrior.foundation_snapshot(),
		ranger.foundation_snapshot(),
		"warrior and ranger canonical foundation are profession-neutral",
	)
	assert_equal(
		warrior.foundation_snapshot(),
		mage.foundation_snapshot(),
		"warrior and mage canonical foundation are profession-neutral",
	)


func _assert_layer_mapping(
	global_layer: int,
	expected_realm_id: String,
	expected_minor_layer: int,
	expected_display_name: String
) -> void:
	var mapping: Dictionary = _builder.derive_layer(global_layer)
	assert_equal(mapping.get("global_layer"), global_layer, "mapping retains global layer")
	assert_equal(mapping.get("major_realm_id"), expected_realm_id, "mapping derives realm ID")
	assert_equal(mapping.get("minor_layer"), expected_minor_layer, "mapping derives minor layer")
	assert_equal(
		mapping.get("major_realm_display_name_zh"),
		expected_display_name,
		"mapping exposes configured Chinese display name",
	)


func _request(
	level: int, global_layer: int, profession_id: String, profession_level: int
) -> Dictionary:
	return {
		"level": level,
		"global_layer": global_layer,
		"profession_id": profession_id,
		"profession_level": profession_level,
		"current_exp": 0,
		"cultivation": 0,
	}
