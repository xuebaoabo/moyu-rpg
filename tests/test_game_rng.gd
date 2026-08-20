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
