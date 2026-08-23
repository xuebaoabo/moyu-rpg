extends "res://scripts/reward/resource_wallet.gd"

var fail_add_gold: bool = false
var fail_can_apply_delta: bool = false
var fail_apply_delta: bool = false
var fail_apply_delta_on_call: int = 0
var mutate_then_fail_apply_delta_on_call: int = 0
var corrupt_apply_delta_on_call: int = 0
var can_apply_delta_call_count: int = 0
var apply_delta_call_count: int = 0


func add_gold(amount: int) -> bool:
	if fail_add_gold and can_add_gold(amount):
		return false
	return super.add_gold(amount)


func can_apply_delta(delta) -> bool:
	can_apply_delta_call_count += 1
	if fail_can_apply_delta:
		return false
	return super.can_apply_delta(delta)


func apply_delta(delta) -> bool:
	apply_delta_call_count += 1
	if apply_delta_call_count == mutate_then_fail_apply_delta_on_call:
		if super.apply_delta(delta):
			_last_error = "injected_mutation_then_failure"
			return false
	if apply_delta_call_count == corrupt_apply_delta_on_call:
		var corrupted_delta: Dictionary = (delta as Dictionary).duplicate(true)
		var materials: Dictionary = corrupted_delta.get("materials", {})
		if materials.has("equipment_essence"):
			materials["equipment_essence"] = int(materials["equipment_essence"]) + 1
		return super.apply_delta(corrupted_delta)
	if (
		fail_apply_delta
		or fail_add_gold
		or (
			fail_apply_delta_on_call > 0
			and apply_delta_call_count == fail_apply_delta_on_call
		)
	):
		if super.can_apply_delta(delta):
			return false
	return super.apply_delta(delta)
