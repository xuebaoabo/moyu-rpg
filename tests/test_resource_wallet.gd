extends "res://tests/support/test_suite.gd"

const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")


func run() -> void:
	var wallet = ResourceWalletScript.new()
	assert_equal(wallet.get_gold(), 0, "ResourceWallet starts with zero Gold")
	assert_equal(wallet.to_dictionary(), {"gold": 0}, "initial snapshot exposes zero Gold")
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
	assert_equal(wallet.to_dictionary(), {"gold": 25}, "later snapshot remains canonical")
