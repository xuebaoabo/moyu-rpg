extends "res://tests/support/test_suite.gd"

const GameRNGScript = preload("res://scripts/core/game_rng.gd")


func run() -> void:
	var first = GameRNGScript.new(12345)
	var second = GameRNGScript.new(12345)
	var third = GameRNGScript.new(54321)
	assert_equal(first.get_seed(), 12345, "RNG exposes its initial seed")
	assert_equal(second.get_seed(), 12345, "matching RNG exposes matching seed")
	var first_sequence: Array[float] = []
	var second_sequence: Array[float] = []
	var third_sequence: Array[float] = []
	for _index in range(8):
		first_sequence.append(first.next_float())
		second_sequence.append(second.next_float())
		third_sequence.append(third.next_float())
	assert_equal(first_sequence, second_sequence, "same seed reproduces the random stream")
	assert_false(first_sequence == third_sequence, "different seeds produce a different stream")
	for value in first_sequence:
		assert_true(value >= 0.0 and value < 1.0, "random values stay in [0, 1)")
	_test_seed_stream()


func _test_seed_stream() -> void:
	var first = GameRNGScript.new(98765)
	var second = GameRNGScript.new(98765)
	var third = GameRNGScript.new(56789)
	var first_seeds: Array[int] = []
	var second_seeds: Array[int] = []
	var third_seeds: Array[int] = []
	for _index in range(8):
		first_seeds.append(first.next_seed())
		second_seeds.append(second.next_seed())
		third_seeds.append(third.next_seed())
	assert_equal(first_seeds, second_seeds, "same seed reproduces the battle-seed stream")
	assert_false(first_seeds == third_seeds, "different seeds change the battle-seed stream")
	for seed_value in first_seeds:
		assert_true(seed_value >= 0, "generated battle seeds are non-negative integers")

	var float_only_first = GameRNGScript.new(13579)
	var float_only_second = GameRNGScript.new(13579)
	var float_only_sequence_a: Array[float] = []
	var float_only_sequence_b: Array[float] = []
	for _index in range(8):
		float_only_sequence_a.append(float_only_first.next_float())
		float_only_sequence_b.append(float_only_second.next_float())
	assert_equal(
		float_only_sequence_a,
		float_only_sequence_b,
		"adding next_seed does not change the existing next_float-only stream"
	)
