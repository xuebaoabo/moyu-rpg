extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)

var _configs: Dictionary = {}
var _resolver


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	for config_id in ["core_stats", "progression", "equipment_slots"]:
		_configs[config_id] = repository.get_config(config_id)
	_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	assert_true(_resolver.is_valid(), "formal progression creates a valid feature resolver")
	_test_formal_unlock_boundaries()
	_test_global_layer_authority()
	_test_data_driven_requirement()
	_test_result_isolation_and_invalid_inputs()


func _test_formal_unlock_boundaries() -> void:
	assert_equal(
		_resolver.get_feature_ids(),
		["slot_enhancement", "auto_salvage"],
		"resolver exposes the two formal M6 feature IDs in data order",
	)
	for feature_id in _resolver.get_feature_ids():
		var requirement: Dictionary = _resolver.get_requirement(feature_id)
		assert_equal(
			requirement.get("minimum_global_layer"),
			10,
			"%s requires Body Refinement layer one" % feature_id,
		)
		assert_equal(
			requirement.get("minimum_major_realm_id"),
			"body_refinement",
			"%s derives its realm from global layer data" % feature_id,
		)
		assert_equal(
			requirement.get("minimum_major_realm_display_name_zh"),
			"炼体境",
			"%s exposes the configured Chinese realm requirement" % feature_id,
		)
		assert_equal(
			requirement.get("minimum_minor_layer"),
			1,
			"%s derives the first minor layer requirement" % feature_id,
		)
		assert_false(_resolver.is_unlocked(feature_id, 1), "%s is locked at 凡体一层" % feature_id)
		assert_false(_resolver.is_unlocked(feature_id, 9), "%s is locked at 凡体九层" % feature_id)
		assert_true(_resolver.is_unlocked(feature_id, 10), "%s unlocks at 炼体一层" % feature_id)
		assert_true(_resolver.is_unlocked(feature_id, 36), "%s remains unlocked afterwards" % feature_id)


func _test_global_layer_authority() -> void:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	character.major_realm = "body_refinement"
	assert_false(
		_resolver.is_unlocked("slot_enhancement", character.global_layer),
		"a forged realm name cannot unlock a feature while global_layer is mortal",
	)
	character.global_layer = 10
	character.major_realm = "mortal_body"
	assert_true(
		_resolver.is_unlocked("slot_enhancement", character.global_layer),
		"global_layer unlocks the feature even when a legacy realm string is stale",
	)


func _test_data_driven_requirement() -> void:
	var changed_progression: Dictionary = _configs["progression"].duplicate(true)
	var feature_unlocks: Array = changed_progression["feature_unlocks"]
	(feature_unlocks[0] as Dictionary)["minimum_global_layer"] = 19
	var changed_resolver = FeatureUnlockResolverScript.new(changed_progression)
	assert_true(changed_resolver.is_valid(), "changed valid data creates a resolver")
	assert_false(
		changed_resolver.is_unlocked("slot_enhancement", 10),
		"resolver does not hardcode the original unlock layer",
	)
	assert_true(
		changed_resolver.is_unlocked("slot_enhancement", 19),
		"resolver follows the changed global layer requirement",
	)
	assert_equal(
		changed_resolver.get_requirement("slot_enhancement").get("minimum_major_realm_id"),
		"qi_gathering",
		"changed global layer derives its new realm through the shared mapping",
	)


func _test_result_isolation_and_invalid_inputs() -> void:
	var requirement: Dictionary = _resolver.get_requirement("slot_enhancement")
	requirement["minimum_global_layer"] = 1
	assert_equal(
		_resolver.get_requirement("slot_enhancement").get("minimum_global_layer"),
		10,
		"requirement queries return isolated data",
	)
	var resolved: Dictionary = _resolver.resolve("auto_salvage", 10)
	resolved["is_unlocked"] = false
	assert_true(
		_resolver.resolve("auto_salvage", 10).get("is_unlocked"),
		"resolved feature snapshots are isolated",
	)
	assert_true(_resolver.resolve("missing_feature", 10).is_empty(), "unknown feature is unresolved")
	assert_true(_resolver.resolve("slot_enhancement", 0).is_empty(), "layer below bounds is unresolved")
	assert_true(_resolver.resolve("slot_enhancement", 37).is_empty(), "layer above bounds is unresolved")

	var invalid_progression: Dictionary = _configs["progression"].duplicate(true)
	(invalid_progression["feature_unlocks"] as Array).clear()
	assert_false(
		FeatureUnlockResolverScript.new(invalid_progression).is_valid(),
		"resolver independently rejects an empty feature contract",
	)
