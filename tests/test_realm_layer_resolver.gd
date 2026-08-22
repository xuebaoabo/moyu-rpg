extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

var _resolver


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	_resolver = RealmLayerResolverScript.new(repository.get_config("progression"))
	_test_formal_layer_mappings()
	_test_exact_next_layer()
	_test_returned_mappings_are_isolated()


func _test_formal_layer_mappings() -> void:
	assert_equal(
		_resolver.get_global_layer_bounds(),
		{"minimum": 1, "maximum": 36},
		"configured realms expose the Alpha global layer bounds",
	)
	_assert_layer_mapping(1, "mortal_body", "凡体境", 1)
	_assert_layer_mapping(9, "mortal_body", "凡体境", 9)
	_assert_layer_mapping(10, "body_refinement", "炼体境", 1)
	_assert_layer_mapping(18, "body_refinement", "炼体境", 9)
	_assert_layer_mapping(19, "qi_gathering", "聚气境", 1)
	_assert_layer_mapping(27, "qi_gathering", "聚气境", 9)
	_assert_layer_mapping(28, "foundation_establishment", "筑基境", 1)
	_assert_layer_mapping(36, "foundation_establishment", "筑基境", 9)
	assert_true(_resolver.resolve(0).is_empty(), "global layer below minimum is invalid")
	assert_true(_resolver.resolve(37).is_empty(), "global layer above maximum is invalid")


func _test_exact_next_layer() -> void:
	_assert_next_layer(1, 2, "mortal_body", 2)
	_assert_next_layer(9, 10, "body_refinement", 1)
	_assert_next_layer(18, 19, "qi_gathering", 1)
	_assert_next_layer(27, 28, "foundation_establishment", 1)
	assert_true(_resolver.resolve_next(0).is_empty(), "invalid source has no next layer")
	assert_true(_resolver.resolve_next(36).is_empty(), "Alpha cap has no next layer")


func _test_returned_mappings_are_isolated() -> void:
	var mapping: Dictionary = _resolver.resolve(10)
	mapping["major_realm_id"] = "changed-by-test"
	assert_equal(
		_resolver.resolve(10).get("major_realm_id"),
		"body_refinement",
		"resolve returns isolated mapping data",
	)
	var bounds: Dictionary = _resolver.get_global_layer_bounds()
	bounds["maximum"] = 999
	assert_equal(
		_resolver.get_global_layer_bounds().get("maximum"),
		36,
		"bounds are isolated from caller mutation",
	)


func _assert_layer_mapping(
	global_layer: int,
	expected_realm_id: String,
	expected_display_name: String,
	expected_minor_layer: int
) -> void:
	var mapping: Dictionary = _resolver.resolve(global_layer)
	assert_equal(mapping.get("global_layer"), global_layer, "mapping retains global layer")
	assert_equal(mapping.get("major_realm_id"), expected_realm_id, "mapping derives realm ID")
	assert_equal(
		mapping.get("major_realm_display_name_zh"),
		expected_display_name,
		"mapping exposes configured display name",
	)
	assert_equal(mapping.get("minor_layer"), expected_minor_layer, "mapping derives minor layer")


func _assert_next_layer(
	source_global_layer: int,
	expected_global_layer: int,
	expected_realm_id: String,
	expected_minor_layer: int
) -> void:
	var mapping: Dictionary = _resolver.resolve_next(source_global_layer)
	assert_equal(
		mapping.get("global_layer"), expected_global_layer, "next mapping increments exactly once"
	)
	assert_equal(mapping.get("major_realm_id"), expected_realm_id, "next mapping derives realm")
	assert_equal(mapping.get("minor_layer"), expected_minor_layer, "next mapping derives minor layer")
