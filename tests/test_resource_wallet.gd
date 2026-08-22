extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")

var _resources: Dictionary = {}


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	_resources = repository.get_config("resources")
	_test_gold_compatibility()
	_test_material_helpers_and_snapshots()
	_test_signed_atomic_delta()
	_test_invalid_delta_is_all_or_nothing()
	_test_delta_overflow_and_underflow()


func _test_gold_compatibility() -> void:
	var wallet = ResourceWalletScript.new()
	assert_equal(wallet.get_gold(), 0, "ResourceWallet starts with zero Gold")
	assert_equal(
		wallet.to_dictionary(),
		{"gold": 0, "materials": {}},
		"legacy constructor keeps Gold and exposes an empty material snapshot",
	)
	assert_true(wallet.can_add_gold(25), "positive Gold passes preflight")
	assert_true(wallet.can_add_gold(0), "zero Gold passes preflight")
	assert_false(wallet.can_add_gold(-1), "negative Gold fails preflight")
	assert_equal(wallet.get_gold(), 0, "Gold preflight never mutates balance")

	assert_true(wallet.add_gold(25), "positive Gold addition succeeds")
	assert_equal(wallet.get_gold(), 25, "positive Gold addition accumulates")
	assert_equal(wallet.get_last_error(), "", "successful addition clears last error")
	assert_true(wallet.add_gold(0), "adding zero Gold is legal")
	assert_equal(wallet.get_gold(), 25, "adding zero preserves Gold")

	assert_false(wallet.add_gold(-1), "negative Gold addition is rejected")
	assert_equal(wallet.get_last_error(), "invalid_gold_amount", "negative addition reports explicit error")
	assert_equal(wallet.get_gold(), 25, "negative addition does not mutate Gold")
	assert_true(wallet.add_gold(0), "valid add after failure succeeds")
	assert_equal(wallet.get_last_error(), "", "later successful add clears previous error")

	var maximum_wallet = ResourceWalletScript.new()
	assert_true(
		maximum_wallet.add_gold(9223372036854775807),
		"wallet accepts the maximum signed 64-bit Gold value"
	)
	assert_false(maximum_wallet.add_gold(1), "Gold overflow is rejected")
	assert_equal(maximum_wallet.get_last_error(), "numeric_overflow", "overflow reports explicit error")
	assert_equal(
		maximum_wallet.get_gold(),
		9223372036854775807,
		"overflow failure preserves the previous Gold balance"
	)
	assert_false(maximum_wallet.can_add_gold(1), "overflow fails Gold preflight")
	assert_equal(
		maximum_wallet.get_gold(),
		9223372036854775807,
		"overflow preflight leaves Gold unchanged"
	)

	var snapshot: Dictionary = wallet.to_dictionary()
	snapshot["gold"] = -999
	assert_equal(wallet.get_gold(), 25, "dictionary snapshot cannot mutate wallet state")
	assert_equal(
		wallet.to_dictionary(),
		{"gold": 25, "materials": {}},
		"later snapshot remains canonical",
	)


func _test_material_helpers_and_snapshots() -> void:
	var config_copy := _resources.duplicate(true)
	var wallet = ResourceWalletScript.new(config_copy)
	assert_true(wallet.is_valid(), "formal resources config creates a valid Wallet")
	assert_equal(wallet.get_material("equipment_essence"), 0, "Equipment Essence starts at zero")
	assert_true(
		wallet.can_add_material("equipment_essence", 12),
		"Equipment Essence uses the formal material preflight",
	)
	assert_true(
		wallet.add_material("equipment_essence", 12),
		"Equipment Essence uses the formal material mutation",
	)
	assert_equal(wallet.get_material("equipment_essence"), 12, "Equipment Essence accumulates")
	assert_equal(wallet.get_material("body_refinement_core"), 0, "known material starts at zero")
	assert_equal(wallet.get_material("missing_core"), 0, "unknown material query never creates ownership")
	assert_true(wallet.can_add_material("body_refinement_core", 2), "known material add passes preflight")
	assert_true(wallet.add_material("body_refinement_core", 2), "known material add succeeds")
	assert_equal(wallet.get_material("body_refinement_core"), 2, "material addition accumulates")
	assert_true(wallet.can_spend_material("body_refinement_core", 1), "owned material spend passes preflight")
	assert_true(wallet.spend_material("body_refinement_core", 1), "owned material spend succeeds")
	assert_equal(wallet.get_material("body_refinement_core"), 1, "material spend deducts exactly")
	assert_false(wallet.add_material("missing_core", 1), "unknown material is rejected")
	assert_equal(wallet.get_last_error(), "unknown_resource", "unknown material reports stable error")
	assert_false(wallet.spend_material("body_refinement_core", 2), "insufficient material spend is rejected")
	assert_equal(wallet.get_material("body_refinement_core"), 1, "failed spend preserves material")
	assert_false(wallet.add_material("body_refinement_core", -1), "negative material addition is rejected")
	assert_false(wallet.spend_material("body_refinement_core", -1), "negative material spend is rejected")

	var materials_copy := wallet.materials_snapshot()
	materials_copy["body_refinement_core"] = 999
	assert_equal(wallet.get_material("body_refinement_core"), 1, "materials_snapshot is isolated")
	var wallet_copy := wallet.to_dictionary()
	(wallet_copy["materials"] as Dictionary)["body_refinement_core"] = 999
	assert_equal(wallet.get_material("body_refinement_core"), 1, "to_dictionary deep-copies materials")
	((config_copy["resources"] as Array)[0] as Dictionary)["id"] = "changed"
	assert_true(wallet.can_add_material("body_refinement_core", 1), "Wallet owns an isolated resource config snapshot")


func _test_signed_atomic_delta() -> void:
	var wallet = ResourceWalletScript.new(_resources)
	assert_true(wallet.add_gold(100), "delta fixture seeds Gold through legacy helper")
	assert_true(wallet.add_material("body_refinement_core", 3), "delta fixture seeds first Core")
	assert_true(wallet.add_material("qi_gathering_core", 1), "delta fixture seeds second Core")
	var before := wallet.to_dictionary()
	var delta := {
		"gold": -40,
		"materials": {
			"body_refinement_core": -2,
			"qi_gathering_core": 4,
		},
	}
	assert_false(wallet.add_material("missing_core", 1), "fixture records a prior mutation error")
	var error_before_preflight := wallet.get_last_error()
	assert_true(wallet.can_apply_delta(delta), "signed Gold and multi-material delta passes preflight")
	assert_equal(wallet.to_dictionary(), before, "can_apply_delta is a pure preflight")
	assert_equal(wallet.get_last_error(), error_before_preflight, "can_apply_delta does not mutate diagnostics")
	assert_true(wallet.apply_delta(delta), "valid signed multi-resource delta commits")
	assert_equal(wallet.get_last_error(), "", "successful delta clears prior diagnostics")
	assert_equal(wallet.get_gold(), 60, "signed delta deducts Gold")
	assert_equal(wallet.get_material("body_refinement_core"), 1, "signed delta spends first material")
	assert_equal(wallet.get_material("qi_gathering_core"), 5, "signed delta grants second material")
	assert_equal(wallet.get_material("equipment_essence"), 0, "unmentioned Equipment Essence is preserved")
	assert_equal(wallet.get_material("foundation_establishment_core"), 0, "unmentioned material is preserved")


func _test_invalid_delta_is_all_or_nothing() -> void:
	var invalid_deltas: Array = [
		null,
		{"gold": 1.0},
		{"materials": []},
		{"materials": {"body_refinement_core": 1.0}},
		{"materials": {"missing_core": 1}},
		{"gold": 1, "unexpected": 1},
	]
	for delta in invalid_deltas:
		var wallet = ResourceWalletScript.new(_resources)
		assert_true(wallet.add_gold(10), "invalid delta fixture seeds Gold")
		assert_true(wallet.add_material("body_refinement_core", 1), "invalid delta fixture seeds Core")
		var before := wallet.to_dictionary()
		assert_false(wallet.can_apply_delta(delta), "invalid delta fails pure preflight")
		assert_equal(wallet.to_dictionary(), before, "invalid delta preflight preserves every resource")
		assert_false(wallet.apply_delta(delta), "invalid delta commit is rejected")
		assert_equal(wallet.to_dictionary(), before, "invalid delta commit preserves every resource")

	var multi_resource_wallet = ResourceWalletScript.new(_resources)
	multi_resource_wallet.add_gold(25)
	var multi_before := multi_resource_wallet.to_dictionary()
	var partially_invalid := {
		"gold": 5,
		"materials": {
			"body_refinement_core": 1,
			"missing_core": 1,
		},
	}
	assert_false(multi_resource_wallet.apply_delta(partially_invalid), "one unknown ID rejects the entire multi-resource delta")
	assert_equal(multi_resource_wallet.to_dictionary(), multi_before, "valid entries do not partially commit around an invalid ID")


func _test_delta_overflow_and_underflow() -> void:
	var underflow_wallet = ResourceWalletScript.new(_resources)
	underflow_wallet.add_gold(5)
	underflow_wallet.add_material("body_refinement_core", 2)
	var underflow_before := underflow_wallet.to_dictionary()
	assert_false(
		underflow_wallet.apply_delta(
			{"gold": -6, "materials": {"body_refinement_core": -1}}
		),
		"Gold underflow rejects the whole delta",
	)
	assert_equal(underflow_wallet.to_dictionary(), underflow_before, "Gold underflow leaves Core unchanged")
	assert_false(
		underflow_wallet.apply_delta(
			{"gold": 1, "materials": {"body_refinement_core": -3}}
		),
		"material underflow rejects the whole delta",
	)
	assert_equal(underflow_wallet.to_dictionary(), underflow_before, "material underflow leaves Gold unchanged")
	var minimum_delta := -9223372036854775807 - 1
	assert_false(
		underflow_wallet.can_apply_delta({"gold": minimum_delta}),
		"minimum signed delta is safely rejected without arithmetic wrap",
	)
	assert_equal(underflow_wallet.to_dictionary(), underflow_before, "minimum signed delta preflight is pure")

	var gold_overflow = ResourceWalletScript.new(_resources)
	gold_overflow.add_gold(9223372036854775807)
	var gold_before := gold_overflow.to_dictionary()
	assert_false(gold_overflow.apply_delta({"gold": 1}), "Gold delta overflow is rejected")
	assert_equal(gold_overflow.to_dictionary(), gold_before, "Gold overflow preserves Wallet")

	var material_overflow = ResourceWalletScript.new(_resources)
	material_overflow.add_material("body_refinement_core", 9223372036854775807)
	var material_before := material_overflow.to_dictionary()
	assert_false(
		material_overflow.apply_delta(
			{
				"gold": 1,
				"materials": {"body_refinement_core": 1},
			}
		),
		"material delta overflow rejects Gold and material together",
	)
	assert_equal(material_overflow.to_dictionary(), material_before, "material overflow preserves all Wallet resources")
